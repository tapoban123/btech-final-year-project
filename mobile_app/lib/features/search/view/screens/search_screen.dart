import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/app_formatters.dart';
import '../../../../core/utils/app_snackbar.dart';
import '../../../../core/widgets/preview/file_preview_screen.dart';
import '../../../dashboard/blocs/dashboard_bloc.dart';
import '../../../dashboard/repository/models/document_item.dart';
import '../../../dashboard/view/widgets/batch_action_bar.dart';
import '../../../dashboard/view/widgets/document_card.dart';
import '../../../dashboard/view/widgets/filter_chips_row.dart';
import '../../../documents/cubits/document_deletion_cubit.dart';
import '../../../documents/cubits/document_deletion_state.dart';
import '../../../documents/view/document_deletion_dialog.dart';
import '../../api/search_api_client.dart';
import '../../blocs/search_bloc.dart';
import '../../blocs/search_event.dart';
import '../../blocs/search_state.dart';
import '../../repository/search_repository.dart';

typedef SearchSelectionModeCallback = void Function(
  bool isSelectionMode,
  int selectedCount, {
  VoidCallback? onChat,
  VoidCallback? onShare,
  VoidCallback? onDelete,
  VoidCallback? onClose,
});

class SearchScreen extends StatefulWidget {
  final ValueChanged<int>? onNavigateToTab;
  final ValueChanged<DocumentItem>? onOpenViewer;
  final String? initialErrorMessage;
  final SearchSelectionModeCallback? onSelectionModeChanged;
  final SearchBloc? searchBloc;
  final ISearchRepository? searchRepository;
  final SearchApiClient? apiClient;
  final List<DocumentItem>? initialResults;
  final String? initialQuery;

  const SearchScreen({
    super.key,
    this.onNavigateToTab,
    this.onOpenViewer,
    this.initialErrorMessage,
    this.onSelectionModeChanged,
    this.searchBloc,
    this.searchRepository,
    this.apiClient,
    this.initialResults,
    this.initialQuery,
  });

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  late final TextEditingController _queryController;
  late final SearchBloc _searchBloc;
  bool _createdLocalBloc = false;
  Timer? _debounceTimer;

