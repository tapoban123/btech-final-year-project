import io
from unittest.mock import MagicMock, patch

import pytest
from fastapi.testclient import TestClient

from main import app
from api.documents import USER_ID
from services.rag_pipeline import PDFRAGPipeline


@pytest.fixture
def client():
    return TestClient(app)


def test_audio_upload_invalid_audio_format(client):
    audio_bytes = b"fake-data"
    txt_bytes = b"Sample transcription"

    files = {
        "audio_file": ("test.exe", io.BytesIO(audio_bytes), "application/octet-stream"),
        "transcription_file": ("transcript.txt", io.BytesIO(txt_bytes), "text/plain"),
    }
    response = client.post("/api/v1/documents/upload/audio", files=files)
    assert response.status_code == 400
    assert response.json()["detail"]["code"] == "INVALID_AUDIO_FORMAT"


def test_audio_upload_invalid_transcription_format(client):
    audio_bytes = b"fake-audio"
    doc_bytes = b"Sample doc"

    files = {
        "audio_file": ("recording.m4a", io.BytesIO(audio_bytes), "audio/m4a"),
        "transcription_file": ("transcript.pdf", io.BytesIO(doc_bytes), "application/pdf"),
    }
    response = client.post("/api/v1/documents/upload/audio", files=files)
    assert response.status_code == 400
    assert response.json()["detail"]["code"] == "INVALID_TRANSCRIPTION_FORMAT"


def test_audio_upload_empty_audio_file(client):
    files = {
        "audio_file": ("recording.mp3", io.BytesIO(b""), "audio/mpeg"),
        "transcription_file": ("transcript.txt", io.BytesIO(b"hello world"), "text/plain"),
    }
    response = client.post("/api/v1/documents/upload/audio", files=files)
    assert response.status_code == 400
    assert response.json()["detail"]["code"] == "EMPTY_AUDIO_FILE"


def test_audio_upload_empty_transcription_file(client):
    files = {
        "audio_file": ("recording.mp3", io.BytesIO(b"ID3...audio"), "audio/mpeg"),
        "transcription_file": ("transcript.txt", io.BytesIO(b""), "text/plain"),
    }
    response = client.post("/api/v1/documents/upload/audio", files=files)
    assert response.status_code == 400
    assert response.json()["detail"]["code"] == "EMPTY_TRANSCRIPTION_FILE"


def test_audio_upload_success_flow(client):
    audio_bytes = b"fake-audio-content-mp3"
    txt_bytes = b"This is the spoken transcript of the audio memo."

    mock_audio_cloudinary = {
        "public_id": "test-uuid_audio",
        "secure_url": "https://res.cloudinary.com/test/video/upload/v123/test-uuid_audio.mp3",
        "asset_id": "asset-audio-123",
        "resource_type": "video",
    }
    mock_txt_cloudinary = {
        "public_id": "test-uuid_transcript",
        "secure_url": "https://res.cloudinary.com/test/raw/upload/v123/test-uuid_transcript.txt",
        "asset_id": "asset-txt-123",
        "resource_type": "raw",
    }

    def mock_upload(file_data, **kwargs):
        if kwargs.get("resource_type") == "video":
            return mock_audio_cloudinary
        return mock_txt_cloudinary

    with (
        patch("api.documents.cloudinary_storage.upload", side_effect=mock_upload) as mock_cld_upload,
        patch("api.documents.storage.save_metadata") as mock_save_meta,
        patch("api.documents.storage.update_metadata") as mock_update_meta,
        patch("api.documents.rag_pipeline.prepare_document") as mock_prepare_rag,
    ):
        files = {
            "audio_file": ("meeting_notes.mp3", io.BytesIO(audio_bytes), "audio/mpeg"),
            "transcription_file": ("meeting_notes_transcript.txt", io.BytesIO(txt_bytes), "text/plain"),
        }
        response = client.post("/api/v1/documents/upload/audio", files=files)

        assert response.status_code == 201
        data = response.json()
        assert data["status"] == "completed"
        assert data["filename"] == "meeting_notes.mp3"
        assert data["content_type"] == "audio/mpeg"
        assert data["cloudinary_url"] == "https://res.cloudinary.com/test/video/upload/v123/test-uuid_audio.mp3"
        assert data["transcription_url"] == "https://res.cloudinary.com/test/raw/upload/v123/test-uuid_transcript.txt"

        # Verify Cloudinary was called twice: once for audio (video) and once for txt (raw)
        assert mock_cld_upload.call_count == 2
        calls = mock_cld_upload.call_args_list
        assert calls[0].kwargs["resource_type"] == "video"
        assert calls[1].kwargs["resource_type"] == "raw"

        # Verify Supabase save_metadata was passed both URLs
        mock_save_meta.assert_called_once()
        saved_meta = mock_save_meta.call_args[0][0]
        assert saved_meta["original_filename"] == "meeting_notes.mp3"
        assert saved_meta["cloudinary_url"] == mock_audio_cloudinary["secure_url"]
        assert saved_meta["transcription_url"] == mock_txt_cloudinary["secure_url"]

        # Verify RAG preparation ingested the transcript with document_name = audio_filename
        mock_prepare_rag.assert_called_once()
        rag_kwargs = mock_prepare_rag.call_args[1]
        assert rag_kwargs["document_name"] == "meeting_notes.mp3"
        assert rag_kwargs["content_type"] == "text/plain"
        assert rag_kwargs["file_data"] == txt_bytes

        # Verify final status update to completed
        mock_update_meta.assert_called_once_with(saved_meta["id"], status="completed")


