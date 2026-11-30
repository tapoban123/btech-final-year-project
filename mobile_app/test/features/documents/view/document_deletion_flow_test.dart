import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:mobile_app/core/theme/app_theme.dart';
import 'package:mobile_app/features/dashboard/blocs/dashboard_bloc.dart';
import 'package:mobile_app/features/dashboard/blocs/dashboard_event.dart';
import 'package:mobile_app/features/dashboard/repository/document_repository.dart';
import 'package:mobile_app/features/dashboard/repository/models/document_item.dart';
import 'package:mobile_app/features/dashboard/view/screens/dashboard_library_view.dart';
import 'package:mobile_app/features/documents/cubits/document_deletion_cubit.dart';
import 'package:mobile_app/features/search/repository/search_repository.dart';
import 'package:mobile_app/features/search/view/screens/search_screen.dart';
import 'package:mobile_app/features/upload/blocs/upload_bloc.dart';

class MockDocumentRepository extends Mock implements IDocumentRepository {}
class MockSearchRepository extends Mock implements ISearchRepository {}

void main() {
  late MockDocumentRepository mockDocRepo;
  late MockSearchRepository mockSearchRepo;

  const testDoc = DocumentItem(
    id: 'doc_to_delete_1',
    title: 'Deletion_Target.pdf',
    type: DocumentType.pdf,
    fileSize: '1.2 MB',
    date: 'Oct 15, 2026',
    statusTag: 'Parsed',
  );

  setUp(() {
    mockDocRepo = MockDocumentRepository();
    mockSearchRepo = MockSearchRepository();

    when(() => mockDocRepo.getDocuments()).thenAnswer((_) async => [testDoc]);
    when(() => mockDocRepo.getMetrics()).thenAnswer(
      (_) async => const DashboardMetrics(
        synthesizedDocsCount: 1,
        audioNotesHours: 0,
        confidencePercentage: 100,
      ),
    );
  });

  group('DashboardLibraryView Deletion Flow', () {
    testWidgets(
        'tap delete invokes DocumentDeletionCubit and confirmation dialog',
        (tester) async {
      when(() => mockDocRepo.deleteDocuments(['doc_to_delete_1']))
          .thenAnswer((_) async => ['doc_to_delete_1']);

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<DocumentDeletionCubit>(
              create: (_) =>
                  DocumentDeletionCubit(documentRepository: mockDocRepo),
            ),
            BlocProvider<DashboardBloc>(
              create: (_) => DashboardBloc(repository: mockDocRepo)
                ..add(const LoadDashboardData()),
            ),
            BlocProvider<UploadBloc>(create: (_) => UploadBloc()),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const DashboardLibraryView(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Deletion_Target.pdf'), findsOneWidget);

      final moreBtn = find.byIcon(Icons.more_vert).first;
      await tester.tap(moreBtn);
      await tester.pumpAndSettle();

      expect(find.text('Delete Document'), findsOneWidget);

      await tester.tap(find.text('Delete Document'));
      await tester.pumpAndSettle();

      expect(find.text('Delete Selected Files'), findsNothing);
      expect(find.text('Delete Document'), findsOneWidget);

      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();

      verify(() => mockDocRepo.deleteDocuments(['doc_to_delete_1'])).called(1);
    });

    testWidgets(
        'single document deletion from SearchScreen shows confirmation, calls delete, and re-queries same query',
        (tester) async {
      when(() => mockDocRepo.deleteDocuments(['search_doc_1']))
          .thenAnswer((_) async => ['search_doc_1']);
      when(() => mockSearchRepo.searchDocuments('result',
              libraryDocs: any(named: 'libraryDocs')))
          .thenAnswer((_) async => []);

      const searchDoc = DocumentItem(
        id: 'search_doc_1',
        title: 'Search_Result_File.pdf',
        type: DocumentType.pdf,
        fileSize: '800 KB',
        date: 'Oct 16, 2026',
        statusTag: '95% match',
      );

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<DocumentDeletionCubit>(
              create: (_) =>
                  DocumentDeletionCubit(documentRepository: mockDocRepo),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: SearchScreen(
              initialQuery: 'result',
              initialResults: const [searchDoc],
              searchRepository: mockSearchRepo,
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Search_Result_File.pdf'), findsOneWidget);

      final moreBtn = find.byIcon(Icons.more_vert).first;
      await tester.tap(moreBtn);
      await tester.pumpAndSettle();

      expect(find.text('Delete Document'), findsOneWidget);

      await tester.tap(find.text('Delete Document'));
      await tester.pumpAndSettle();

      expect(find.text('Delete Document'), findsOneWidget);
      expect(
        find.text(
          'Are you sure you want to delete "Search_Result_File.pdf"? This action cannot be undone.',
        ),
        findsOneWidget,
      );

      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();

      verify(() => mockDocRepo.deleteDocuments(['search_doc_1'])).called(1);
      verify(() => mockSearchRepo.searchDocuments('result',
          libraryDocs: any(named: 'libraryDocs'))).called(1);
    });
  });
}