  @override
  void initState() {
    super.initState();
    final defaultText = widget.initialQuery ?? '';
    _queryController = TextEditingController(text: defaultText);

    if (widget.searchBloc != null) {
      _searchBloc = widget.searchBloc!;
    } else {
      _createdLocalBloc = true;
      final repo = widget.searchRepository ??
          SearchRepository(apiClient: widget.apiClient);

      SearchStatus initialStatus = SearchStatus.initial;
      if (widget.initialErrorMessage != null) {
        initialStatus = SearchStatus.failure;
      } else if (widget.initialResults != null) {
        initialStatus = SearchStatus.success;
      }

      _searchBloc = SearchBloc(
        repository: repo,
        initialState: SearchState(
          status: initialStatus,
          query: defaultText,
          searchResults: widget.initialResults != null
              ? List.from(widget.initialResults!)
              : const [],
          errorMessage: widget.initialErrorMessage,
        ),
      );

      if (defaultText.trim().isNotEmpty && widget.initialResults == null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            _searchBloc.add(
              SearchQuerySubmitted(defaultText, libraryDocs: _getLibraryDocs()),
            );
          }
        });
      }
    }
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _queryController.dispose();
    if (_createdLocalBloc) {
      _searchBloc.close();
    }
    super.dispose();
  }

  List<DocumentItem> _getLibraryDocs() {
    try {
      return context.read<DashboardBloc>().state.documents;
    } catch (_) {
      return const [];
    }
  }

  void _onQueryChanged(String text) {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 350), () {
      _searchBloc.add(
        SearchQuerySubmitted(text, libraryDocs: _getLibraryDocs()),
      );
    });
  }

  void _handleCardTap(DocumentItem item, SearchState state) {
    if (state.isSelectionMode) {
      _searchBloc.add(SearchToggleDocumentSelection(item.id));
    } else {
      if (widget.onOpenViewer != null) {
        widget.onOpenViewer!(item);
      } else {
        FilePreviewScreen.push(
          context,
          title: item.title,
          type: item.type,
          url: item.cloudinaryUrl,
        );
      }
    }
  }

  void _handleCardLongPress(DocumentItem item, SearchState state) {
    if (!state.isSelectionMode) {
      _searchBloc.add(const SearchToggleSelectionMode(true));
      _searchBloc.add(SearchToggleDocumentSelection(item.id));
    }
  }

  void _handleBatchChat() {
    widget.onNavigateToTab?.call(2);
    _searchBloc.add(const SearchToggleSelectionMode(false));
  }

  void _handleBatchShare(int count) {
    AppSnackBar.showInfo(context, 'Sharing $count file(s)...');
  }

  Future<void> _confirmBatchDelete(int count) async {
    final selectedIds = _searchBloc.state.selectedIds.toList();
    final confirmed = await DocumentDeletionDialog.show(
      context,
      count: count,
    );
    if (confirmed && mounted) {
      _searchBloc.add(const SearchToggleSelectionMode(false));
      await context
          .read<DocumentDeletionCubit>()
          .deleteDocuments(selectedIds);
    }
  }

  void _showItemOptionsModal(BuildContext context, DocumentItem item) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Text(
                  item.title,
                  style: AppTypography.titleSm.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const Divider(),
              if (item.type == DocumentType.audio &&
                  ((item.transcriptionUrl?.isNotEmpty ?? false) ||
                      (item.transcriptionFilePath?.isNotEmpty ?? false)))
                ListTile(
                  leading: const Icon(Icons.description_outlined),
                  title: const Text('View Transcription'),
                  onTap: () {
                    Navigator.pop(ctx);
                    FilePreviewScreen.push(
                      context,
                      title: '${item.title} (Transcript)',
                      type: DocumentType.docx,
                      url: item.transcriptionUrl,
                      filePath: item.transcriptionFilePath,
                    );
                  },
                ),
              ListTile(
                leading: const Icon(Icons.chat_outlined),
                title: const Text('Chat with this Document'),
                onTap: () {
                  Navigator.pop(ctx);
                  widget.onNavigateToTab?.call(2);
                },
              ),
              ListTile(
                leading: const Icon(Icons.share_outlined),
                title: const Text('Share Document'),
                onTap: () {
                  Navigator.pop(ctx);
                  AppSnackBar.showInfo(context, 'Sharing ${item.title}...');
                },
              ),
              ListTile(
                leading: const Icon(Icons.delete_outline, color: AppColors.error),
                title: const Text('Delete Document',
                    style: TextStyle(color: AppColors.error)),
                onTap: () {
                  Navigator.pop(ctx);
                  _confirmDeleteItem(context, item);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _confirmDeleteItem(BuildContext context, DocumentItem item) async {
    final confirmed = await DocumentDeletionDialog.show(
      context,
      count: 1,
      filename: item.title,
    );
    if (confirmed && context.mounted) {
      await context
          .read<DocumentDeletionCubit>()
          .deleteSingleDocument(item.id);
    }
  }

  void _refreshActiveSearch() {
    final query = _queryController.text.trim().isNotEmpty
        ? _queryController.text.trim()
        : _searchBloc.state.query.trim();
    if (query.isNotEmpty) {
      _searchBloc.add(SearchQuerySubmitted(
        query,
        libraryDocs: _getLibraryDocs(),
      ));
    }
  }

  void _retrySearch() {
    _debounceTimer?.cancel();
    _searchBloc.add(SearchRetry(libraryDocs: _getLibraryDocs()));
  }

  @override
  Widget build(BuildContext context) {
    final hasDeletionCubit = (() {
      try {
        context.read<DocumentDeletionCubit>();
        return true;
      } catch (_) {
        return false;
      }
    })();

    Widget content = BlocProvider.value(
      value: _searchBloc,
      child: BlocConsumer<SearchBloc, SearchState>(
        listener: (context, state) {
          widget.onSelectionModeChanged?.call(
            state.isSelectionMode,
            state.selectedIds.length,
            onChat: _handleBatchChat,
            onShare: () => _handleBatchShare(state.selectedIds.length),
            onDelete: () => _confirmBatchDelete(state.selectedIds.length),
            onClose: () =>
                _searchBloc.add(const SearchToggleSelectionMode(false)),
          );
        },
        builder: (context, state) {
          final results = state.filteredResults;

          return Scaffold(
            backgroundColor: AppColors.surfaceContainerLowest,
            bottomNavigationBar:
                state.isSelectionMode && widget.onSelectionModeChanged == null
                    ? BatchActionBar(
                        selectedCount: state.selectedIds.length,
                        onChatTap: _handleBatchChat,
                        onShareTap: () =>
                            _handleBatchShare(state.selectedIds.length),
                        onDeleteTap: () =>
                            _confirmBatchDelete(state.selectedIds.length),
                        onCloseTap: () => _searchBloc
                            .add(const SearchToggleSelectionMode(false)),
                      )
                    : null,
            body: SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16.0, 16.0, 16.0, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // 1. In-page Header: Semantic Search title (never scrolls)
                        Row(
                          children: [
                            Container(
                              width: 28,
                              height: 28,
                              decoration: BoxDecoration(
                                color: AppColors.primaryContainer,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              alignment: Alignment.center,
                              child: const Icon(
                                Icons.saved_search,
                                size: 18,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Semantic Search',
                              style: AppTypography.titleMd.copyWith(
                                color: AppColors.primary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),

                        // 2. Search Query Input Field (never scrolls)
                        _buildSearchInputField(),
                        const SizedBox(height: 12),

                        // 3. Content Type Filter Bar (never scrolls)
                        FilterChipsRow(
                          selectedCategory: state.selectedCategory,
                          onSelected: (cat) {
                            _searchBloc.add(SearchCategoryChanged(cat));
                          },
                        ),
                        const SizedBox(height: 16),

                        // 4. Results Header with Select toggle button (never scrolls)
                        _buildResultsHeader(results.length, state),
                        const SizedBox(height: 12),

                        // 5. Semantic Results List: static if empty, scrollable DocumentCard list if populated
                        Expanded(
                          child: _buildResultCards(context, results, state),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );

    if (hasDeletionCubit) {
      content = BlocListener<DocumentDeletionCubit, DocumentDeletionState>(
        listenWhen: (prev, curr) => curr.status == DeletionStatus.success,
        listener: (context, state) {
          _refreshActiveSearch();
        },
        child: content,
      );
    }

    return content;
  }

  Widget _buildSearchInputField() {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: AppColors.outlineVariant.withValues(alpha: 0.8),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: TextField(
        controller: _queryController,
        onChanged: _onQueryChanged,
        onSubmitted: (val) {
          _debounceTimer?.cancel();
          _searchBloc.add(
            SearchQuerySubmitted(val, libraryDocs: _getLibraryDocs()),
          );
        },
        style: AppTypography.bodyMd,
        decoration: InputDecoration(
          hintText: 'Type query or use reference...',
          hintStyle: AppTypography.bodyMd.copyWith(color: AppColors.textMuted),
          prefixIcon: const Icon(
            Icons.search,
            color: AppColors.onSurfaceVariant,
            size: 20,
          ),
          suffixIcon: _queryController.text.isNotEmpty
              ? IconButton(
                  icon: const Icon(
                    Icons.cancel,
                    size: 18,
                    color: AppColors.outline,
                  ),
                  onPressed: () {
                    _debounceTimer?.cancel();
                    setState(() {
                      _queryController.clear();
                    });
                    _searchBloc.add(const SearchClearQuery());
                  },
                )
              : null,
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 12,
          ),
        ),
      ),
    );
  }

  Widget _buildResultsHeader(int matchCount, SearchState state) {
    if (state.status == SearchStatus.failure || state.errorMessage != null) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Results',
                style: AppTypography.titleSm.copyWith(
                  fontWeight: FontWeight.w600,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            decoration: BoxDecoration(
              color: AppColors.errorContainer.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: AppColors.error.withValues(alpha: 0.15),
              ),
            ),
            child: Text(
              'Search error',
              style: AppTypography.labelSm.copyWith(
                color: AppColors.error,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      );
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Results',
              style: AppTypography.titleSm.copyWith(
                fontWeight: FontWeight.w600,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: AppColors.surfaceContainerLow,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                AppFormatters.formatNumber(matchCount),
                style: AppTypography.labelSm.copyWith(
                  color: AppColors.primaryContainer,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        InkWell(
          onTap: () {
            _searchBloc.add(
              SearchToggleSelectionMode(!state.isSelectionMode),
            );
          },
          borderRadius: BorderRadius.circular(6),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Text(
              state.isSelectionMode ? 'Cancel' : 'Select',
              style: AppTypography.labelSm.copyWith(
                color: state.isSelectionMode
                    ? AppColors.error
                    : AppColors.primaryContainer,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildResultCards(
    BuildContext context,
    List<DocumentItem> results,
    SearchState state,
  ) {
    if (state.status == SearchStatus.loading) {
      return _buildLoadingDisplay();
    }

    if (state.status == SearchStatus.failure || state.errorMessage != null) {
      return _buildErrorDisplay(state.errorMessage);
    }

    if (_queryController.text.trim().isEmpty) {
      return _buildEmptyQueryDisplay();
    }

    if (results.isEmpty) {
      return _buildNoResultsDisplay(state.selectedCategory);
    }

    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(
        parent: BouncingScrollPhysics(),
      ),
      padding: const EdgeInsets.only(bottom: 24),
      itemCount: results.length,
      separatorBuilder: (context, index) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final doc = results[index];
        final isSelected = state.selectedIds.contains(doc.id);
        final itemWithSelection = doc.copyWith(isSelected: isSelected);

        return DocumentCard(
          item: itemWithSelection,
          isSelectionMode: state.isSelectionMode,
          badgeText: doc.statusTag,
          onTap: () => _handleCardTap(doc, state),
          onLongPress: () => _handleCardLongPress(doc, state),
          onToggleSelect: () =>
              _searchBloc.add(SearchToggleDocumentSelection(doc.id)),
          onMoreTap: () => _showItemOptionsModal(context, doc),
          onViewTranscriptionTap: () {
            FilePreviewScreen.push(
              context,
              title: '${doc.title} (Transcript)',
              type: DocumentType.docx,
              url: doc.transcriptionUrl,
              filePath: doc.transcriptionFilePath,
            );
          },
        );
      },
    );
  }

  Widget _buildLoadingDisplay() {
    return const Center(
      child: SizedBox(
        width: 32,
        height: 32,
        child: CircularProgressIndicator(
          strokeWidth: 2.5,
          color: AppColors.primary,
        ),
      ),
    );
  }

  Widget _buildErrorDisplay(String? errorMessage) {
    return Center(
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 400),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          decoration: BoxDecoration(
            color: AppColors.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: AppColors.outlineVariant.withValues(alpha: 0.7),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.03),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: AppColors.errorContainer.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: AppColors.error.withValues(alpha: 0.15),
                  ),
                ),
                alignment: Alignment.center,
                child: const Icon(
                  Icons.cloud_off_rounded,
                  color: AppColors.error,
                  size: 28,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Search Service Unavailable',
                style: AppTypography.titleSm.copyWith(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.2,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainerLow.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: AppColors.outlineVariant.withValues(alpha: 0.4),
                  ),
                ),
                child: Text(
                  errorMessage ??
                      'Unable to connect to semantic search service. Please check your network connection and retry.',
                  style: AppTypography.bodySm.copyWith(
                    color: AppColors.textMuted,
                    height: 1.4,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: _retrySearch,
                icon: const Icon(Icons.refresh_rounded, size: 16),
                label: const Text('Retry Search'),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primaryContainer,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 22,
                    vertical: 11,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyQueryDisplay() {
    return Center(
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: AppColors.outlineVariant.withValues(alpha: 0.6),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primaryContainer.withValues(alpha: 0.04),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                alignment: Alignment.center,
                child: const Icon(
                  Icons.search_off,
                  color: AppColors.primaryContainer,
                  size: 28,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'No search query entered',
                style: AppTypography.titleSm.copyWith(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.2,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6),
              Text(
                'Type a query above to search through documents',
                style: AppTypography.bodySm.copyWith(
                  color: AppColors.textMuted,
                  height: 1.4,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNoResultsDisplay(DocumentFilterCategory selectedCategory) {
    final hasCategoryFilter = selectedCategory != DocumentFilterCategory.all;
    final categoryName = selectedCategory.name.toLowerCase();

    return Center(
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 400),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          decoration: BoxDecoration(
            color: AppColors.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: AppColors.outlineVariant.withValues(alpha: 0.7),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.03),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: AppColors.outlineVariant.withValues(alpha: 0.5),
                  ),
                ),
                alignment: Alignment.center,
                child: const Icon(
                  Icons.find_in_page_outlined,
                  color: AppColors.primaryContainer,
                  size: 28,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'No results found',
                style: AppTypography.titleSm.copyWith(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.2,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6),
              Text(
                hasCategoryFilter
                    ? 'No $categoryName matched "${_queryController.text}". Try selecting a different filter category or query.'
                    : 'No documents matched "${_queryController.text}". Try selecting a different filter category or query.',
                style: AppTypography.bodySm.copyWith(
                  color: AppColors.textMuted,
                  height: 1.45,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 18),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  if (hasCategoryFilter)
                    OutlinedButton.icon(
                      onPressed: () {
                        _searchBloc.add(
                          const SearchCategoryChanged(
                              DocumentFilterCategory.all),
                        );
                      },
                      icon: const Icon(Icons.clear_all, size: 16),
                      label: const Text('All categories'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.primaryContainer,
                        side: BorderSide(
                          color: AppColors.outlineVariant.withValues(alpha: 0.8),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 9,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  TextButton.icon(
                    onPressed: () {
                      _debounceTimer?.cancel();
                      setState(() {
                        _queryController.clear();
                      });
                      _searchBloc.add(const SearchClearQuery());
                    },
                    icon: const Icon(Icons.clear, size: 16),
                    label: const Text('Clear query'),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.textMuted,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 9,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
