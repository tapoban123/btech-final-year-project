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
import 'package:mobile_app/features/chat/view/widgets/chat_input_bar.dart';
import 'package:mobile_app/features/chat/view/widgets/grounding_citation_card.dart';
import 'package:mobile_app/features/chat/view/widgets/prompt_chips_row.dart';
import 'package:mobile_app/features/chat/view/widgets/rag_context_strip.dart';
import 'package:mobile_app/features/dashboard/blocs/dashboard_bloc.dart';
import 'package:mobile_app/features/dashboard/blocs/dashboard_event.dart';
import 'package:mobile_app/features/dashboard/repository/document_repository.dart';
import 'package:mobile_app/features/dashboard/repository/models/document_item.dart';
import 'package:mobile_app/features/dashboard/view/screens/dashboard_screen.dart';

class MockChatRepository extends Mock implements IChatRepository {}

class MockDocumentRepository extends Mock implements IDocumentRepository {}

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
      final sourceCardTitle = find.descendant(
        of: find.byType(GroundingCitationCard),
        matching: find.text('cat-image.jpg'),
      );
      expect(sourceCardTitle, findsOneWidget);

      await tester.tap(sourceCardTitle);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(FilePreviewScreen), findsOneWidget);
    });

    testWidgets(
        'tapping multi-page PDF source opens FilePreviewScreen scrolled to the first matched page',
        (tester) async {
      when(() => mockRepository.getChatHistory()).thenAnswer((_) async => []);
      when(() => mockRepository.getActiveContexts()).thenAnswer((_) async => []);
      when(() => mockRepository.sendQuery(any(), any())).thenAnswer(
        (_) async => const ChatMessage(
          id: 'ai_pdf_resp',
          sender: MessageSender.assistant,
          content: 'Audit revenue summary [Audit_2025.pdf, p. 10].',
          timestamp: 'Just now',
          citations: [
            CitationItem(
              documentId: 'audit_1',
              title: 'Audit_2025.pdf',
              reference: 'Pages 10, 12',
              pages: [10, 12],
              type: DocumentType.pdf,
              url: 'https://cdn.example.com/Audit_2025.pdf',
            ),
          ],
        ),
      );

      await tester.pumpWidget(createWidgetUnderTest());
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byType(TextField),
        'Summarize revenue',
      );
      await tester.tap(find.byIcon(Icons.arrow_upward));
      await tester.pumpAndSettle();

      expect(find.text('Audit_2025.pdf'), findsOneWidget);
      expect(find.text('Pages 10, 12'), findsOneWidget);

      await tester.tap(find.text('Audit_2025.pdf'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      final previewFinder = find.byType(FilePreviewScreen);
      expect(previewFinder, findsOneWidget);
      final previewScreen = tester.widget<FilePreviewScreen>(previewFinder);
      expect(previewScreen.initialPage, 10);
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

    testWidgets(
        'ChatInputBar aligns flush above bottom nav when closed and flush above keyboard when open inside DashboardScreen',
        (tester) async {
      tester.view.physicalSize = const Size(800, 800);
      tester.view.devicePixelRatio = 1.0;
      tester.view.viewPadding = const FakeViewPadding(top: 44, bottom: 34);
      tester.view.padding = const FakeViewPadding(top: 44, bottom: 34);
      tester.view.viewInsets = FakeViewPadding.zero;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        tester.view.resetViewPadding();
        tester.view.resetPadding();
        tester.view.resetViewInsets();
      });

      final mockDocRepo = MockDocumentRepository();
      when(() => mockDocRepo.getDocuments()).thenAnswer((_) async => []);
      when(() => mockDocRepo.getMetrics()).thenAnswer(
        (_) async => const DashboardMetrics(
          synthesizedDocsCount: 0,
          audioNotesHours: 0,
          confidencePercentage: 0,
        ),
      );
      when(() => mockRepository.getChatHistory()).thenAnswer((_) async => []);
      when(() => mockRepository.getActiveContexts()).thenAnswer((_) async => []);

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<DashboardBloc>(
              create: (_) => DashboardBloc(repository: mockDocRepo)
                ..add(const ChangeNavigationTab(2)),
            ),
            BlocProvider<ChatBloc>(
              create: (_) => ChatBloc(repository: mockRepository),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const DashboardScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Closed keyboard: sits cleanly above 95px DashboardBottomNav (61 + 34) with 10px container padding.
      final closedInputBottom =
          tester.getBottomRight(find.byType(ChatInputBar)).dy;
      expect(closedInputBottom, closeTo(695.0, 1.0));

      // Open keyboard (300px): padding.bottom collapses to 0 while viewPadding.bottom remains 34.
      tester.view.padding = const FakeViewPadding(top: 44, bottom: 0);
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pumpAndSettle();

      final openInputBottom =
          tester.getBottomRight(find.byType(ChatInputBar)).dy;
      // Screen height (800) - keyboard (300) - input container bottom padding (10) = 490.
      expect(openInputBottom, closeTo(490.0, 1.0));
    });

    testWidgets('tapping outside chat input unfocuses the text field',
        (tester) async {
      when(() => mockRepository.getChatHistory()).thenAnswer((_) async => []);
      when(() => mockRepository.getActiveContexts()).thenAnswer((_) async => []);

      await tester.pumpWidget(createWidgetUnderTest());
      await tester.pumpAndSettle();

      await tester.tap(find.byType(TextField));
      await tester.pump();
      final editableText =
          tester.widget<EditableText>(find.byType(EditableText));
      expect(editableText.focusNode.hasFocus, isTrue);

      await tester.tap(find.text('Start a conversation'));
      await tester.pump();
      expect(editableText.focusNode.hasFocus, isFalse);
    });
  });
}
