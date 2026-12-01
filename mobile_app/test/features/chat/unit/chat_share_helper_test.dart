import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:mobile_app/features/chat/repository/models/chat_message.dart';
import 'package:mobile_app/features/chat/utils/chat_share_helper.dart';
import 'package:mobile_app/features/dashboard/repository/models/document_item.dart';
import 'package:share_plus/share_plus.dart';

class MockSharePlus extends Mock implements SharePlus {}

void main() {
  late MockSharePlus mockSharePlus;

  setUpAll(() {
    registerFallbackValue(ShareParams(text: 'fallback'));
  });

  setUp(() {
    mockSharePlus = MockSharePlus();
  });

  group('ChatShareHelper Unit Tests', () {
    test('formatMessageForShare formats plain content without extra sections',
        () {
      const msg = ChatMessage(
        id: 'm1',
        sender: MessageSender.assistant,
        content: 'The budget increased by 12%.',
        timestamp: 'Just now',
      );

      final formatted = ChatShareHelper.formatMessageForShare(msg);

      expect(formatted, 'The budget increased by 12%.');
    });

    test('formatMessageForShare appends synthesis points and citations with URLs',
        () {
      const msg = ChatMessage(
        id: 'm2',
        sender: MessageSender.assistant,
        content: 'Based on the provided context:',
        timestamp: 'Just now',
        synthesisPoints: [
          SynthesisPoint(
            number: 1,
            title: 'Coat Pattern',
            description: 'Tabby and white pattern',
          ),
        ],
        citations: [
          CitationItem(
            documentId: 'cat_1',
            title: 'cat-image.jpg',
            reference: 'p.1',
            type: DocumentType.image,
            url: 'https://cdn.example.com/cat-image.jpg',
          ),
          CitationItem(
            documentId: 'doc_2',
            title: 'notes.txt',
            reference: '',
            type: DocumentType.docx,
          ),
        ],
      );

      final formatted = ChatShareHelper.formatMessageForShare(msg);

      expect(formatted, contains('Based on the provided context:'));
      expect(formatted, contains('1. Coat Pattern: Tabby and white pattern'));
      expect(formatted, contains('Sources:'));
      expect(
        formatted,
        contains(
          '• cat-image.jpg (p.1) — https://cdn.example.com/cat-image.jpg',
        ),
      );
      expect(formatted, contains('• notes.txt'));
    });

    test('shareMessage passes ShareParams with origin rect to SharePlus',
        () async {
      ShareParams? capturedParams;
      when(() => mockSharePlus.share(any())).thenAnswer((invocation) async {
        capturedParams = invocation.positionalArguments.first as ShareParams;
        return const ShareResult('shared', ShareResultStatus.success);
      });

      const msg = ChatMessage(
        id: 'm3',
        sender: MessageSender.assistant,
        content: 'Summary answer',
        timestamp: 'Just now',
      );
      const origin = Rect.fromLTWH(10, 20, 80, 32);

      final result = await ChatShareHelper.shareMessage(
        msg,
        sharePositionOrigin: origin,
        sharePlus: mockSharePlus,
      );

      expect(result.status, ShareResultStatus.success);
      expect(capturedParams?.text, 'Summary answer');
      expect(capturedParams?.subject, 'OmniDoc AI Response');
      expect(capturedParams?.sharePositionOrigin, origin);
      verify(() => mockSharePlus.share(any())).called(1);
    });

    test('shareMessage returns unavailable and avoids calling SharePlus when message is blank',
        () async {
      const emptyMsg = ChatMessage(
        id: 'm4',
        sender: MessageSender.assistant,
        content: '   ',
        timestamp: 'Just now',
      );

      final result = await ChatShareHelper.shareMessage(
        emptyMsg,
        sharePlus: mockSharePlus,
      );

      expect(result.status, ShareResultStatus.unavailable);
      verifyNever(() => mockSharePlus.share(any()));
    });
  });
}