def test_audio_deletion_cleans_both_cloudinary_assets(client):
    doc_id = "audio-doc-123"
    mock_record = {
        "id": doc_id,
        "document_id": doc_id,
        "user_id": USER_ID,
        "original_filename": "voice_note.m4a",
        "content_type": "audio/m4a",
        "cloudinary_public_id": f"{doc_id}_audio",
        "cloudinary_resource_type": "video",
        "transcription_public_id": f"{doc_id}_transcript",
        "transcription_url": "https://res.cloudinary.com/test/raw/upload/voice_note.txt",
    }

    with (
        patch("api.documents.storage.get_metadata", return_value=mock_record),
        patch("api.documents.rag_pipeline.delete_document") as mock_rag_del,
        patch("api.documents.cloudinary_storage.delete") as mock_cld_del,
        patch("api.documents.storage.delete_document_metadata") as mock_db_del,
    ):
        response = client.delete(f"/api/v1/documents/{doc_id}")
        assert response.status_code == 200
        assert response.json() == {"document_id": doc_id, "status": "deleted"}

        mock_rag_del.assert_called_once_with(user_id=USER_ID, document_id=doc_id)
        # Verify Cloudinary was deleted twice: audio and transcript
        assert mock_cld_del.call_count == 2
        calls = mock_cld_del.call_args_list
        assert calls[0].kwargs["public_id"] == f"{doc_id}_audio"
        assert calls[1].kwargs["public_id"] == f"{doc_id}_transcript"
        assert calls[1].kwargs["resource_type"] == "raw"
        mock_db_del.assert_called_once_with(doc_id, USER_ID)


def test_rag_pipeline_extract_text_node():
    pipeline = PDFRAGPipeline.__new__(PDFRAGPipeline)
    sample_text = "This is test transcript content.\nWith multiple lines."
    result = pipeline.extract_text({"file_bytes": sample_text.encode("utf-8")})
    assert "pages" in result
    assert len(result["pages"]) == 1
    assert result["pages"][0]["page"] == 1
    assert result["pages"][0]["text"] == sample_text


def test_list_and_search_documents_exposes_transcription_url(client):
    mock_records = [
        {
            "id": "doc-audio-1",
            "document_id": "doc-audio-1",
            "original_filename": "interview.m4a",
            "size_bytes": 500000,
            "status": "completed",
            "created_at": "2026-11-30T10:00:00Z",
            "cloudinary_url": "https://res.cloudinary.com/test/video/upload/interview.m4a",
            "mime_type": "audio/m4a",
            "content_type": "audio/m4a",
            "transcription_url": "https://res.cloudinary.com/test/raw/upload/interview.txt",
        }
    ]

    # Test list_documents
    with patch("api.documents.storage.list_metadata", return_value=mock_records):
        response = client.get("/api/v1/documents")
        assert response.status_code == 200
        docs = response.json()["documents"]
        assert len(docs) == 1
        assert docs[0]["transcription_url"] == "https://res.cloudinary.com/test/raw/upload/interview.txt"
        assert docs[0]["mime_type"] == "audio/m4a"

    # Test search_documents
    mock_matches = [{"document_id": "doc-audio-1", "score": 0.88}]
    with (
        patch("api.documents.rag_pipeline.search_documents", return_value=mock_matches),
        patch("api.documents.storage.get_metadata_for_ids", return_value=mock_records),
    ):
        search_res = client.post("/api/v1/documents/search", json={"query": "interview transcription"})
        assert search_res.status_code == 200
        search_docs = search_res.json()["documents"]
        assert len(search_docs) == 1
        assert search_docs[0]["document_id"] == "doc-audio-1"
        assert search_docs[0]["mime_type"] == "audio/m4a"
        assert search_docs[0]["transcription_url"] == "https://res.cloudinary.com/test/raw/upload/interview.txt"
