from dotenv import load_dotenv
from contextlib import asynccontextmanager
from pathlib import Path

# Resolve the environment file relative to this module instead of the current
# shell directory. This also works with `uvicorn --app-dir genai_backend`.
load_dotenv(Path(__file__).resolve().parent / ".env")

from fastapi import FastAPI

from api.documents import router as documents_router


@asynccontextmanager
async def lifespan(_app: FastAPI):
    # Chat threads/checkpointing are temporarily disabled because that
    # section is incomplete. The document query endpoint does not require it.
    yield


app = FastAPI(lifespan=lifespan)
app.include_router(documents_router, prefix="/api/v1")
# Temporarily disabled until chat-thread persistence is complete:
# app.include_router(chat_sessions_router, prefix="/api/v1")


@app.get("/")
async def root():
    return {"message": "Hello World"}
