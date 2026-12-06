import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:mobile_app/features/chat/repository/models/chat_message.dart';
import 'package:mobile_app/features/chat/view/widgets/assistant_message_bubble.dart';
import 'package:mobile_app/features/chat/view/widgets/chat_header.dart';
import 'package:mobile_app/features/chat/view/widgets/chat_input_bar.dart';
import 'package:mobile_app/features/chat/view/widgets/grounding_citation_card.dart';
import 'package:mobile_app/features/chat/view/widgets/prompt_chips_row.dart';
import 'package:mobile_app/features/chat/view/widgets/rag_context_strip.dart';
import 'package:mobile_app/features/chat/view/widgets/user_message_bubble.dart';
import 'package:mobile_app/features/dashboard/repository/models/document_item.dart';
import 'package:share_plus/share_plus.dart';

class MockSharePlus extends Mock implements SharePlus {}

void main() {
  setUpAll(() {
    registerFallbackValue(ShareParams(text: 'fallback'));
  });

  group('Chat Component Widget Tests', () {
    testWidgets('ChatHeader renders back button and title and triggers callbacks',
        (tester) async {
      bool backTapped = false;
      bool manageTapped = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            appBar: ChatHeader(
              onBackTap: () => backTapped = true,
              onManageTap: () => manageTapped = true,
            ),
          ),
        ),
      );

      expect(find.text('OmniDoc'), findsOneWidget);
      expect(find.text('Manage'), findsOneWidget);
      expect(find.byIcon(Icons.arrow_back), findsOneWidget);

      await tester.tap(find.byIcon(Icons.arrow_back));
      expect(backTapped, isTrue);

      await tester.tap(find.text('Manage'));
      expect(manageTapped, isTrue);
    });

    testWidgets('RAGContextStrip renders active context count and manage action',
        (tester) async {
      const contexts = [
        ActiveRAGContext(id: '1', title: 'File1.pdf', type: DocumentType.pdf),
        ActiveRAGContext(id: '2', title: 'Audio.wav', type: DocumentType.audio),
      ];

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: RAGContextStrip(
              activeContexts: contexts,
              isGrounded: true,
            ),
          ),
        ),
      );

      expect(find.text('2 Active Contexts'), findsOneWidget);
      expect(find.text('Manage'), findsOneWidget);
      expect(find.byIcon(Icons.tune), findsOneWidget);
    });

    testWidgets('UserMessageBubble renders message content and timestamp',
        (tester) async {
      const msg = ChatMessage(
        id: '1',
        sender: MessageSender.user,
        content: 'What is the projected ROI?',
        timestamp: '11:05 AM',
      );

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: UserMessageBubble(message: msg),
          ),
        ),
      );

      expect(find.text('What is the projected ROI?'), findsOneWidget);
      expect(find.text('11:05 AM'), findsOneWidget);
    });

    testWidgets('AssistantMessageBubble renders points and action options',
        (tester) async {
      bool shareTapped = false;

      const assistantMsg = ChatMessage(
        id: 'a1',
        sender: MessageSender.assistant,
        content: 'Analysis output:',
        timestamp: '11:06 AM',
        synthesisPoints: [
          SynthesisPoint(
            number: 1,
            title: 'ROI Forecast',
            description: 'Expected 24% return over 12 months',
            highlight: '24% return',
          ),
        ],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AssistantMessageBubble(
              message: assistantMsg,
              onShareTap: () => shareTapped = true,
            ),
          ),
        ),
      );

      expect(find.text('OmniDoc AI'), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (w) => w is RichText && w.text.toPlainText().contains('Analysis output:'),
        ),
        findsOneWidget,
      );
      expect(find.text('Copy'), findsOneWidget);
      expect(find.text('Share'), findsOneWidget);

      await tester.tap(find.text('Share'));
      expect(shareTapped, isTrue);
    });

    testWidgets(
        'AssistantMessageBubble formats bullet lists and triggers onCitationTap for matched resource URLs',
        (tester) async {
      CitationItem? tappedCitation;

      const assistantMsg = ChatMessage(
        id: 'a2',
        sender: MessageSender.assistant,
        content:
            'Based on the provided context:\n* A tabby and white coat pattern [cat-image.jpg, p. 1].\n* Greenish-brown eyes.',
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
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: AssistantMessageBubble(
                message: assistantMsg,
                onCitationTap: (c) => tappedCitation = c,
              ),
            ),
          ),
        ),
      );

      expect(find.text('Sources'), findsOneWidget);
      final sourceTitleFinder = find.descendant(
        of: find.byType(GroundingCitationCard),
        matching: find.text('cat-image.jpg'),
      );
      expect(sourceTitleFinder, findsOneWidget);
      expect(find.text('Image'), findsOneWidget);
      expect(find.textContaining('p.1'), findsNothing);
      expect(find.textContaining('p. 1'), findsNothing);
      expect(find.textContaining('Page 1'), findsNothing);
      expect(find.textContaining('['), findsNothing);
      expect(find.byIcon(Icons.image_outlined), findsWidgets);
      expect(
        find.byWidgetPredicate(
          (w) =>
              w is RichText &&
              w.text.toPlainText().contains('A tabby and white coat pattern') &&
              !w.text.toPlainText().trimLeft().startsWith('* '),
        ),
        findsOneWidget,
      );

      await tester.tap(sourceTitleFinder);
      expect(tappedCitation?.url, 'https://cdn.example.com/cat-image.jpg');
    });

    testWidgets(
        'AssistantMessageBubble shares formatted response and sources via SharePlus',
        (tester) async {
      final mockSharePlus = MockSharePlus();
      ShareParams? capturedParams;
      when(() => mockSharePlus.share(any())).thenAnswer((invocation) async {
        capturedParams = invocation.positionalArguments.first as ShareParams;
        return const ShareResult('shared', ShareResultStatus.success);
      });

      const assistantMsg = ChatMessage(
        id: 'a3',
        sender: MessageSender.assistant,
        content: 'The kitten has a tabby coat.',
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
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AssistantMessageBubble(
              message: assistantMsg,
              sharePlus: mockSharePlus,
            ),
          ),
        ),
      );

      await tester.tap(find.text('Share'));
      await tester.pumpAndSettle();

      verify(() => mockSharePlus.share(any())).called(1);
      expect(capturedParams?.text, contains('The kitten has a tabby coat.'));
      expect(
        capturedParams?.text,
        contains(
          '• cat-image.jpg (p.1) — https://cdn.example.com/cat-image.jpg',
        ),
      );
      expect(capturedParams?.subject, 'OmniDoc AI Response');
      expect(capturedParams?.sharePositionOrigin, isNotNull);
    });

    testWidgets(
        'GroundingCitationCard renders redesigned citation card with clean page labels and hides image page:1',
        (tester) async {
      const citations = [
        CitationItem(
          title: 'Financial_Model.pdf',
          reference: 'p.8, 12',
          pages: [8, 12],
          type: DocumentType.pdf,
          url: 'https://cdn.example.com/Financial_Model.pdf',
        ),
        CitationItem(
          title: 'Single_Page.pdf',
          reference: 'p.3',
          type: DocumentType.pdf,
        ),
        CitationItem(
          title: 'diagram.png',
          reference: 'page:1',
          pages: [1],
          type: DocumentType.image,
        ),
      ];

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: GroundingCitationCard(citations: citations),
          ),
        ),
      );

      expect(find.text('Sources'), findsOneWidget);
      expect(find.text('3 files'), findsOneWidget);
      expect(find.text('Financial_Model.pdf'), findsOneWidget);
      expect(find.text('Pages 8, 12'), findsOneWidget);
      expect(find.text('Single_Page.pdf'), findsOneWidget);
      expect(find.text('Page 3'), findsOneWidget);
      expect(find.text('diagram.png'), findsOneWidget);
      expect(find.text('Image'), findsOneWidget);
      expect(find.textContaining('page:1'), findsNothing);
      expect(find.textContaining('Page 1'), findsNothing);
      expect(find.byIcon(Icons.open_in_new), findsNWidgets(3));
    });

    testWidgets(
        'AssistantMessageBubble inline PDF citation resolves explicit inline page override via clean pill',
        (tester) async {
      CitationItem? tappedCitation;

      const assistantMsg = ChatMessage(
        id: 'a4',
        sender: MessageSender.assistant,
        content: 'Risk section details [2025_Audit.pdf, p. 12].',
        timestamp: 'Just now',
        citations: [
          CitationItem(
            documentId: 'audit_1',
            title: '2025_Audit.pdf',
            reference: 'Pages 10, 12',
            pages: [10, 12],
            type: DocumentType.pdf,
            url: 'https://cdn.example.com/2025_Audit.pdf',
          ),
        ],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AssistantMessageBubble(
              message: assistantMsg,
              onCitationTap: (c) => tappedCitation = c,
            ),
          ),
        ),
      );

      final pillFinder = find.text('2025_Audit.pdf · p. 12');
      expect(pillFinder, findsOneWidget);
      expect(find.textContaining('[2025_Audit.pdf'), findsNothing);

      await tester.tap(pillFinder);
      await tester.pump();

      expect(tappedCitation?.title, '2025_Audit.pdf');
      expect(tappedCitation?.targetPage, 12);
    });

    testWidgets(
        'AssistantMessageBubble splits dense multi-sentence answer into clean paragraphs and renders clean inline citations',
        (tester) async {
      CitationItem? tappedCitation;

      const assistantMsg = ChatMessage(
        id: 'a5',
        sender: MessageSender.assistant,
        content:
            'Based on the provided documents, the Transformer architecture introduced self-attention mechanisms that enable models to efficiently process relationships between tokens [synopsis.pdf, p. 13]. Additionally, transformer-based architectures have significantly influenced natural language processing, and large language models built upon them have enabled increasingly sophisticated semantic understanding and text generation capabilities [synopsis.pdf, p. 13].',
        timestamp: 'Just now',
        citations: [
          CitationItem(
            documentId: 'syn_1',
            title: 'synopsis.pdf',
            reference: 'Page 13',
            pages: [13],
            type: DocumentType.pdf,
            url: 'https://cdn.example.com/synopsis.pdf',
          ),
        ],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: AssistantMessageBubble(
                message: assistantMsg,
                onCitationTap: (c) => tappedCitation = c,
              ),
            ),
          ),
        ),
      );

      // Dense prose was split into two separate paragraph blocks
      expect(
        find.byWidgetPredicate(
          (w) =>
              w is RichText &&
              w.text.toPlainText().contains('Transformer architecture'),
        ),
        findsOneWidget,
      );
      expect(
        find.byWidgetPredicate(
          (w) =>
              w is RichText &&
              w.text.toPlainText().contains('transformer-based architectures'),
        ),
        findsOneWidget,
      );

      // Inline citation pills replace raw brackets and jump to page 13
      final inlinePills = find.text('synopsis.pdf · p. 13');
      expect(inlinePills, findsNWidgets(2));
      expect(find.textContaining('[synopsis.pdf'), findsNothing);

      await tester.tap(inlinePills.first);
      await tester.pump();

      expect(tappedCitation?.title, 'synopsis.pdf');
      expect(tappedCitation?.targetPage, 13);
    });

    testWidgets('PromptChipsRow renders chips and triggers callback',
        (tester) async {
      String selectedPrompt = '';

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PromptChipsRow(
              prompts: const ['Summarize these docs', 'Key findings'],
              onPromptTap: (p) => selectedPrompt = p,
            ),
          ),
        ),
      );

      expect(find.text('Summarize these docs'), findsOneWidget);
      expect(find.text('Key findings'), findsOneWidget);

      await tester.tap(find.text('Summarize these docs'));
      expect(selectedPrompt, 'Summarize these docs');
    });

    testWidgets('ChatInputBar enters text and sends on arrow button tap',
        (tester) async {
      final controller = TextEditingController();
      String sentMessage = '';

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ChatInputBar(
              controller: controller,
              onSend: (val) => sentMessage = val,
            ),
          ),
        ),
      );

      expect(find.text('Ask a question...'), findsOneWidget);
      expect(find.byIcon(Icons.mic), findsNothing);

      await tester.enterText(
        find.byType(TextField),
        'Give a breakdown of the budget',
      );
      await tester.tap(find.byIcon(Icons.arrow_upward));

      expect(sentMessage, 'Give a breakdown of the budget');
      expect(controller.text, isEmpty);
    });

    testWidgets('ChatInputBar unfocuses TextField when tapped outside',
        (tester) async {
      final controller = TextEditingController();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                const SizedBox(height: 100, child: Text('Outside area')),
                ChatInputBar(
                  controller: controller,
                  onSend: (_) {},
                ),
              ],
            ),
          ),
        ),
      );

      await tester.tap(find.byType(TextField));
      await tester.pump();
      final editableText =
          tester.widget<EditableText>(find.byType(EditableText));
      expect(editableText.focusNode.hasFocus, isTrue);

      await tester.tap(find.text('Outside area'));
      await tester.pump();
      expect(editableText.focusNode.hasFocus, isFalse);
    });
  });
}
