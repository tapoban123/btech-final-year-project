import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:mobile_app/features/dashboard/repository/models/document_item.dart';
import 'package:mobile_app/features/search/api/search_api_client.dart';
import 'package:mobile_app/features/search/models/search_model.dart';
import 'package:mobile_app/features/search/repository/search_repository.dart';

class MockSearchApiClient extends Mock implements SearchApiClient {}

void main() {
  late MockSearchApiClient mockApiClient;
  late SearchRepository repository;

  setUpAll(() {
    registerFallbackValue(const DocumentSearchRequestModel(query: ''));
  });

  setUp(() {
    mockApiClient = MockSearchApiClient();
    repository = SearchRepository(apiClient: mockApiClient);
  });

  group('SearchRepository Tests', () {
    test('returns empty list immediately on empty or whitespace query', () async {
      final results = await repository.searchDocuments('   ');
      expect(results, isEmpty);
      verifyNever(() => mockApiClient.searchDocuments(any(), throwOnError: any(named: 'throwOnError')));
    });

    test('transforms DocumentSearchResultModel to DocumentItem with normalized score and inferred types', () async {
      when(() => mockApiClient.searchDocuments(
            any(),
            throwOnError: any(named: 'throwOnError'),
          )).thenAnswer(
        (_) async => const DocumentSearchResponseModel(
          query: 'machine learning',
          documents: [
            DocumentSearchResultModel(
              documentId: 'doc_1',
              filename: 'Report.pdf',
              score: 0.90,
              cloudinaryUrl: 'https://cloudinary.com/doc_1.pdf',
            ),
            DocumentSearchResultModel(
              documentId: 'doc_2',
              filename: 'Recording.wav',
              score: 0.81,
            ),
            DocumentSearchResultModel(
              documentId: 'doc_3',
              filename: 'Architecture.png',
              score: 0.72,
            ),
            DocumentSearchResultModel(
              documentId: 'doc_4',
              filename: 'Notes.docx',
              score: 0.63,
            ),
          ],
        ),
      );

      final results = await repository.searchDocuments('machine learning');

      expect(results.length, equals(4));
      // doc_1: score 0.90 -> 90% match, type pdf
      expect(results[0].id, equals('doc_1'));
      expect(results[0].type, equals(DocumentType.pdf));
      expect(results[0].statusTag, equals('90% match'));
      expect(results[0].cloudinaryUrl, equals('https://cloudinary.com/doc_1.pdf'));

      // doc_2: score 0.81 -> 81% match, type audio
      expect(results[1].id, equals('doc_2'));
      expect(results[1].type, equals(DocumentType.audio));
      expect(results[1].statusTag, equals('81% match'));

      // doc_3: score 0.72 -> 72% match, type image
      expect(results[2].id, equals('doc_3'));
      expect(results[2].type, equals(DocumentType.image));
      expect(results[2].statusTag, equals('72% match'));

      // doc_4: score 0.63 -> 63% match, type docx
      expect(results[3].id, equals('doc_4'));
      expect(results[3].type, equals(DocumentType.docx));
      expect(results[3].statusTag, equals('63% match'));
    });

    test('enriches document item metadata when matching document exists in libraryDocs', () async {
      const libraryDoc = DocumentItem(
        id: 'doc_existing',
        title: 'Board_Meeting.wav',
        type: DocumentType.audio,
        fileSize: '15.4 MB',
        date: 'Oct 14, 2026',
        duration: '12:45',
        statusTag: 'Ready',
        cloudinaryUrl: 'https://cloudinary.com/existing.wav',
      );

      when(() => mockApiClient.searchDocuments(
            any(),
            throwOnError: any(named: 'throwOnError'),
          )).thenAnswer(
        (_) async => const DocumentSearchResponseModel(
          query: 'board meeting',
          documents: [
            DocumentSearchResultModel(
              documentId: 'doc_existing',
              filename: 'Board_Meeting.wav',
              score: 0.95,
            ),
          ],
        ),
      );

      final results = await repository.searchDocuments(
        'board meeting',
        libraryDocs: [libraryDoc],
      );

      expect(results.length, equals(1));
      expect(results.first.duration, equals('12:45'));
      expect(results.first.fileSize, equals('15.4 MB'));
      expect(results.first.date, equals('Oct 14, 2026'));
      expect(results.first.cloudinaryUrl, equals('https://cloudinary.com/existing.wav'));
    });

    test('maps transcriptionUrl and audio mimeType from search response', () async {
      when(() => mockApiClient.searchDocuments(
            any(),
            throwOnError: any(named: 'throwOnError'),
          )).thenAnswer(
        (_) async => const DocumentSearchResponseModel(
          query: 'sprint review',
          documents: [
            DocumentSearchResultModel(
              documentId: 'audio_search_1',
              filename: 'Sprint_Review.aac',
              score: 0.91,
              cloudinaryUrl: 'https://res.cloudinary.com/test/video/upload/Sprint.aac',
              mimeType: 'audio/aac',
              transcriptionUrl: 'https://res.cloudinary.com/test/raw/upload/Sprint.txt',
            ),
          ],
        ),
      );

      final results = await repository.searchDocuments('sprint review');

      expect(results.length, 1);
      expect(results.first.type, DocumentType.audio);
      expect(results.first.cloudinaryUrl, 'https://res.cloudinary.com/test/video/upload/Sprint.aac');
      expect(results.first.transcriptionUrl, 'https://res.cloudinary.com/test/raw/upload/Sprint.txt');
    });

    test('rethrows exception when apiClient fails with throwOnError', () async {
      when(() => mockApiClient.searchDocuments(
            any(),
            throwOnError: any(named: 'throwOnError'),
          )).thenThrow(
        DioException(
          requestOptions: RequestOptions(path: '/search'),
          type: DioExceptionType.connectionError,
        ),
      );

      expect(
        () => repository.searchDocuments('test query'),
        throwsA(isA<DioException>()),
      );
    });
  });
}
