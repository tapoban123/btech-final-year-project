import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:mobile_app/core/constants/api_constants.dart';
import 'package:mobile_app/features/chat/api/chat_api_client.dart';
import 'package:mobile_app/features/chat/models/chat_query_model.dart';

class MockDio extends Mock implements Dio {}

void main() {
  late MockDio mockDio;
  late ChatApiClient apiClient;

  setUp(() {
    mockDio = MockDio();
    apiClient = ChatApiClient(dio: mockDio);
  });

  group('ChatApiClient sendQuery Tests', () {
    test('returns MultiDocumentQueryResponseModel on HTTP 200', () async {
      when(() => mockDio.post(
            ApiConstants.queryDocuments,
            data: any(named: 'data'),
          )).thenAnswer(
        (_) async => Response(
          requestOptions: RequestOptions(path: ApiConstants.queryDocuments),
          statusCode: 200,
          data: {
            'answer': 'Q3 marketing spent \$420k.',
            'sources': [
              {
                'document_id': 'doc_q3',
                'document_name': 'Report.pdf',
                'page': 14,
                'snippet': 'Total \$420k spent',
              },
            ],
            'documents': [],
          },
        ),
      );

      final result = await apiClient.sendQuery(
        const DocumentQueryRequestModel(query: 'What was marketing expense?'),
      );

      expect(result.answer, 'Q3 marketing spent \$420k.');
      expect(result.sources.length, 1);
      expect(result.sources.first.documentName, 'Report.pdf');
      expect(result.sources.first.page, 14);
      verify(() => mockDio.post(
            ApiConstants.queryDocuments,
            data: any(named: 'data'),
          )).called(1);
    });

    test('rethrows DioException instead of returning demo data on failure',
        () async {
      when(() => mockDio.post(
            ApiConstants.queryDocuments,
            data: any(named: 'data'),
          )).thenThrow(
        DioException(
          requestOptions: RequestOptions(path: ApiConstants.queryDocuments),
          type: DioExceptionType.receiveTimeout,
        ),
      );

      expect(
        () => apiClient.sendQuery(
          const DocumentQueryRequestModel(query: 'Failing prompt'),
        ),
        throwsA(isA<DioException>()),
      );
    });
  });

  group('ChatApiClient Chat History & Context Tests', () {
    test('getInitialChatHistory returns empty list without demo data',
        () async {
      final history = await apiClient.getInitialChatHistory();

      expect(history, isEmpty);
    });

    test('getActiveContexts returns empty list without demo data', () async {
      final contexts = await apiClient.getActiveContexts();

      expect(contexts, isEmpty);
    });
  });
}
