import 'package:equatable/equatable.dart';
import '../../../dashboard/repository/models/document_item.dart';

enum MessageSender {
  user,
  assistant,
}

class CitationItem extends Equatable {
  static final RegExp _pagePrefixRegex = RegExp(
    r'^(?:pages?|pg\.?|pp?\.?)\s*[:.]?\s*(.+)$',
    caseSensitive: false,
  );
  static final RegExp _numericListRegex = RegExp(r'^\d+(?:\s*,\s*\d+)*$');
  static final RegExp _digitsRegex = RegExp(r'\d+');

  final String documentId;
  final String title;
  final String reference;
  final List<int> pages;
  final DocumentType type;
  final String? url;
  final String? transcriptionUrl;

  const CitationItem({
    this.documentId = '',
    required this.title,
    required this.reference,
    this.pages = const [],
    required this.type,
    this.url,
    this.transcriptionUrl,
  });

  /// Positive matched page numbers in relevance order.
  /// Images are always single-page and do not expose page numbers.
  List<int> get resolvedPages {
    if (type == DocumentType.image) return const [];
    final explicit = pages.where((p) => p > 0).toList(growable: false);
    if (explicit.isNotEmpty) return explicit;

    final trimmed = reference.trim();
    if (trimmed.isEmpty) return const [];

    String? candidate;
    final prefixMatch = _pagePrefixRegex.firstMatch(trimmed);
    if (prefixMatch != null) {
      candidate = prefixMatch.group(1);
    } else if (_numericListRegex.hasMatch(trimmed)) {
      candidate = trimmed;
    }
    if (candidate == null) return const [];

    final parsed = <int>[];
    for (final match in _digitsRegex.allMatches(candidate)) {
      final value = int.tryParse(match.group(0)!);
      if (value != null && value > 0 && !parsed.contains(value)) {
        parsed.add(value);
      }
    }
    return parsed;
  }

  /// First matched page number (1-indexed) to jump to in the PDF viewer.
  int get targetPage {
    final resolved = resolvedPages;
    return resolved.isNotEmpty ? resolved.first : 1;
  }

  /// Clean, human-readable location text for display in Sources (e.g.
  /// `'Page 4'` or `'Pages 10, 12'`). Always empty for images.
  String get formattedReference {
    if (type == DocumentType.image) return '';
    final resolved = resolvedPages;
    if (resolved.isNotEmpty) {
      if (resolved.length == 1) {
        return 'Page ${resolved.first}';
      }
      return 'Pages ${resolved.join(', ')}';
    }
    return reference.trim();
  }

  CitationItem copyWith({
    String? documentId,
    String? title,
    String? reference,
    List<int>? pages,
    DocumentType? type,
    String? url,
    String? transcriptionUrl,
  }) {
    return CitationItem(
      documentId: documentId ?? this.documentId,
      title: title ?? this.title,
      reference: reference ?? this.reference,
      pages: pages ?? this.pages,
      type: type ?? this.type,
      url: url ?? this.url,
      transcriptionUrl: transcriptionUrl ?? this.transcriptionUrl,
    );
  }

  @override
  List<Object?> get props => [
        documentId,
        title,
        reference,
        pages,
        type,
        url,
        transcriptionUrl,
      ];
}

class SynthesisPoint extends Equatable {
  final int number;
  final String title;
  final String description;
  final String? highlight;

  const SynthesisPoint({
    required this.number,
    required this.title,
    required this.description,
    this.highlight,
  });

  @override
  List<Object?> get props => [number, title, description, highlight];
}

class ChatMessage extends Equatable {
  final String id;
  final MessageSender sender;
  final String content;
  final String timestamp;
  final List<SynthesisPoint> synthesisPoints;
  final List<CitationItem> citations;
  final bool isAccurateFeedbackGiven;

  const ChatMessage({
    required this.id,
    required this.sender,
    required this.content,
    required this.timestamp,
    this.synthesisPoints = const [],
    this.citations = const [],
    this.isAccurateFeedbackGiven = false,
  });

  ChatMessage copyWith({
    String? id,
    MessageSender? sender,
    String? content,
    String? timestamp,
    List<SynthesisPoint>? synthesisPoints,
    List<CitationItem>? citations,
    bool? isAccurateFeedbackGiven,
  }) {
    return ChatMessage(
      id: id ?? this.id,
      sender: sender ?? this.sender,
      content: content ?? this.content,
      timestamp: timestamp ?? this.timestamp,
      synthesisPoints: synthesisPoints ?? this.synthesisPoints,
      citations: citations ?? this.citations,
      isAccurateFeedbackGiven:
          isAccurateFeedbackGiven ?? this.isAccurateFeedbackGiven,
    );
  }

  @override
  List<Object?> get props => [
        id,
        sender,
        content,
        timestamp,
        synthesisPoints,
        citations,
        isAccurateFeedbackGiven,
      ];
}

class ActiveRAGContext extends Equatable {
  final String id;
  final String title;
  final DocumentType type;

  const ActiveRAGContext({
    required this.id,
    required this.title,
    required this.type,
  });

  @override
  List<Object?> get props => [id, title, type];
}
