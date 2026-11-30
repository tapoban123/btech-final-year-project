import 'package:equatable/equatable.dart';

enum DeletionStatus {
  idle,
  inProgress,
  success,
  failure,
}

class DocumentDeletionState extends Equatable {
  final DeletionStatus status;
  final Set<String> deletingIds;
  final Set<String> lastDeletedIds;
  final String? errorMessage;

  const DocumentDeletionState({
    this.status = DeletionStatus.idle,
    this.deletingIds = const {},
    this.lastDeletedIds = const {},
    this.errorMessage,
  });

  bool isDeleting(String id) => deletingIds.contains(id);

  DocumentDeletionState copyWith({
    DeletionStatus? status,
    Set<String>? deletingIds,
    Set<String>? lastDeletedIds,
    String? errorMessage,
  }) {
    return DocumentDeletionState(
      status: status ?? this.status,
      deletingIds: deletingIds ?? this.deletingIds,
      lastDeletedIds: lastDeletedIds ?? this.lastDeletedIds,
      errorMessage: errorMessage,
    );
  }

  @override
  List<Object?> get props => [
        status,
        deletingIds,
        lastDeletedIds,
        errorMessage,
      ];
}
