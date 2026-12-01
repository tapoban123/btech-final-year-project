import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:mobile_app/core/theme/app_theme.dart';
import 'package:mobile_app/core/widgets/preview/file_preview_screen.dart';
import 'package:mobile_app/features/chat/blocs/chat_bloc.dart';
import 'package:mobile_app/features/chat/repository/chat_repository.dart';
import 'package:mobile_app/features/chat/repository/models/chat_message.dart';
import 'package:mobile_app/features/chat/view/screens/chat_screen.dart';
import 'package:mobile_app/features/chat/view/widgets/prompt_chips_row.dart';
import 'package:mobile_app/features/chat/view/widgets/rag_context_strip.dart';
import 'package:mobile_app/features/dashboard/repository/models/document_item.dart';

class MockChatRepository extends Mock implements IChatRepository {}

void main() {
  late MockChatRepository mockRepository;

  setUp(() {
    mockRepository = MockChatRepository();
  });

  Widget createWidgetUnderTest() {
    return RepositoryProvider<IChatRepository>.value(
      value: mockRepository,
      child: BlocProvider<ChatBloc>(
        create: (_) => ChatBloc(repository: mockRepository),
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const ChatScreen(),
        ),
      ),
    );
  }

  group('Chat Edge Cases Tests', () {
    testWidgets(
        'renders minimalist AppBar, empty conversation state, and hides contexts and suggestions',
        (tester) async {
      when(() => mockRepository.getChatHistory()).thenAnswer((_) async => []);
      when(() => mockRepository.getActiveContexts()).thenAnswer((_) async => []);

      await tester.pumpWidget(createWidgetUnderTest());
      await tester.pumpAndSettle();

      expect(find.text('AI Chat'), findsOneWidget);
      expect(find.byType(RAGContextStrip), findsNothing);
      expect(find.byType(PromptChipsRow), findsNothing);
      expect(find.text('Manage'), findsNothing);
      expect(find.text('Summarize these docs'), findsNothing);
      expect(find.text('Start a conversation'), findsOneWidget);
      expect(find.text('Ask a question...'), findsOneWidget);
    });

    testWidgets(
        'sending text query displays formatted assistant response and opens matched URL in FilePreviewScreen',
        (tester) async {
      when(() => mockRepository.getChatHistory()).thenAnswer((_) async => []);
      when(() => mockRepository.getActiveContexts()).thenAnswer((_) async => []);
      when(() => mockRepository.sendQuery(any(), any())).thenAnswer(
        (_) async => const ChatMessage(
          id: 'ai_resp',
          sender: MessageSender.assistant,
          content: 'Summary:\n* Kitten coat description [cat-image.jpg, p. 1].',
          timestamp: 'Just now',
          citations: [
            CitationItem(
              documentId: 'cat_1',
              title: 'cat-image.jpg',
              reference: 'p.1',
              type: DocumentType.image,
              url: 'https://cdn.example.com/cat-image.jpg',
            ),
          ],
        ),
      );

      await tester.pumpWidget(createWidgetUnderTest());
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byType(TextField),
        'Describe the cat',
      );
      await tester.tap(find.byIcon(Icons.arrow_upward));
      await tester.pumpAndSettle();

      expect(
        find.byWidgetPredicate(
          (w) =>
              w is RichText &&
              w.text.toPlainText().contains('Kitten coat description'),
        ),
        findsOneWidget,
      );
      expect(find.text('cat-image.jpg'), findsOneWidget);

      await tester.tap(find.text('cat-image.jpg'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(FilePreviewScreen), findsOneWidget);
    });

    testWidgets('empty input submission is ignored', (tester) async {
      when(() => mockRepository.getChatHistory()).thenAnswer((_) async => []);
      when(() => mockRepository.getActiveContexts()).thenAnswer((_) async => []);

      await tester.pumpWidget(createWidgetUnderTest());
      await tester.pumpAndSettle();

      // Tap send with empty input
      await tester.tap(find.byIcon(Icons.arrow_upward));
      await tester.pumpAndSettle();

      verifyNever(() => mockRepository.sendQuery(any(), any()));
    });
  });
}
