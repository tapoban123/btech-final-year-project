import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:mobile_app/core/constants/api_constants.dart';
import 'package:mobile_app/features/dashboard/api/document_api_client.dart';

class MockDio extends Mock implements Dio {}

void main() {
  late MockDio mockDio;
  late DocumentApiClient apiClient;

  setUp(() {
    mockDio = MockDio();
    apiClient = DocumentApiClient(dio: mockDio);
  });

  group('DocumentApiClient getDocuments Tests', () {
    test('returns DocumentsResponseModel when HTTP 200 with map payload',
        () async {
      when(() => mockDio.get(ApiConstants.documents)).thenAnswer(
        (_) async => Response(
          requestOptions: RequestOptions(path: ApiConstants.documents),
          statusCode: 200,
          data: {
            'documents': [
              {
                'document_id': 'doc_api_1',
                'filename': 'Q3_Financials.pdf',
                'size_bytes': 1024000,
                'status': 'completed',
                'created_at': '2026-11-28T10:00:00.000Z',
              },
            ],
          },
        ),
      );

      final result = await apiClient.getDocuments();

      expect(result.documents.length, 1);
      expect(result.documents.first.documentId, 'doc_api_1');
      expect(result.documents.first.filename, 'Q3_Financials.pdf');
      verify(() => mockDio.get(ApiConstants.documents)).called(1);
    });

    test('returns DocumentsResponseModel when HTTP 200 with list payload',
        () async {
      when(() => mockDio.get(ApiConstants.documents)).thenAnswer(
        (_) async => Response(
          requestOptions: RequestOptions(path: ApiConstants.documents),
          statusCode: 200,
          data: [
            {
              'document_id': 'doc_list_1',
              'filename': 'Direct_List.pdf',
              'size_bytes': 500,
            },
          ],
        ),
      );

      final result = await apiClient.getDocuments();

      expect(result.documents.length, 1);
      expect(result.documents.first.documentId, 'doc_list_1');
    });

    test('falls back to empty documents list on DioException without dummy data', () async {
      when(() => mockDio.get(ApiConstants.documents)).thenThrow(
        DioException(
          requestOptions: RequestOptions(path: ApiConstants.documents),
          type: DioExceptionType.connectionError,
        ),
      );

      final result = await apiClient.getDocuments();

      expect(result.documents, isEmpty);
    });
  });

  group('DocumentApiClient getDashboardMetrics Tests', () {
    test('returns DashboardMetricsModel with clean initial metrics', () async {
      final metrics = await apiClient.getDashboardMetrics();

      expect(metrics.synthesizedDocsCount, 0);
      expect(metrics.audioNotesHours, 0.0);
      expect(metrics.confidencePercentage, 0.0);
    });
  });

  group('DocumentApiClient deleteDocument Tests', () {
    test('returns true on HTTP 200 success', () async {
      when(() => mockDio.delete(ApiConstants.document('doc_123'))).thenAnswer(
        (_) async => Response(
          requestOptions: RequestOptions(path: ApiConstants.document('doc_123')),
          statusCode: 200,
          data: {'document_id': 'doc_123', 'status': 'deleted'},
        ),
      );

      final result = await apiClient.deleteDocument('doc_123');

      expect(result, isTrue);
      verify(() => mockDio.delete(ApiConstants.document('doc_123'))).called(1);
    });

    test('returns false on DioException when throwOnError is false', () async {
      when(() => mockDio.delete(ApiConstants.document('doc_123'))).thenThrow(
        DioException(
          requestOptions: RequestOptions(path: ApiConstants.document('doc_123')),
          type: DioExceptionType.badResponse,
          response: Response(
            requestOptions: RequestOptions(path: ApiConstants.document('doc_123')),
            statusCode: 404,
          ),
        ),
      );

      final result = await apiClient.deleteDocument('doc_123');

      expect(result, isFalse);
    });

    test('rethrows exception when throwOnError is true', () async {
      when(() => mockDio.delete(ApiConstants.document('doc_123'))).thenThrow(
        DioException(
          requestOptions: RequestOptions(path: ApiConstants.document('doc_123')),
          type: DioExceptionType.connectionError,
        ),
      );

      expect(
        () => apiClient.deleteDocument('doc_123', throwOnError: true),
        throwsA(isA<DioException>()),
      );
    });

    test('deleteDocuments deletes batch concurrently and returns succeeded ids',
        () async {
      when(() => mockDio.delete(ApiConstants.document('doc_1'))).thenAnswer(
        (_) async => Response(
          requestOptions: RequestOptions(path: ApiConstants.document('doc_1')),
          statusCode: 200,
        ),
      );
      when(() => mockDio.delete(ApiConstants.document('doc_2'))).thenAnswer(
        (_) async => Response(
          requestOptions: RequestOptions(path: ApiConstants.document('doc_2')),
          statusCode: 200,
        ),
      );

      final results = await apiClient.deleteDocuments(['doc_1', 'doc_2']);

      expect(results, containsAll(['doc_1', 'doc_2']));
      verify(() => mockDio.delete(ApiConstants.document('doc_1'))).called(1);
      verify(() => mockDio.delete(ApiConstants.document('doc_2'))).called(1);
    });
  });
}
