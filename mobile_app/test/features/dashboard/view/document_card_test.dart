import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:mobile_app/features/dashboard/repository/document_repository.dart';
import 'package:mobile_app/features/dashboard/repository/models/document_item.dart';
import 'package:mobile_app/features/dashboard/view/widgets/document_card.dart';
import 'package:mobile_app/features/documents/cubits/document_deletion_cubit.dart';
import 'package:mobile_app/features/documents/cubits/document_deletion_state.dart';

class MockDocumentRepository extends Mock implements IDocumentRepository {}

void main() {
  const testDoc = DocumentItem(
    id: 'doc_card_1',
    title: 'Financial_Statement.pdf',
    type: DocumentType.pdf,
    fileSize: '3.4 MB',
    date: 'Oct 20, 2026',
    statusTag: 'Parsed',
  );

  group('DocumentCard Deletion Loader Tests', () {
    testWidgets('renders more_vert icon when not deleting', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DocumentCard(
              item: testDoc,
              onToggleSelect: () {},
            ),
          ),
        ),
      );

      expect(find.byIcon(Icons.more_vert), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    testWidgets('replaces more_vert icon with CircularProgressIndicator when isDeleting is true',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DocumentCard(
              item: testDoc,
              isDeleting: true,
              onToggleSelect: () {},
            ),
          ),
        ),
      );

      expect(find.byIcon(Icons.more_vert), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('reads isDeleting reactively from DocumentDeletionCubit in context',
        (tester) async {
      final mockRepo = MockDocumentRepository();
      final cubit = DocumentDeletionCubit(documentRepository: mockRepo);

      await tester.pumpWidget(
        BlocProvider<DocumentDeletionCubit>.value(
          value: cubit,
          child: MaterialApp(
            home: Scaffold(
              body: DocumentCard(
                item: testDoc,
                onToggleSelect: () {},
              ),
            ),
          ),
        ),
      );

      // Initially not deleting
      expect(find.byIcon(Icons.more_vert), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);

      // Now emit deleting state with doc_card_1
      cubit.emit(const DocumentDeletionState(
        status: DeletionStatus.inProgress,
        deletingIds: {'doc_card_1'},
      ));
      await tester.pump();

      // Should reactively swap to progress indicator
      expect(find.byIcon(Icons.more_vert), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      await cubit.close();
    });
  });

  group('DocumentCard Audio Transcription Button Tests', () {
    const audioDocWithTranscript = DocumentItem(
      id: 'audio_doc_1',
      title: 'Meeting_Notes.m4a',
      type: DocumentType.audio,
      fileSize: '1.2 MB',
      date: 'Dec 01, 2026',
      statusTag: 'Parsed',
      cloudinaryUrl: 'https://res.cloudinary.com/test/video/upload/Meeting_Notes.m4a',
      transcriptionUrl: 'https://res.cloudinary.com/test/raw/upload/Meeting_Notes_transcript.txt',
    );

    const audioDocWithoutTranscript = DocumentItem(
      id: 'audio_doc_2',
      title: 'Legacy_Audio.mp3',
      type: DocumentType.audio,
      fileSize: '800 KB',
      date: 'Dec 01, 2026',
      statusTag: 'Parsed',
      cloudinaryUrl: 'https://res.cloudinary.com/test/video/upload/Legacy_Audio.mp3',
    );

    testWidgets(
        'renders View Transcription button at bottom for audio document with transcriptionUrl and separates card vs button taps',
        (tester) async {
      var cardTapped = false;
      var transcriptTapped = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DocumentCard(
              item: audioDocWithTranscript,
              onToggleSelect: () {},
              onTap: () => cardTapped = true,
              onViewTranscriptionTap: () => transcriptTapped = true,
            ),
          ),
        ),
      );

      final transcriptBtn =
          find.byKey(const Key('view_transcription_button_audio_doc_1'));
      expect(transcriptBtn, findsOneWidget);
      expect(find.text('View Transcription'), findsOneWidget);

      // Tap transcription button
      await tester.tap(transcriptBtn);
      await tester.pump();
      expect(transcriptTapped, isTrue);
      expect(cardTapped, isFalse);

      // Tap card header/title to trigger audio preview
      transcriptTapped = false;
      await tester.tap(find.text('Meeting_Notes.m4a'));
      await tester.pump();
      expect(cardTapped, isTrue);
      expect(transcriptTapped, isFalse);
    });

    testWidgets(
        'does NOT render View Transcription button for PDF or audio without transcriptionUrl',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                DocumentCard(
                  item: testDoc,
                  onToggleSelect: () {},
                ),
                DocumentCard(
                  item: audioDocWithoutTranscript,
                  onToggleSelect: () {},
                ),
              ],
            ),
          ),
        ),
      );

      expect(find.text('View Transcription'), findsNothing);
    });

    testWidgets(
        'disables View Transcription button during selection mode and deletion',
        (tester) async {
      var transcriptTapped = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DocumentCard(
              item: audioDocWithTranscript,
              isSelectionMode: true,
              onToggleSelect: () {},
              onViewTranscriptionTap: () => transcriptTapped = true,
            ),
          ),
        ),
      );

      await tester.tap(find.byKey(const Key('view_transcription_button_audio_doc_1')));
      await tester.pump();
      expect(transcriptTapped, isFalse);
    });
  });
}
