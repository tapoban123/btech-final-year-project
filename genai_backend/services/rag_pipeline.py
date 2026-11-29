"""LangGraph PDF retrieval-augmented generation pipeline."""

from __future__ import annotations

import os
import json
import logging
import re
import time
from pathlib import Path
from typing import Any, TypedDict, Annotated

import fitz
from langgraph.graph import END, StateGraph
from pinecone import Pinecone, ServerlessSpec
from google import genai
from google.genai import types
from openai import OpenAI
from langchain_core.messages import BaseMessage, HumanMessage, AIMessage
# Thread persistence is temporarily disabled; this optional dependency is not
# imported until the chat-thread feature is completed.
# from langgraph.checkpoint.postgres import PostgresSaver
from langgraph.graph.message import add_messages


logger = logging.getLogger(__name__)


class RAGState(TypedDict, total=False):
    user_id: str
    document_id: str
    document_name: str
    pdf_path: str
    query: str
    pages: list[dict[str, Any]]
    chunks: list[dict[str, Any]]
    query_embedding: list[float]
    retrieved: list[dict[str, Any]]
    graded_retrieved: list[dict[str, Any]]
    web_results: list[dict[str, Any]]
    used_web_search: bool
    answer: str
    citations: list[dict[str, Any]]


class ChatState(RAGState, total=False):
    document_ids: list[str]
    messages: Annotated[list[BaseMessage], add_messages]
    thread_id: str


class IngestionState(TypedDict, total=False):
    user_id: str
    document_id: str
    document_name: str
    file_path: str
    content_type: str
    pages: list[dict[str, Any]]
    chunks: list[dict[str, Any]]


