from datetime import datetime
from typing import TypedDict

from pydantic import BaseModel, Field


class ChatSessionState(TypedDict, total=False):
    id: str
    user_id: str
    title: str
    created_at: datetime
    documents: list[dict[str, str]]


class DocumentChatRequest(BaseModel):
    document_ids: list[str] = Field(min_length=1, max_length=100)
    query: str = Field(min_length=2, max_length=4000)
    session_id: str | None = None


class DocumentChatResponse(BaseModel):
    session_id: str
    thread_id: str
    answer: str
    sources: list["QueryCitation"]


class DocumentQueryRequest(BaseModel):
    query: str = Field(min_length=2, max_length=4000)


class QueryCitation(BaseModel):
    document_id: str
    document_name: str
    page: int
    snippet: str | None = None
    url: str | None = None


class DocumentQueryResponse(BaseModel):
    answer: str
    sources: list[QueryCitation]


class MultiDocumentQueryResponse(BaseModel):
    answer: str
    sources: list[QueryCitation]
