import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:mobile_app/core/constants/api_constants.dart';
import 'package:mobile_app/features/search/api/search_api_client.dart';
import 'package:mobile_app/features/search/models/search_model.dart';

class MockDio extends Mock implements Dio {}

void main() {
  late MockDio mockDio;
  late SearchApiClient apiClient;

  setUp(() {
    mockDio = MockDio();
    apiClient = SearchApiClient(dio: mockDio);
  });

  group('SearchApiClient Tests', () {
    test('returns DocumentSearchResponseModel on HTTP 200', () async {
      when(() => mockDio.post(
            ApiConstants.searchDocuments,
            data: any(named: 'data'),
          )).thenAnswer(
        (_) async => Response(
          requestOptions: RequestOptions(path: ApiConstants.searchDocuments),
          statusCode: 200,
          data: {
            'query': 'audit risk',
            'documents': [
              {
                'document_id': 'doc_search_1',
                'filename': 'Risk_Assessment.pdf',
                'score': 0.88,
              },
            ],
          },
        ),
      );

      final result = await apiClient.searchDocuments(
        const DocumentSearchRequestModel(query: 'audit risk'),
      );

      expect(result.query, equals('audit risk'));
      expect(result.documents.length, equals(1));
      expect(result.documents.first.documentId, equals('doc_search_1'));
      expect(result.documents.first.score, equals(0.88));
    });

    test('returns empty documents on exception when throwOnError is false', () async {
      when(() => mockDio.post(
            ApiConstants.searchDocuments,
            data: any(named: 'data'),
          )).thenThrow(
        DioException(
          requestOptions: RequestOptions(path: ApiConstants.searchDocuments),
          type: DioExceptionType.connectionTimeout,
        ),
      );

      final result = await apiClient.searchDocuments(
        const DocumentSearchRequestModel(query: 'failing query'),
        throwOnError: false,
      );

      expect(result.query, equals('failing query'));
      expect(result.documents, isEmpty);
    });

    test('rethrows exception on failure when throwOnError is true', () async {
      when(() => mockDio.post(
            ApiConstants.searchDocuments,
            data: any(named: 'data'),
          )).thenThrow(
        DioException(
          requestOptions: RequestOptions(path: ApiConstants.searchDocuments),
          type: DioExceptionType.connectionError,
          error: 'Connection refused',
        ),
      );

      expect(
        () => apiClient.searchDocuments(
          const DocumentSearchRequestModel(query: 'failing query'),
          throwOnError: true,
        ),
        throwsA(isA<DioException>()),
      );
    });

    test('respects networkDelay parameter', () async {
      final delayedClient = SearchApiClient(
        dio: mockDio,
        networkDelay: const Duration(milliseconds: 50),
      );

      when(() => mockDio.post(
            ApiConstants.searchDocuments,
            data: any(named: 'data'),
          )).thenAnswer(
        (_) async => Response(
          requestOptions: RequestOptions(path: ApiConstants.searchDocuments),
          statusCode: 200,
          data: {
            'query': 'delayed',
            'documents': [],
          },
        ),
      );

      final stopwatch = Stopwatch()..start();
      await delayedClient.searchDocuments(
        const DocumentSearchRequestModel(query: 'delayed'),
      );
      stopwatch.stop();

      expect(stopwatch.elapsedMilliseconds, greaterThanOrEqualTo(40));
    });
  });
}