class PDFRAGPipeline:
    """Builds and runs a document-scoped graph for PDF question answering."""

    def __init__(self) -> None:
        self.embedding_model = os.getenv("PINECONE_EMBEDDING_MODEL", "multilingual-e5-large")
        self.grok_model = os.getenv("GROQ_MODEL", "openai/gpt-oss-20b")
        self.index_name = os.getenv("PINECONE_INDEX_NAME", "pdf-rag")
        self.pinecone_region = os.getenv("PINECONE_REGION", "us-east-1")
        self.pinecone_cloud = os.getenv("PINECONE_CLOUD", "aws")
        self._checkpoint_context = None
        self._chat_checkpointer = None
        self._ingestion_graph = self._build_ingestion_graph()
        self._graph = self._build_graph()

    def initialize_checkpointer(self) -> None:
        """Open the durable checkpointer and apply its schema migrations."""
        if self._chat_checkpointer is not None:
            return
        database_url = os.getenv("SUPABASE_DB_URL", "").strip()
        if not database_url:
            raise RuntimeError(
                "SUPABASE_DB_URL is required to start the application; "
                "configure the Supabase PostgreSQL connection string"
            )
        try:
            self._checkpoint_context = PostgresSaver.from_conn_string(database_url)
            self._chat_checkpointer = self._checkpoint_context.__enter__()
            self._chat_checkpointer.setup()
            self._chat_graph = self._build_chat_graph()
        except Exception:
            if self._checkpoint_context is not None:
                self._checkpoint_context.__exit__(None, None, None)
            self._checkpoint_context = None
            self._chat_checkpointer = None
            raise

    def close_checkpointer(self) -> None:
        """Close the PostgreSQL connection opened during application startup."""
        if self._checkpoint_context is not None:
            self._checkpoint_context.__exit__(None, None, None)
            self._checkpoint_context = None
            self._chat_checkpointer = None

    def _build_ingestion_graph(self):
        graph = StateGraph(IngestionState)
        graph.add_node("route_input", self.route_input)
        graph.add_node("extract_pdf", self.extract_pdf)
        graph.add_node("extract_image", self.extract_image)
        graph.add_node("chunking", self.ingestion_chunking)
        graph.add_node("embedding", self.ingestion_embedding)
        graph.set_entry_point("route_input")
        graph.add_conditional_edges(
            "route_input",
            lambda state: "extract_pdf" if state["content_type"] == "application/pdf" else "extract_image",
            {"extract_pdf": "extract_pdf", "extract_image": "extract_image"},
        )
        graph.add_edge("extract_pdf", "chunking")
        graph.add_edge("extract_image", "chunking")
        graph.add_edge("chunking", "embedding")
        graph.add_edge("embedding", END)
        return graph.compile()

    def _build_graph(self):
        graph = StateGraph(RAGState)
        graph.add_node("query_embedding", self.quering)
        graph.add_node("retrieval", self.retrival)
        graph.add_node("grade_retrieval", self.grade_retrieval)
        graph.add_node("web_search", self.web_search)
        graph.add_node("llm_call", self.lmm_call)
        graph.set_entry_point("query_embedding")
        graph.add_edge("query_embedding", "retrieval")
        graph.add_edge("retrieval", "grade_retrieval")
        graph.add_conditional_edges(
            "grade_retrieval",
            self._retrieval_route,
            {"llm_call": "llm_call", "web_search": "web_search"},
        )
        graph.add_edge("web_search", "llm_call")
        graph.add_edge("llm_call", END)
        return graph.compile()

    def _build_chat_graph(self):
        if self._chat_checkpointer is None:
            raise RuntimeError("The PostgreSQL chat checkpointer has not been initialized")
        graph = StateGraph(ChatState)
        graph.add_node("query_embedding", self.quering)
        graph.add_node("retrieval", self.retrival)
        graph.add_node("grade_retrieval", self.grade_retrieval)
        graph.add_node("web_search", self.web_search)
        graph.add_node("llm_call", self.chat_llm_call)
        graph.set_entry_point("query_embedding")
        graph.add_edge("query_embedding", "retrieval")
        graph.add_edge("retrieval", "grade_retrieval")
        graph.add_conditional_edges(
            "grade_retrieval",
            self._retrieval_route,
            {"llm_call": "llm_call", "web_search": "web_search"},
        )
        graph.add_edge("web_search", "llm_call")
        graph.add_edge("llm_call", END)
        return graph.compile(checkpointer=self._chat_checkpointer)

    def _pinecone(self) -> Pinecone:
        api_key = os.getenv("PINECONE_API_KEY")
        if not api_key:
            raise RuntimeError("PINECONE_API_KEY is not configured")
        return Pinecone(api_key=api_key)

    def _grok(self) -> OpenAI:
        api_key = os.getenv("GROQ_API_KEY")
        if not api_key:
            raise RuntimeError("GROQ_API_KEY is not configured")
        return OpenAI(
            api_key=api_key,
            base_url=os.getenv("GROQ_BASE_URL", "https://api.groq.com/openai/v1"),
        )

    def _gemini(self) -> genai.Client:
        api_key = os.getenv("GEMINI_API_KEY")
        if not api_key:
            raise RuntimeError("GEMINI_API_KEY is not configured")
        return genai.Client(api_key=api_key)

    def _gemini_model(self) -> str:
        model = os.getenv("GEMINI_MODEL", "").strip()
        if not model:
            raise RuntimeError("GEMINI_MODEL is not configured")
        return model

    def _index(self, pinecone: Pinecone):
        if not pinecone.has_index(self.index_name):
            pinecone.create_index(
                name=self.index_name,
                dimension=1024,
                metric="cosine",
                spec=ServerlessSpec(cloud=self.pinecone_cloud, region=self.pinecone_region),
            )
            for _ in range(60):
                if pinecone.describe_index(self.index_name).status["ready"]:
                    break
                time.sleep(1)
            else:
                raise RuntimeError("Pinecone index did not become ready")
        return pinecone.Index(self.index_name)

    def pdfloader(self, state: RAGState) -> dict[str, Any]:
        pages: list[dict[str, Any]] = []
        with fitz.open(state["pdf_path"]) as document:
            for page_number, page in enumerate(document, start=1):
                text = page.get_text("text").strip()
                if text:
                    pages.append({"page": page_number, "text": text})
        if not pages:
            raise ValueError("The PDF does not contain extractable text")
        return {"pages": pages}

    def route_input(self, state: IngestionState) -> dict[str, Any]:
        if state["content_type"] != "application/pdf" and not state["content_type"].startswith("image/"):
            raise ValueError("Unsupported document type")
        return {}

    def extract_pdf(self, state: IngestionState) -> dict[str, Any]:
        pages: list[dict[str, Any]] = []
        with fitz.open(state["file_path"]) as document:
            for page_number, page in enumerate(document, start=1):
                text = page.get_text("text").strip()
                if text:
                    pages.append({"page": page_number, "text": text})
        if not pages:
            raise ValueError("The PDF does not contain extractable text")
        return {"pages": pages}

    def extract_image(self, state: IngestionState) -> dict[str, Any]:
        image_bytes = Path(state["file_path"]).read_bytes()
        prompt = (
            "Analyze this image for retrieval-augmented generation. Produce detailed factual text "
            "covering all visible text (preserve exact wording where readable), entities, labels, "
            "numbers, relationships, layout, tables/charts, symbols, and domain-relevant visual facts. "
            "Separate observations from uncertain interpretations. Do not invent information. "
            "Write plain text that can be chunked and searched later."
        )
        # Keep the client alive until the request has completed.  Creating it
        # inline allows its destructor to close the HTTP client mid-request.
        gemini = self._gemini()
        response = gemini.models.generate_content(
            model=self._gemini_model(),
            contents=[prompt, types.Part.from_bytes(data=image_bytes, mime_type=state["content_type"])],
            config=types.GenerateContentConfig(temperature=0),
        )
        text = (response.text or "").strip()
        if not text:
            raise ValueError("The image model returned no extractable context")
        return {"pages": [{"page": 1, "text": text}]}

    def ingestion_chunking(self, state: IngestionState) -> dict[str, Any]:
        return self.chunking({"pages": state["pages"]})

    def ingestion_embedding(self, state: IngestionState) -> dict[str, Any]:
        return self.vector_databasing({
            "user_id": state["user_id"],
            "document_id": state["document_id"],
            "document_name": state["document_name"],
            "chunks": state["chunks"],
        })

    def prepare_document(self, *, user_id: str, document_id: str, document_name: str,
                         file_path: Path, content_type: str = "application/pdf") -> None:
        """Extract, chunk, embed, and index a PDF or image during document loading."""
        self._ingestion_graph.invoke({
            "user_id": user_id,
            "document_id": document_id,
            "document_name": document_name,
            "file_path": str(file_path),
            "content_type": content_type,
        })

    def chunking(self, state: RAGState) -> dict[str, Any]:
        chunks: list[dict[str, Any]] = []
        chunk_size, overlap = 1200, 200
        for page in state["pages"]:
            text = page["text"]
            start = 0
            while start < len(text):
                end = min(start + chunk_size, len(text))
                chunk = text[start:end].strip()
                if chunk:
                    chunks.append({"text": chunk, "page": page["page"]})
                if end == len(text):
                    break
                start = end - overlap
        return {"chunks": chunks}

    def vector_databasing(self, state: RAGState) -> dict[str, Any]:
        """Embed chunks from the temporary upload and index them by document ID.

        Pinecone vector IDs must be unique, so the Cloudinary/document ID is
        retained exactly as the prefix and the chunk number is appended.
        """
        document_id = state["document_id"].strip()
        if not document_id:
            raise ValueError("A canonical document ID is required for indexing")
        if not state["chunks"]:
            raise ValueError("The document produced no indexable chunks")

        pinecone = self._pinecone()
        index = self._index(pinecone)
        namespace = self._user_namespace(state["user_id"])
        embeddings = pinecone.inference.embed(
            model=self.embedding_model,
            inputs=[chunk["text"] for chunk in state["chunks"]],
            parameters={"input_type": "passage", "truncate": "END"},
        )
        index.upsert(
            namespace=namespace,
            vectors=[
                {
                    "id": f"{document_id}_{index_number}",
                    "values": embedding.values,
                    "metadata": {
                        "page": chunk["page"],
                        "text": chunk["text"],
                        "user_id": state["user_id"],
                        "document_id": document_id,
                        "document_name": state["document_name"],
                    },
                }
                for index_number, (embedding, chunk) in enumerate(zip(embeddings.data, state["chunks"]))
            ],
        )
        return {}

    def quering(self, state: RAGState) -> dict[str, Any]:
        embeddings = self._pinecone().inference.embed(
            model=self.embedding_model,
            inputs=[state["query"]],
            parameters={"input_type": "query", "truncate": "END"},
        )
        return {"query_embedding": embeddings.data[0].values}

    def retrival(self, state: RAGState) -> dict[str, Any]:
        index = self._index(self._pinecone())
        document_ids = [item.strip() for item in state.get("document_ids", []) if item.strip()]
        metadata_filter = {
            "user_id": {"$eq": state["user_id"]},
            "document_id": {"$in": document_ids},
        } if document_ids else {"user_id": {"$eq": state["user_id"]}}
        result = index.query(
            namespace=self._user_namespace(state["user_id"]),
            vector=state["query_embedding"],
            top_k=8,
            filter=metadata_filter,
            include_metadata=True,
        )
        retrieved = [
            {
                "text": match.metadata.get("text", ""),
                "page": int(match.metadata.get("page", 0)),
                "document_id": match.metadata.get("document_id", ""),
                "document_name": match.metadata.get("document_name", ""),
                "distance": match.score,
            }
            for match in result.matches
        ]
        # Metadata filtering is enforced by Pinecone and repeated here as a
        # defense-in-depth check against stale or malformed vector metadata.
        if document_ids:
            allowed = set(document_ids)
            retrieved = [item for item in retrieved if item["document_id"] in allowed]
        retrieved = [item for item in retrieved if item.get("document_id") and item.get("text")]
        return {"retrieved": retrieved}

    def grade_retrieval(self, state: RAGState) -> dict[str, Any]:
        """Batch-grade all retrieved chunks for relevance to the query.

        The grader sees the complete candidate set in one model call. Only
        chunks marked relevant are passed to the answer model. If grading is
        unavailable, a conservative similarity-score fallback is used so a
        transient grader failure can still trigger corrective web search.
        """
        retrieved = state.get("retrieved", [])
        if not retrieved:
            return {"graded_retrieved": [], "retrieved": []}

        chunks = "\n\n".join(
            f"CHUNK {index}:\n{item['text'][:5000]}"
            for index, item in enumerate(retrieved)
        )
        prompt = (
            "Grade every retrieved document chunk for whether it can help answer the question. "
            "Return JSON only as an array of objects with keys index, relevant, confidence. "
            "relevant must be true only when the chunk contains direct or strongly supporting "
            "information for the question. confidence must be a number from 0 to 1.\n\n"
            f"QUESTION:\n{state['query']}\n\n{chunks}"
        )
        grades: list[dict[str, Any]] = []
        try:
            response = self._gemini().models.generate_content(
                model=self._gemini_model(),
                contents=prompt,
                config=types.GenerateContentConfig(
                    system_instruction="You are a precise retrieval evaluator. Do not answer the question.",
                    temperature=0,
                    response_mime_type="application/json",
                ),
            )
            grades = self._parse_grades(response.text or "")
        except Exception as gemini_error:
            logger.warning("Gemini retrieval grading failed; trying Grok: %s", gemini_error)
            try:
                response = self._grok().chat.completions.create(
                    model=self.grok_model,
                    temperature=0,
                    response_format={"type": "json_object"},
                    messages=[
                        {"role": "system", "content": "Return only JSON with a 'grades' array. You are a precise retrieval evaluator."},
                        {"role": "user", "content": prompt},
                    ],
                )
                grades = self._parse_grades(response.choices[0].message.content or "")
            except Exception as grok_error:
                logger.warning("Batch retrieval grading unavailable: %s", grok_error)

        grade_by_index = {
            int(item["index"]): item
            for item in grades
            if isinstance(item, dict) and str(item.get("index", "")).isdigit()
        }
        if grade_by_index:
            relevant = [
                item for index, item in enumerate(retrieved)
                if bool(grade_by_index.get(index, {}).get("relevant"))
            ]
        else:
            # Pinecone scores are cosine similarity here. This is deliberately
            # conservative: weak retrieval should go to web search.
            threshold = float(os.getenv("RAG_RELEVANCE_SCORE_THRESHOLD", "0.45"))
            relevant = [item for item in retrieved if float(item.get("distance", 0)) >= threshold]

        logger.info(
            "[RAG] batch-graded %d chunks; %d relevant",
            len(retrieved), len(relevant),
        )
        return {"graded_retrieved": relevant, "retrieved": relevant}

    @staticmethod
    def _parse_grades(raw: str) -> list[dict[str, Any]]:
        """Parse either a JSON array or a JSON object containing grades."""
        try:
            parsed = json.loads(raw)
        except json.JSONDecodeError:
            match = re.search(r"\[[\s\S]*\]", raw)
            if not match:
                return []
            try:
                parsed = json.loads(match.group(0))
            except json.JSONDecodeError:
                return []
        if isinstance(parsed, dict):
            parsed = parsed.get("grades", [])
        return parsed if isinstance(parsed, list) else []

    @staticmethod
    def _retrieval_route(state: RAGState) -> str:
        minimum = max(1, int(os.getenv("RAG_MIN_RELEVANT_CHUNKS", "1")))
        return "llm_call" if len(state.get("graded_retrieved", [])) >= minimum else "web_search"

    def web_search(self, state: RAGState) -> dict[str, Any]:
        """Use Tavily only when document retrieval cannot support the query."""
        api_key = os.getenv("TAVILY_API_KEY", "").strip()
        if not api_key:
            raise RuntimeError("TAVILY_API_KEY is not configured")
        import httpx

        response = httpx.post(
            "https://api.tavily.com/search",
            headers={"Content-Type": "application/json"},
            json={
                "api_key": api_key,
                "query": state["query"],
                "search_depth": os.getenv("TAVILY_SEARCH_DEPTH", "basic"),
                "max_results": int(os.getenv("TAVILY_MAX_RESULTS", "5")),
                "include_answer": False,
            },
            timeout=20,
        )
        response.raise_for_status()
        payload = response.json()
        results = [
            {
                "title": item.get("title", ""),
                "url": item.get("url", ""),
                "content": item.get("content", ""),
            }
            for item in payload.get("results", [])
            if item.get("content")
        ]
        if not results:
            raise RuntimeError("Tavily returned no usable search results")
        logger.info("[RAG] corrective Tavily search returned %d results", len(results))
        return {"web_results": results, "used_web_search": True, "retrieved": []}

    def search_document_ids(self, *, user_id: str, query: str) -> list[str]:
        """Search 100 chunks and return unique document IDs in rank order."""
        query = query.strip()
        if not query:
            raise ValueError("A search query is required")
        logger.info("[SEARCH] embedding query user_id=%s query_length=%d", user_id, len(query))
        pinecone = self._pinecone()
        embeddings = pinecone.inference.embed(
            model=self.embedding_model,
            inputs=[query],
            parameters={"input_type": "query", "truncate": "END"},
        )
        result = self._index(pinecone).query(
            namespace=self._user_namespace(user_id),
            vector=embeddings.data[0].values,
            top_k=100,
            include_metadata=True,
        )
        logger.info("[SEARCH] Pinecone returned %d chunk matches", len(result.matches))
        document_ids: list[str] = []
        seen: set[str] = set()
        for match in result.matches:
            metadata = match.metadata if hasattr(match, "metadata") else match.get("metadata", {})
            document_id = str((metadata or {}).get("document_id", "")).strip()
            if document_id and document_id not in seen:
                seen.add(document_id)
                document_ids.append(document_id)
        logger.info("[SEARCH] unique ranked document_ids=%r", document_ids)
        return document_ids

    def lmm_call(self, state: RAGState) -> dict[str, Any]:
        return self._generate_answer(state, history=[])

    def chat_llm_call(self, state: ChatState) -> dict[str, Any]:
        return self._generate_answer(state, history=state.get("messages", []))

    def _generate_answer(self, state: RAGState, history: list[BaseMessage]) -> dict[str, Any]:
        document_context = "\n\n".join(
            f"[{item['document_name']}, page {item['page']}]\n{item['text']}" for item in state.get("retrieved", [])
        ) or "No relevant document chunks were retrieved."
        used_web_search = bool(state.get("used_web_search"))
        web_context = "\n\n".join(
            f"[{item['title']}] ({item['url']})\n{item['content']}"
            for item in state.get("web_results", [])
        )
        context = document_context
        if used_web_search:
            context = f"DOCUMENT CONTEXT:\n{document_context}\n\nWEB SEARCH RESULTS:\n{web_context}"
        system_instruction = (
            "Answer using the supplied context. Combine relevant facts without repeating them. "
            "Do not invent facts. Cite document sources as [Document Name, p. N]. "
            "When web search results are supplied, cite the relevant result URL in plain text."
        )
        if used_web_search:
            system_instruction += (
                " State once that the answer was not found in the uploaded documents and that a "
                "web search was performed. Clearly distinguish web-sourced information from "
                "information in the uploaded documents, and do not repeat that disclosure."
            )
        history_text = "\n".join(
            f"{message.type}: {message.content}" for message in history if message.content
        )
        user_prompt = (
            f"Conversation history:\n{history_text or '(new conversation)'}\n\n"
            f"Context:\n{context}\n\nQuestion: {state['query']}"
        )

        try:
            gemini = self._gemini()
            response = gemini.models.generate_content(
                model=self._gemini_model(),
                contents=user_prompt,
                config=types.GenerateContentConfig(
                    system_instruction=system_instruction,
                    temperature=0,
                ),
            )
            answer = response.text or ""
        except Exception as gemini_error:
            logger.warning(
                "Gemini LLM call failed; falling back to Grok: %s",
                gemini_error,
            )
            try:
                response = self._grok().chat.completions.create(
                    model=self.grok_model,
                    temperature=0,
                    messages=[
                        {"role": "system", "content": system_instruction},
                        *([{"role": "user", "content": history_text}] if history_text else []),
                        {"role": "user", "content": f"Context:\n{context}\n\nQuestion: {state['query']}"},
                    ],
                )
                answer = response.choices[0].message.content or ""
            except Exception as grok_error:
                raise RuntimeError("Both Gemini and Grok LLM calls failed") from grok_error
        if used_web_search:
            prefix = "The answer was not found in the uploaded documents, so a web search was performed. "
            # The disclosure is enforced in code. Remove any equivalent
            # disclosure generated by the model first so it appears once.
            answer = re.sub(
                r"^\s*The answer was not found in the uploaded documents[^.!?]*[.!?]\s*",
                "",
                answer,
                count=1,
                flags=re.IGNORECASE,
            )
            answer = prefix + answer.lstrip()

        citations = []
        seen_sources = set()
        for item in state["retrieved"]:
            source_key = (item["document_id"], item["page"])
            if source_key not in seen_sources:
                seen_sources.add(source_key)
                citations.append({
                    "document_id": item["document_id"],
                    "document_name": item["document_name"],
                    "page": item["page"],
                    "snippet": item["text"][:240],
                })
        if used_web_search:
            seen_urls = set()
            for item in state.get("web_results", []):
                url = item.get("url", "").strip()
                if not url or url in seen_urls:
                    continue
                seen_urls.add(url)
                citations.append({
                    "document_id": "web-search",
                    "document_name": item.get("title", "Web search result"),
                    "page": 0,
                    "snippet": item.get("content", "")[:240],
                    "url": url,
                })
        result = {
            "answer": answer,
            "citations": citations,
        }
        if "messages" in state:
            # The current HumanMessage is already in the checkpointed input;
            # append only the model response to avoid duplicating user turns.
            result["messages"] = [AIMessage(content=answer)]
        return result
    def _user_namespace(self, user_id: str) -> str:
        user_id = user_id.strip()
        if not user_id or any(character in user_id for character in " /\\"):
            raise ValueError("Invalid user ID for Pinecone namespace")
        return f"user_{user_id}"

    def ask(self, *, user_id: str, query: str) -> dict[str, Any]:
        result = self._graph.invoke(
            {
                "user_id": user_id,
                "query": query.strip(),
            }
        )
        return {"answer": result["answer"], "sources": result["citations"]}

    def ask_chat(self, *, user_id: str, document_ids: list[str], query: str, thread_id: str) -> dict[str, Any]:
        if not hasattr(self, "_chat_graph"):
            raise RuntimeError("The PostgreSQL chat checkpointer has not been initialized")
        query = query.strip()
        document_ids = list(dict.fromkeys(item.strip() for item in document_ids if item.strip()))
        if not query:
            raise ValueError("A search query is required")
        if not document_ids:
            raise ValueError("At least one document ID is required")
        result = self._chat_graph.invoke(
            {"user_id": user_id, "document_ids": document_ids, "query": query,
             "messages": [HumanMessage(content=query)]},
            config={"configurable": {"thread_id": thread_id}},
        )
        return {"answer": result["answer"], "sources": result["citations"], "thread_id": thread_id}

    def delete_document(self, *, user_id: str, document_id: str) -> None:
        index = self._index(self._pinecone())
        index.delete(
            namespace=self._user_namespace(user_id),
            filter={
                "document_id": {"$eq": document_id},
            },
        )

rag_pipeline = PDFRAGPipeline()
