import 'package:equatable/equatable.dart';
import '../../dashboard/repository/models/document_item.dart';

enum SearchStatus {
  initial,
  loading,
  success,
  failure,
}

class SearchState extends Equatable {
  final SearchStatus status;
  final String query;
  final List<DocumentItem> searchResults;
  final DocumentFilterCategory selectedCategory;
  final Set<String> selectedIds;
  final bool isSelectionMode;
  final String? errorMessage;

  const SearchState({
    this.status = SearchStatus.initial,
    this.query = '',
    this.searchResults = const [],
    this.selectedCategory = DocumentFilterCategory.all,
    this.selectedIds = const {},
    this.isSelectionMode = false,
    this.errorMessage,
  });

  List<DocumentItem> get filteredResults {
    if (query.trim().isEmpty) return const [];
    if (selectedCategory == DocumentFilterCategory.all) return searchResults;
    return searchResults.where((item) {
      switch (selectedCategory) {
        case DocumentFilterCategory.reports:
          return item.type == DocumentType.pdf ||
              item.type == DocumentType.docx;
        case DocumentFilterCategory.recordings:
          return item.type == DocumentType.audio;
        case DocumentFilterCategory.diagrams:
          return item.type == DocumentType.image;
        case DocumentFilterCategory.all:
          return true;
      }
    }).toList();
  }

  SearchState copyWith({
    SearchStatus? status,
    String? query,
    List<DocumentItem>? searchResults,
    DocumentFilterCategory? selectedCategory,
    Set<String>? selectedIds,
    bool? isSelectionMode,
    String? errorMessage,
    bool clearError = false,
  }) {
    return SearchState(
      status: status ?? this.status,
      query: query ?? this.query,
      searchResults: searchResults ?? this.searchResults,
      selectedCategory: selectedCategory ?? this.selectedCategory,
      selectedIds: selectedIds ?? this.selectedIds,
      isSelectionMode: isSelectionMode ?? this.isSelectionMode,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  List<Object?> get props => [
        status,
        query,
        searchResults,
        selectedCategory,
        selectedIds,
        isSelectionMode,
        errorMessage,
      ];
}
