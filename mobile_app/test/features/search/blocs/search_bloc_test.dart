import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:mobile_app/features/dashboard/repository/models/document_item.dart';
import 'package:mobile_app/features/search/blocs/search_bloc.dart';
import 'package:mobile_app/features/search/blocs/search_event.dart';
import 'package:mobile_app/features/search/blocs/search_state.dart';
import 'package:mobile_app/features/search/repository/search_repository.dart';

class MockSearchRepository extends Mock implements ISearchRepository {}

void main() {
  late MockSearchRepository mockRepository;

  const testDoc1 = DocumentItem(
    id: 'doc_1',
    title: 'Financial_Report.pdf',
    type: DocumentType.pdf,
    fileSize: '2.5 MB',
    date: 'Oct 12, 2026',
    statusTag: '100% match',
  );

  const testDoc2 = DocumentItem(
    id: 'doc_2',
    title: 'Meeting_Audio.wav',
    type: DocumentType.audio,
    fileSize: '5.0 MB',
    date: 'Oct 11, 2026',
    statusTag: '90% match',
  );

  setUp(() {
    mockRepository = MockSearchRepository();
  });

  group('SearchBloc Tests', () {
    test('initial state has correct default values', () {
      final bloc = SearchBloc(repository: mockRepository);
      expect(bloc.state.status, equals(SearchStatus.initial));
      expect(bloc.state.query, isEmpty);
      expect(bloc.state.searchResults, isEmpty);
      expect(bloc.state.selectedCategory, equals(DocumentFilterCategory.all));
      expect(bloc.state.isSelectionMode, isFalse);
      expect(bloc.state.selectedIds, isEmpty);
      expect(bloc.state.errorMessage, isNull);
    });

    blocTest<SearchBloc, SearchState>(
      'emits [loading, success] when SearchQuerySubmitted succeeds',
      build: () {
        when(() => mockRepository.searchDocuments(
              'finance',
              libraryDocs: any(named: 'libraryDocs'),
            )).thenAnswer((_) async => [testDoc1, testDoc2]);
        return SearchBloc(repository: mockRepository);
      },
      act: (bloc) => bloc.add(const SearchQuerySubmitted('finance')),
      expect: () => [
        const SearchState(
          status: SearchStatus.loading,
          query: 'finance',
        ),
        const SearchState(
          status: SearchStatus.success,
          query: 'finance',
          searchResults: [testDoc1, testDoc2],
        ),
      ],
    );

    blocTest<SearchBloc, SearchState>(
      'emits [initial] with empty results when SearchQuerySubmitted has empty text',
      build: () => SearchBloc(repository: mockRepository),
      act: (bloc) => bloc.add(const SearchQuerySubmitted('   ')),
      expect: () => [
        const SearchState(
          status: SearchStatus.initial,
          query: '',
          searchResults: [],
        ),
      ],
    );

    blocTest<SearchBloc, SearchState>(
      'does not call repository and resets to initial when query is shorter than 3 characters',
      build: () => SearchBloc(repository: mockRepository),
      act: (bloc) {
        bloc.add(const SearchQuerySubmitted('a'));
        bloc.add(const SearchQuerySubmitted('ab'));
      },
      expect: () => [
        const SearchState(
          status: SearchStatus.initial,
          query: 'a',
          searchResults: [],
        ),
        const SearchState(
          status: SearchStatus.initial,
          query: 'ab',
          searchResults: [],
        ),
      ],
      verify: (_) {
        verifyNever(() => mockRepository.searchDocuments(
              any(),
              libraryDocs: any(named: 'libraryDocs'),
            ));
      },
    );

    blocTest<SearchBloc, SearchState>(
      'emits [loading, failure] when SearchQuerySubmitted fails',
      build: () {
        when(() => mockRepository.searchDocuments(
              'error query',
              libraryDocs: any(named: 'libraryDocs'),
            )).thenThrow(Exception('Network error'));
        return SearchBloc(repository: mockRepository);
      },
      act: (bloc) => bloc.add(const SearchQuerySubmitted('error query')),
      expect: () => [
        const SearchState(
          status: SearchStatus.loading,
          query: 'error query',
        ),
        const SearchState(
          status: SearchStatus.failure,
          query: 'error query',
          errorMessage:
              'Unable to connect to semantic search service. Please check your network connection and retry.',
        ),
      ],
    );

    blocTest<SearchBloc, SearchState>(
      'updates selectedCategory on SearchCategoryChanged',
      build: () => SearchBloc(repository: mockRepository),
      act: (bloc) =>
          bloc.add(const SearchCategoryChanged(DocumentFilterCategory.recordings)),
      expect: () => [
        const SearchState(
          selectedCategory: DocumentFilterCategory.recordings,
        ),
      ],
    );

    blocTest<SearchBloc, SearchState>(
      'resets search state on SearchClearQuery',
      build: () => SearchBloc(
        repository: mockRepository,
        initialState: const SearchState(
          status: SearchStatus.success,
          query: 'test',
          searchResults: [testDoc1],
          isSelectionMode: true,
          selectedIds: {'doc_1'},
        ),
      ),
      act: (bloc) => bloc.add(const SearchClearQuery()),
      expect: () => [
        const SearchState(
          status: SearchStatus.initial,
          query: '',
          searchResults: [],
          selectedIds: {},
          isSelectionMode: false,
        ),
      ],
    );

    blocTest<SearchBloc, SearchState>(
      'handles selection toggling and batch deletion',
      build: () => SearchBloc(
        repository: mockRepository,
        initialState: const SearchState(
          status: SearchStatus.success,
          query: 'test',
          searchResults: [testDoc1, testDoc2],
        ),
      ),
      act: (bloc) {
        bloc.add(const SearchToggleSelectionMode(true));
        bloc.add(const SearchToggleDocumentSelection('doc_1'));
        bloc.add(const SearchDeleteSelectedDocuments());
      },
      expect: () => [
        const SearchState(
          status: SearchStatus.success,
          query: 'test',
          searchResults: [testDoc1, testDoc2],
          isSelectionMode: true,
        ),
        const SearchState(
          status: SearchStatus.success,
          query: 'test',
          searchResults: [testDoc1, testDoc2],
          isSelectionMode: true,
          selectedIds: {'doc_1'},
        ),
        const SearchState(
          status: SearchStatus.success,
          query: 'test',
          searchResults: [testDoc2],
          isSelectionMode: false,
          selectedIds: {},
        ),
      ],
    );
  });
}
