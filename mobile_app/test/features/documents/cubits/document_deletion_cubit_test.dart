import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:mobile_app/features/dashboard/repository/document_repository.dart';
import 'package:mobile_app/features/documents/cubits/document_deletion_cubit.dart';
import 'package:mobile_app/features/documents/cubits/document_deletion_state.dart';

class MockDocumentRepository extends Mock implements IDocumentRepository {}

void main() {
  late MockDocumentRepository mockRepository;

  setUp(() {
    mockRepository = MockDocumentRepository();
  });

  group('DocumentDeletionCubit Tests', () {
    test('initial state has idle status and empty sets', () {
      final cubit = DocumentDeletionCubit(documentRepository: mockRepository);
      expect(cubit.state.status, DeletionStatus.idle);
      expect(cubit.state.deletingIds, isEmpty);
      expect(cubit.state.lastDeletedIds, isEmpty);
      expect(cubit.state.errorMessage, isNull);
      expect(cubit.state.isDeleting('doc_1'), isFalse);
      cubit.close();
    });

    test('deleteDocuments returns false on empty list without emitting',
        () async {
      final cubit = DocumentDeletionCubit(documentRepository: mockRepository);
      final success = await cubit.deleteDocuments([]);
      expect(success, isFalse);
      expect(cubit.state.status, DeletionStatus.idle);
      await cubit.close();
    });

    blocTest<DocumentDeletionCubit, DocumentDeletionState>(
      'emits [inProgress, success] when deleteDocuments succeeds',
      setUp: () {
        when(() => mockRepository.deleteDocuments(['doc_1', 'doc_2']))
            .thenAnswer((_) async => ['doc_1', 'doc_2']);
      },
      build: () => DocumentDeletionCubit(documentRepository: mockRepository),
      act: (cubit) => cubit.deleteDocuments(['doc_1', 'doc_2']),
      expect: () => [
        const DocumentDeletionState(
          status: DeletionStatus.inProgress,
          deletingIds: {'doc_1', 'doc_2'},
        ),
        const DocumentDeletionState(
          status: DeletionStatus.success,
          deletingIds: {},
          lastDeletedIds: {'doc_1', 'doc_2'},
        ),
      ],
      verify: (_) {
        verify(() => mockRepository.deleteDocuments(['doc_1', 'doc_2']))
            .called(1);
      },
    );

    blocTest<DocumentDeletionCubit, DocumentDeletionState>(
      'emits [inProgress, failure] when partial deletion occurs',
      setUp: () {
        when(() => mockRepository.deleteDocuments(['doc_1', 'doc_2']))
            .thenAnswer((_) async => ['doc_1']);
      },
      build: () => DocumentDeletionCubit(documentRepository: mockRepository),
      act: (cubit) => cubit.deleteDocuments(['doc_1', 'doc_2']),
      expect: () => [
        const DocumentDeletionState(
          status: DeletionStatus.inProgress,
          deletingIds: {'doc_1', 'doc_2'},
        ),
        const DocumentDeletionState(
          status: DeletionStatus.failure,
          deletingIds: {},
          lastDeletedIds: {'doc_1'},
          errorMessage: 'Some documents could not be deleted.',
        ),
      ],
    );

    blocTest<DocumentDeletionCubit, DocumentDeletionState>(
      'emits [inProgress, failure] when repository throws exception',
      setUp: () {
        when(() => mockRepository.deleteDocuments(['doc_1']))
            .thenThrow(Exception('Backend 500 Delete Failed'));
      },
      build: () => DocumentDeletionCubit(documentRepository: mockRepository),
      act: (cubit) => cubit.deleteDocuments(['doc_1']),
      expect: () => [
        const DocumentDeletionState(
          status: DeletionStatus.inProgress,
          deletingIds: {'doc_1'},
        ),
        const DocumentDeletionState(
          status: DeletionStatus.failure,
          deletingIds: {},
          errorMessage: 'Exception: Backend 500 Delete Failed',
        ),
      ],
    );

    blocTest<DocumentDeletionCubit, DocumentDeletionState>(
      'deleteSingleDocument delegates to deleteDocuments',
      setUp: () {
        when(() => mockRepository.deleteDocuments(['doc_single']))
            .thenAnswer((_) async => ['doc_single']);
      },
      build: () => DocumentDeletionCubit(documentRepository: mockRepository),
      act: (cubit) => cubit.deleteSingleDocument('doc_single'),
      expect: () => [
        const DocumentDeletionState(
          status: DeletionStatus.inProgress,
          deletingIds: {'doc_single'},
        ),
        const DocumentDeletionState(
          status: DeletionStatus.success,
          deletingIds: {},
          lastDeletedIds: {'doc_single'},
        ),
      ],
    );

    test('resetStatus returns status to idle and clears errorMessage', () {
      final cubit = DocumentDeletionCubit(documentRepository: mockRepository);
      cubit.emit(const DocumentDeletionState(
        status: DeletionStatus.failure,
        errorMessage: 'Some error',
      ));

      cubit.resetStatus();

      expect(cubit.state.status, DeletionStatus.idle);
      expect(cubit.state.errorMessage, isNull);
      cubit.close();
    });
  });
}
