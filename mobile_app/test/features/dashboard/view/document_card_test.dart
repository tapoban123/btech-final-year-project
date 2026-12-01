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
}
