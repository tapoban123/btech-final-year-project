import 'package:flutter_bloc/flutter_bloc.dart';

import '../../dashboard/repository/document_repository.dart';
import 'document_deletion_state.dart';

/// Centralized Cubit for orchestrating document deletions across the application.
///
/// Tracks actively deleting document IDs so UI cards can display in-place
/// progress loaders, performs the asynchronous deletion on the backend,
/// and notifies listening screens to perform synchronized post-deletion fetches.
class DocumentDeletionCubit extends Cubit<DocumentDeletionState> {
  final IDocumentRepository _documentRepository;

  DocumentDeletionCubit({
    required IDocumentRepository documentRepository,
  })  : _documentRepository = documentRepository,
        super(const DocumentDeletionState());

  /// Deletes a single document by [documentId].
  Future<bool> deleteSingleDocument(String documentId) {
    return deleteDocuments([documentId]);
  }

  /// Deletes one or more documents by [documentIds] concurrently.
  Future<bool> deleteDocuments(List<String> documentIds) async {
    final validIds = documentIds.where((id) => id.trim().isNotEmpty).toList();
    if (validIds.isEmpty) return false;

    // 1. Mark target IDs as deleting
    final updatedDeleting = Set<String>.from(state.deletingIds)
      ..addAll(validIds);

    emit(state.copyWith(
      status: DeletionStatus.inProgress,
      deletingIds: updatedDeleting,
      errorMessage: null,
    ));

    try {
      // 2. Await backend deletion
      final deleted = await _documentRepository.deleteDocuments(validIds);

      // 3. Unmark deleting IDs
      final remainingDeleting = Set<String>.from(state.deletingIds)
        ..removeAll(validIds);

      if (deleted.length == validIds.length) {
        emit(state.copyWith(
          status: DeletionStatus.success,
          deletingIds: remainingDeleting,
          lastDeletedIds: Set<String>.from(deleted),
        ));
        return true;
      } else {
        emit(state.copyWith(
          status: DeletionStatus.failure,
          deletingIds: remainingDeleting,
          lastDeletedIds: Set<String>.from(deleted),
          errorMessage: 'Some documents could not be deleted.',
        ));
        return false;
      }
    } catch (e) {
      final remainingDeleting = Set<String>.from(state.deletingIds)
        ..removeAll(validIds);

      emit(state.copyWith(
        status: DeletionStatus.failure,
        deletingIds: remainingDeleting,
        errorMessage: e.toString(),
      ));
      return false;
    }
  }

  /// Resets the cubit status to [DeletionStatus.idle].
  void resetStatus() {
    emit(state.copyWith(
      status: DeletionStatus.idle,
      errorMessage: null,
    ));
  }
}
