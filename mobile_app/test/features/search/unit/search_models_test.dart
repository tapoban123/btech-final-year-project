import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app/features/search/models/search_model.dart';

void main() {
  group('Search Models Unit Tests', () {
    test('DocumentSearchRequestModel serializes correctly', () {
      const request = DocumentSearchRequestModel(query: 'revenue Q3');
      final json = request.toJson();
      expect(json['query'], equals('revenue Q3'));
      expect(DocumentSearchRequestModel.fromJson(json), equals(request));
    });

    test('DocumentSearchResultModel deserializes correctly with scores and fallback keys', () {
      final json = {
        'document_id': 'doc_123',
        'filename': 'Q3_Report.pdf',
        'cloudinary_url': 'https://res.cloudinary.com/test.pdf',
        'score': 0.885,
      };

      final result = DocumentSearchResultModel.fromJson(json);
      expect(result.documentId, equals('doc_123'));
      expect(result.filename, equals('Q3_Report.pdf'));
      expect(result.cloudinaryUrl, equals('https://res.cloudinary.com/test.pdf'));
      expect(result.score, equals(0.885));

      final jsonFallback = {
        'id': 'doc_fallback',
        'title': 'Fallback.pdf',
      };
      final fallbackResult = DocumentSearchResultModel.fromJson(jsonFallback);
      expect(fallbackResult.documentId, equals('doc_fallback'));
      expect(fallbackResult.filename, equals('Fallback.pdf'));
      expect(fallbackResult.score, isNull);
    });

    test('DocumentSearchResponseModel deserializes results list with scores', () {
      final json = {
        'query': 'freight logistics',
        'documents': [
          {
            'document_id': 'doc_1',
            'filename': 'freight.pdf',
            'score': 0.92,
          },
          {
            'document_id': 'doc_2',
            'filename': 'logistics.docx',
            'score': 0.81,
          },
        ],
      };

      final response = DocumentSearchResponseModel.fromJson(json);
      expect(response.query, equals('freight logistics'));
      expect(response.documents.length, equals(2));
      expect(response.documents.first.filename, equals('freight.pdf'));
      expect(response.documents.first.score, equals(0.92));
      expect(response.documents[1].score, equals(0.81));
    });
  });
}
