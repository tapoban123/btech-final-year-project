from datetime import datetime

from pydantic import BaseModel, Field


class DocumentUploadResponse(BaseModel):
    id: str | None = None
    document_id: str | None = None
    filename: str
    content_type: str
    size_bytes: int
    status: str
    message: str
    cloudinary_public_id: str | None = None


class DocumentBatchUploadResponse(BaseModel):
    total_files: int
    successful: int
    failed: int
    results: list[DocumentUploadResponse]


MULTI_FILE_UPLOAD_OPENAPI_EXTRA = {
    "requestBody": {
        "content": {
            "multipart/form-data": {
                "schema": {
                    "type": "object",
                    "required": ["files"],
                    "properties": {
                        "files": {
                            "type": "array",
                            "items": {"type": "string", "format": "binary"},
                            "description": "One or more PDF or image files (PNG, JPEG, WebP).",
                        },
                    },
                }
            }
        }
    }
}


class ImageBatchUploadResponse(DocumentBatchUploadResponse):
    pass


class AudioDocumentUploadResponse(BaseModel):
    id: str | None = None
    document_id: str | None = None
    filename: str
    content_type: str
    size_bytes: int
    status: str
    message: str
    cloudinary_public_id: str | None = None
    cloudinary_url: str | None = None
    transcription_public_id: str | None = None
    transcription_url: str | None = None


class DocumentMetadata(BaseModel):
    document_id: str
    filename: str
    size_bytes: int
    status: str
    created_at: datetime
    cloudinary_url: str | None = None
    mime_type: str | None = None
    transcription_url: str | None = None


class DocumentsResponse(BaseModel):
    documents: list[DocumentMetadata]


class DocumentSearchRequest(BaseModel):
    query: str = Field(min_length=2, max_length=4000)


class DocumentSearchResult(BaseModel):
    document_id: str
    filename: str
    cloudinary_url: str | None = None
    score: float | None = None
    mime_type: str | None = None
    transcription_url: str | None = None


class DocumentSearchResponse(BaseModel):
    query: str
    documents: list[DocumentSearchResult]
