import '../../../core/utils/app_formatters.dart';
import '../api/document_api_client.dart';
import '../models/document_response_model.dart';
import 'models/document_item.dart';

abstract class IDocumentRepository {
  Future<List<DocumentItem>> getDocuments();
  Future<DashboardMetrics> getMetrics();
  Future<bool> deleteDocument(String documentId);
  Future<List<String>> deleteDocuments(List<String> documentIds);
}

class DocumentRepository implements IDocumentRepository {
  final DocumentApiClient _apiClient;

  DocumentRepository({DocumentApiClient? apiClient})
      : _apiClient = apiClient ?? DocumentApiClient();

  @override
  Future<List<DocumentItem>> getDocuments() async {
    final response = await _apiClient.getDocuments();
    return response.documents.map(_mapToDocumentItem).toList();
  }

  @override
  Future<DashboardMetrics> getMetrics() async {
    final metrics = await _apiClient.getDashboardMetrics();
    return DashboardMetrics(
      synthesizedDocsCount: metrics.synthesizedDocsCount,
      audioNotesHours: metrics.audioNotesHours,
      confidencePercentage: metrics.confidencePercentage,
    );
  }

  @override
  Future<bool> deleteDocument(String documentId) async {
    return _apiClient.deleteDocument(documentId, throwOnError: true);
  }

  @override
  Future<List<String>> deleteDocuments(List<String> documentIds) async {
    return _apiClient.deleteDocuments(documentIds, throwOnError: true);
  }

  DocumentItem _mapToDocumentItem(DocumentMetadataModel doc) {
    final filename = doc.filename;
    final mimeType = doc.mimeType ?? '';
    final type = _inferType(filename, mimeType);
    final isAudio = type == DocumentType.audio;

    final createdAt = doc.createdAt != null
        ? DateTime.tryParse(doc.createdAt!) ?? DateTime.now()
        : DateTime.now();

    final fileSizeStr = doc.sizeBytes > 0
        ? AppFormatters.formatBytes(doc.sizeBytes)
        : (isAudio ? 'Audio' : '0 B');

    return DocumentItem(
      id: doc.resolvedId,
      title: filename,
      type: type,
      fileSize: fileSizeStr,
      date: AppFormatters.formatDate(createdAt),
      statusTag: _formatStatusTag(doc.status),
      isStatusHighlighted: doc.status.toLowerCase() == 'completed' ||
          doc.status == 'Parsed' ||
          doc.status == 'Voice Transcribed' ||
          doc.status == 'Analyzed',
      duration: isAudio && doc.sizeBytes > 0
          ? AppFormatters.formatBytes(doc.sizeBytes)
          : null,
      isSelected: false,
      cloudinaryUrl: doc.cloudinaryUrl,
      transcriptionUrl: doc.transcriptionUrl,
    );
  }

  DocumentType _inferType(String filename, String mimeType) {
    final lower = filename.toLowerCase();
    if (mimeType.startsWith('image/') ||
        lower.endsWith('.png') ||
        lower.endsWith('.jpg') ||
        lower.endsWith('.jpeg') ||
        lower.endsWith('.webp')) {
      return DocumentType.image;
    }
    if (mimeType.startsWith('audio/') ||
        lower.endsWith('.mp3') ||
        lower.endsWith('.wav') ||
        lower.endsWith('.m4a') ||
        lower.endsWith('.aac') ||
        lower.endsWith('.ogg') ||
        lower.endsWith('.flac')) {
      return DocumentType.audio;
    }
    if (lower.endsWith('.docx') || lower.endsWith('.doc')) {
      return DocumentType.docx;
    }
    return DocumentType.pdf;
  }

  String _formatStatusTag(String? status) {
    if (status == null || status.isEmpty) return 'Ready';
    switch (status.toLowerCase()) {
      case 'completed':
        return 'Parsed';
      case 'processing':
        return 'Processing';
      case 'failed':
        return 'Failed';
      default:
        return status;
    }
  }
}
