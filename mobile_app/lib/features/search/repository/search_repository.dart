import '../../../../core/utils/app_formatters.dart';
import '../../dashboard/repository/models/document_item.dart';
import '../api/search_api_client.dart';
import '../models/search_model.dart';
import '../utils/score_normalizer.dart';

abstract class ISearchRepository {
  Future<List<DocumentItem>> searchDocuments(
    String query, {
    List<DocumentItem> libraryDocs = const [],
  });
}

class SearchRepository implements ISearchRepository {
  final SearchApiClient _apiClient;

  SearchRepository({SearchApiClient? apiClient})
      : _apiClient = apiClient ?? SearchApiClient();

  @override
  Future<List<DocumentItem>> searchDocuments(
    String query, {
    List<DocumentItem> libraryDocs = const [],
  }) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return const [];

    final response = await _apiClient.searchDocuments(
      DocumentSearchRequestModel(query: trimmed),
      throwOnError: true,
    );

    final allScores = response.documents.map((d) => d.score).toList();

    return response.documents.map((res) {
      DocumentItem? libDoc;
      for (final doc in libraryDocs) {
        if (doc.id == res.documentId ||
            doc.title.toLowerCase() == res.filename.toLowerCase()) {
          libDoc = doc;
          break;
        }
      }

      final statusTag = ScoreNormalizer.formatMatchTag(res.score, allScores);
      final type = _inferType(res.filename, res.mimeType ?? '');
      final isAudio = type == DocumentType.audio;
      final duration = libDoc?.duration;
      final fileSize = libDoc?.fileSize ??
          (isAudio ? 'Audio' : type.name.toUpperCase());
      final date = libDoc?.date ?? AppFormatters.formatDate(DateTime.now());

      return DocumentItem(
        id: res.documentId,
        title: res.filename,
        type: type,
        fileSize: fileSize,
        date: date,
        statusTag: statusTag,
        isStatusHighlighted: true,
        duration: duration,
        isSelected: false,
        cloudinaryUrl: res.cloudinaryUrl ?? libDoc?.cloudinaryUrl,
        transcriptionUrl: res.transcriptionUrl ?? libDoc?.transcriptionUrl,
      );
    }).toList();
  }

  DocumentType _inferType(String filename, [String mimeType = '']) {
    final lower = filename.toLowerCase();
    final lowerMime = mimeType.toLowerCase();
    if (lowerMime.startsWith('image/') ||
        lower.endsWith('.png') ||
        lower.endsWith('.jpg') ||
        lower.endsWith('.jpeg') ||
        lower.endsWith('.webp')) {
      return DocumentType.image;
    }
    if (lowerMime.startsWith('audio/') ||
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
}
