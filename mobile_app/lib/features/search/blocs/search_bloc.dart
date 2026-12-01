import 'package:flutter_bloc/flutter_bloc.dart';
import '../repository/search_repository.dart';
import 'search_event.dart';
import 'search_state.dart';

class SearchBloc extends Bloc<SearchEvent, SearchState> {
  static const int minQueryLength = 3;

  final ISearchRepository _repository;

  SearchBloc({ISearchRepository? repository, SearchState? initialState})
      : _repository = repository ?? SearchRepository(),
        super(initialState ?? const SearchState()) {
    on<SearchQuerySubmitted>(_onSearchQuerySubmitted);
    on<SearchCategoryChanged>(_onSearchCategoryChanged);
    on<SearchClearQuery>(_onSearchClearQuery);
    on<SearchRetry>(_onSearchRetry);
    on<SearchToggleSelectionMode>(_onSearchToggleSelectionMode);
    on<SearchToggleDocumentSelection>(_onSearchToggleDocumentSelection);
    on<SearchDeleteSelectedDocuments>(_onSearchDeleteSelectedDocuments);
    on<SearchDeleteSingleDocument>(_onSearchDeleteSingleDocument);
  }

  Future<void> _onSearchQuerySubmitted(
    SearchQuerySubmitted event,
    Emitter<SearchState> emit,
  ) async {
    final query = event.query.trim();
    if (query.isEmpty || query.length < minQueryLength) {
      emit(state.copyWith(
        status: SearchStatus.initial,
        query: query,
        searchResults: const [],
        selectedIds: const {},
        isSelectionMode: false,
        clearError: true,
      ));
      return;
    }

    emit(state.copyWith(
      status: SearchStatus.loading,
      query: query,
      clearError: true,
    ));

    try {
      final results = await _repository.searchDocuments(
        query,
        libraryDocs: event.libraryDocs,
      );
      emit(state.copyWith(
        status: SearchStatus.success,
        searchResults: results,
        clearError: true,
      ));
    } catch (e) {
      emit(state.copyWith(
        status: SearchStatus.failure,
        errorMessage:
            'Unable to connect to semantic search service. Please check your network connection and retry.',
      ));
    }
  }

  void _onSearchCategoryChanged(
    SearchCategoryChanged event,
    Emitter<SearchState> emit,
  ) {
    emit(state.copyWith(selectedCategory: event.category));
  }

  void _onSearchClearQuery(
    SearchClearQuery event,
    Emitter<SearchState> emit,
  ) {
    emit(state.copyWith(
      status: SearchStatus.initial,
      query: '',
      searchResults: const [],
      selectedIds: const {},
      isSelectionMode: false,
      clearError: true,
    ));
  }

  Future<void> _onSearchRetry(
    SearchRetry event,
    Emitter<SearchState> emit,
  ) async {
    if (state.query.trim().length < minQueryLength) return;
    add(SearchQuerySubmitted(state.query, libraryDocs: event.libraryDocs));
  }

  void _onSearchToggleSelectionMode(
    SearchToggleSelectionMode event,
    Emitter<SearchState> emit,
  ) {
    emit(state.copyWith(
      isSelectionMode: event.enable,
      selectedIds: event.enable ? state.selectedIds : const {},
    ));
  }

  void _onSearchToggleDocumentSelection(
    SearchToggleDocumentSelection event,
    Emitter<SearchState> emit,
  ) {
    final current = Set<String>.from(state.selectedIds);
    if (current.contains(event.documentId)) {
      current.remove(event.documentId);
    } else {
      current.add(event.documentId);
    }
    emit(state.copyWith(selectedIds: current));
  }

  void _onSearchDeleteSelectedDocuments(
    SearchDeleteSelectedDocuments event,
    Emitter<SearchState> emit,
  ) {
    final updated = state.searchResults
        .where((item) => !state.selectedIds.contains(item.id))
        .toList();
    emit(state.copyWith(
      searchResults: updated,
      selectedIds: const {},
      isSelectionMode: false,
    ));
  }

  void _onSearchDeleteSingleDocument(
    SearchDeleteSingleDocument event,
    Emitter<SearchState> emit,
  ) {
    final updated = state.searchResults
        .where((item) => item.id != event.documentId)
        .toList();
    final updatedSelected = Set<String>.from(state.selectedIds)
      ..remove(event.documentId);
    emit(state.copyWith(
      searchResults: updated,
      selectedIds: updatedSelected,
    ));
  }
}
