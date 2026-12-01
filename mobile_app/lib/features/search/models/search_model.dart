import 'package:equatable/equatable.dart';

class DocumentSearchRequestModel extends Equatable {
  final String query;

  const DocumentSearchRequestModel({required this.query});

  factory DocumentSearchRequestModel.fromJson(Map<String, dynamic> json) {
    return DocumentSearchRequestModel(
      query: json['query'] as String? ?? '',
    );
  }

  Map<String, dynamic> toJson() => {'query': query};

  @override
  List<Object?> get props => [query];
}

class DocumentSearchResultModel extends Equatable {
  final String documentId;
  final String filename;
  final String? cloudinaryUrl;
  final double? score;
  final String? mimeType;
  final String? transcriptionUrl;

  const DocumentSearchResultModel({
    required this.documentId,
    required this.filename,
    this.cloudinaryUrl,
    this.score,
    this.mimeType,
    this.transcriptionUrl,
  });

  factory DocumentSearchResultModel.fromJson(Map<String, dynamic> json) {
    return DocumentSearchResultModel(
      documentId:
          json['document_id'] as String? ?? json['id'] as String? ?? '',
      filename: json['filename'] as String? ?? json['title'] as String? ?? '',
      cloudinaryUrl: json['cloudinary_url'] as String?,
      score: (json['score'] as num?)?.toDouble(),
      mimeType: json['mime_type'] as String?,
      transcriptionUrl: json['transcription_url'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'document_id': documentId,
        'filename': filename,
        if (cloudinaryUrl != null) 'cloudinary_url': cloudinaryUrl,
        if (score != null) 'score': score,
        if (mimeType != null) 'mime_type': mimeType,
        if (transcriptionUrl != null) 'transcription_url': transcriptionUrl,
      };

  @override
  List<Object?> get props => [
        documentId,
        filename,
        cloudinaryUrl,
        score,
        mimeType,
        transcriptionUrl,
      ];
}

class DocumentSearchResponseModel extends Equatable {
  final String query;
  final List<DocumentSearchResultModel> documents;

  const DocumentSearchResponseModel({
    required this.query,
    this.documents = const [],
  });

  factory DocumentSearchResponseModel.fromJson(Map<String, dynamic> json) {
    final docsList = json['documents'] as List<dynamic>? ?? [];
    return DocumentSearchResponseModel(
      query: json['query'] as String? ?? '',
      documents: docsList
          .map((e) =>
              DocumentSearchResultModel.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  Map<String, dynamic> toJson() => {
        'query': query,
        'documents': documents.map((e) => e.toJson()).toList(),
      };

  @override
  List<Object?> get props => [query, documents];
}
