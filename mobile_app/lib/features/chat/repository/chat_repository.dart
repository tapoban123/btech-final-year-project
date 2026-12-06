import '../../dashboard/repository/models/document_item.dart';
import '../api/chat_api_client.dart';
import '../models/chat_history_model.dart';
import '../models/chat_query_model.dart';
import 'models/chat_message.dart';

abstract class IChatRepository {
  Future<List<ChatMessage>> getChatHistory();
  Future<List<ActiveRAGContext>> getActiveContexts();
  Future<ChatMessage> sendQuery(String userPrompt, List<String> contextIds);
}

class ChatRepository implements IChatRepository {
  final ChatApiClient _apiClient;

  ChatRepository({ChatApiClient? apiClient})
      : _apiClient = apiClient ?? ChatApiClient();

  @override
  Future<List<ChatMessage>> getChatHistory() async {
    final List<ChatHistoryItemModel> list =
        await _apiClient.getInitialChatHistory();
    return list.map((item) {
      final sender = item.sender == 'assistant'
          ? MessageSender.assistant
          : MessageSender.user;

      final points = item.points.map((p) {
        return SynthesisPoint(
          number: p.number,
          title: p.title,
          description: p.description,
          highlight: p.highlight,
        );
      }).toList();

      final citations = item.citations.map((c) {
        return CitationItem(
          title: c.title,
          reference: c.reference,
          type: _inferDocType(c.type, filename: c.title),
        );
      }).toList();

      return ChatMessage(
        id: item.id,
        sender: sender,
        content: item.content,
        timestamp: item.timestamp,
        synthesisPoints: points,
        citations: citations,
      );
    }).toList();
  }

  @override
  Future<List<ActiveRAGContext>> getActiveContexts() async {
    final list = await _apiClient.getActiveContexts();
    return list.map((c) {
      return ActiveRAGContext(
        id: c.id,
        title: c.title,
        type: _inferDocType(c.type),
      );
    }).toList();
  }

  @override
  Future<ChatMessage> sendQuery(
    String userPrompt,
    List<String> contextIds,
  ) async {
    final request = DocumentQueryRequestModel(query: userPrompt);
    final response = await _apiClient.sendQuery(request);

    final docsById = {
      for (final doc in response.documents)
        if (doc.resolvedId.isNotEmpty) doc.resolvedId: doc,
    };

    final pagesByKey = <String, List<int>>{};
    final sourcesByKey = <String, QueryCitationModel>{};

    for (final source in response.sources) {
      final key = source.documentId.isNotEmpty
          ? source.documentId
          : source.documentName;
      if (key.isEmpty) continue;
      sourcesByKey.putIfAbsent(key, () => source);
      if (source.page > 0) {
        final pages = pagesByKey.putIfAbsent(key, () => []);
        if (!pages.contains(source.page)) {
          pages.add(source.page);
        }
      }
    }

    final citations = <CitationItem>[];
    final addedKeys = <String>{};

    for (final doc in response.documents) {
      final key = doc.resolvedId.isNotEmpty ? doc.resolvedId : doc.filename;
      if (key.isEmpty || !addedKeys.add(key)) continue;

      final source = sourcesByKey[key] ??
          (doc.filename.isNotEmpty ? sourcesByKey[doc.filename] : null);
      final title = (doc.filename.isNotEmpty && doc.filename != 'Unknown')
          ? doc.filename
          : (source?.documentName.isNotEmpty == true
              ? source!.documentName
              : 'Document');
      final mime = _firstNonEmpty(doc.mimeType, source?.mimeType);
      final docType = _inferDocType(mime ?? '', filename: title);
      final rawPages = pagesByKey[key] ??
          (doc.filename.isNotEmpty ? pagesByKey[doc.filename] : null);
      final docPages = _sanitizePagesForType(rawPages, docType);

      citations.add(
        CitationItem(
          documentId: doc.resolvedId,
          title: title,
          reference: _formatPagesReference(docPages),
          pages: docPages,
          type: docType,
          url: _firstNonEmpty(doc.cloudinaryUrl, source?.cloudinaryUrl),
          transcriptionUrl:
              _firstNonEmpty(doc.transcriptionUrl, source?.transcriptionUrl),
        ),
      );
    }

    for (final entry in sourcesByKey.entries) {
      final key = entry.key;
      if (!addedKeys.add(key)) continue;
      final source = entry.value;
      final doc = docsById[source.documentId];
      final title = source.documentName.isNotEmpty
          ? source.documentName
          : (doc?.filename ?? 'Document');
      final mime = _firstNonEmpty(source.mimeType, doc?.mimeType);
      final docType = _inferDocType(mime ?? '', filename: title);
      final docPages = _sanitizePagesForType(pagesByKey[key], docType);

      citations.add(
        CitationItem(
          documentId: source.documentId,
          title: title,
          reference: _formatPagesReference(docPages),
          pages: docPages,
          type: docType,
          url: _firstNonEmpty(source.cloudinaryUrl, doc?.cloudinaryUrl),
          transcriptionUrl:
              _firstNonEmpty(source.transcriptionUrl, doc?.transcriptionUrl),
        ),
      );
    }

    return ChatMessage(
      id: 'msg_${DateTime.now().millisecondsSinceEpoch}',
      sender: MessageSender.assistant,
      content: response.answer.trim(),
      timestamp: 'Just now',
      citations: citations,
    );
  }

  String? _firstNonEmpty(String? primary, String? fallback) {
    if (primary != null && primary.trim().isNotEmpty) return primary.trim();
    if (fallback != null && fallback.trim().isNotEmpty) return fallback.trim();
    return null;
  }

  List<int> _sanitizePagesForType(List<int>? pages, DocumentType type) {
    if (type == DocumentType.image || pages == null || pages.isEmpty) {
      return const [];
    }
    return List<int>.unmodifiable(pages.where((p) => p > 0));
  }

  String _formatPagesReference(List<int> pages) {
    if (pages.isEmpty) return '';
    if (pages.length == 1) return 'Page ${pages.first}';
    return 'Pages ${pages.join(', ')}';
  }

  DocumentType _inferDocType(String typeStr, {String filename = ''}) {
    final lowerType = typeStr.toLowerCase();
    final lowerName = filename.toLowerCase();

    if (lowerType == 'image' ||
        lowerType.startsWith('image/') ||
        lowerName.endsWith('.jpg') ||
        lowerName.endsWith('.jpeg') ||
        lowerName.endsWith('.png') ||
        lowerName.endsWith('.webp') ||
        lowerName.endsWith('.gif')) {
      return DocumentType.image;
    }
    if (lowerType == 'audio' ||
        lowerType.startsWith('audio/') ||
        lowerName.endsWith('.mp3') ||
        lowerName.endsWith('.wav') ||
        lowerName.endsWith('.m4a') ||
        lowerName.endsWith('.aac') ||
        lowerName.endsWith('.ogg') ||
        lowerName.endsWith('.flac')) {
      return DocumentType.audio;
    }
    if (lowerType == 'docx' ||
        lowerType == 'txt' ||
        lowerType.startsWith('text/') ||
        lowerType.contains('wordprocessingml') ||
        lowerType == 'application/msword' ||
        lowerName.endsWith('.docx') ||
        lowerName.endsWith('.doc') ||
        lowerName.endsWith('.txt')) {
      return DocumentType.docx;
    }
    return DocumentType.pdf;
  }
}
