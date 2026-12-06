import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:mobile_app/features/chat/api/chat_api_client.dart';
import 'package:mobile_app/features/chat/models/chat_history_model.dart';
import 'package:mobile_app/features/chat/models/chat_query_model.dart';
import 'package:mobile_app/features/chat/repository/chat_repository.dart';
import 'package:mobile_app/features/chat/repository/models/chat_message.dart';
import 'package:mobile_app/features/dashboard/models/document_response_model.dart';
import 'package:mobile_app/features/dashboard/repository/models/document_item.dart';

class MockChatApiClient extends Mock implements ChatApiClient {}

void main() {
  late MockChatApiClient mockApiClient;
  late ChatRepository repository;

  setUpAll(() {
    registerFallbackValue(const DocumentQueryRequestModel(query: ''));
  });

  setUp(() {
    mockApiClient = MockChatApiClient();
    repository = ChatRepository(apiClient: mockApiClient);
  });

  group('ChatRepository with Mock Responses', () {
    test('getChatHistory maps ChatHistoryItemModel list to List<ChatMessage>',
        () async {
      when(() => mockApiClient.getInitialChatHistory()).thenAnswer(
        (_) async => const [
          ChatHistoryItemModel(
            id: 'm1',
            sender: 'user',
            content: 'How is Q3?',
            timestamp: '10:00 AM',
            points: [],
            citations: [],
          ),
          ChatHistoryItemModel(
            id: 'm2',
            sender: 'assistant',
            content: 'Q3 went well.',
            timestamp: '10:01 AM',
            points: [
              SynthesisPointModel(
                number: 1,
                title: 'Growth',
                description: 'Revenue up 20%',
                highlight: '20%',
              ),
            ],
            citations: [
              ChatCitationModel(
                title: 'Report.pdf',
                reference: 'p.1',
                type: 'pdf',
              ),
            ],
          ),
        ],
      );

      final messages = await repository.getChatHistory();

      expect(messages.length, 2);
      expect(messages[0].sender, MessageSender.user);
      expect(messages[1].sender, MessageSender.assistant);
      expect(messages[1].synthesisPoints.first.title, 'Growth');
      expect(messages[1].citations.first.reference, 'p.1');
      expect(messages[1].citations.first.type, DocumentType.pdf);
    });

    test('getActiveContexts maps ActiveRAGContextModel list accurately',
        () async {
      when(() => mockApiClient.getActiveContexts()).thenAnswer(
        (_) async => const [
          ActiveRAGContextModel(
            id: 'c1',
            title: 'Voice.wav',
            type: 'audio',
          ),
        ],
      );

      final contexts = await repository.getActiveContexts();

      expect(contexts.length, 1);
      expect(contexts.first.id, 'c1');
      expect(contexts.first.type, DocumentType.audio);
    });

    test('sendQuery sends prompt and returns formatted message with matched document URLs',
        () async {
      when(() => mockApiClient.sendQuery(any())).thenAnswer(
        (_) async => const MultiDocumentQueryResponseModel(
          answer: 'Here is the risk breakdown',
          sources: [
            QueryCitationModel(
              documentId: 'doc_1',
              documentName: 'Audit.pdf',
              page: 10,
              snippet: 'Risk analysis summary',
            ),
            QueryCitationModel(
              documentId: 'doc_1',
              documentName: 'Audit.pdf',
              page: 12,
              snippet: 'Additional findings',
            ),
            QueryCitationModel(
              documentId: 'doc_2',
              documentName: 'cat-image.jpg',
              page: 1,
              snippet: 'Tabby coat pattern',
              mimeType: 'image/jpeg',
            ),
          ],
          documents: [
            DocumentMetadataModel(
              documentId: 'doc_1',
              filename: 'Audit.pdf',
              sizeBytes: 1024,
              status: 'completed',
              cloudinaryUrl: 'https://cdn.example.com/Audit.pdf',
              mimeType: 'application/pdf',
            ),
            DocumentMetadataModel(
              documentId: 'doc_2',
              filename: 'cat-image.jpg',
              sizeBytes: 512,
              status: 'completed',
              cloudinaryUrl: 'https://cdn.example.com/cat-image.jpg',
              mimeType: 'image/jpeg',
            ),
          ],
        ),
      );

      final response = await repository.sendQuery('Explain risk', ['ctx_1']);

      expect(response.sender, MessageSender.assistant);
      expect(response.content, 'Here is the risk breakdown');
      expect(response.synthesisPoints, isEmpty);
      expect(response.citations.length, 2);
      expect(response.citations.first.title, 'Audit.pdf');
      expect(response.citations.first.pages, [10, 12]);
      expect(response.citations.first.targetPage, 10);
      expect(response.citations.first.reference, 'Pages 10, 12');
      expect(response.citations.first.formattedReference, 'Pages 10, 12');
      expect(response.citations.first.url, 'https://cdn.example.com/Audit.pdf');
      expect(response.citations.first.type, DocumentType.pdf);
      expect(response.citations[1].title, 'cat-image.jpg');
      expect(response.citations[1].pages, isEmpty);
      expect(response.citations[1].reference, isEmpty);
      expect(response.citations[1].formattedReference, isEmpty);
      expect(response.citations[1].url, 'https://cdn.example.com/cat-image.jpg');
      expect(response.citations[1].type, DocumentType.image);
    });

    test('propagates exception when API client fails', () async {
      when(() => mockApiClient.getInitialChatHistory())
          .thenThrow(Exception('Backend service unavailable (503)'));

      expect(() => repository.getChatHistory(), throwsA(isA<Exception>()));
    });
  });
}
