import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../chat/blocs/chat_bloc.dart';
import '../../../chat/view/screens/chat_screen.dart';
import '../../../documents/cubits/document_deletion_cubit.dart';
import '../../../documents/cubits/document_deletion_state.dart';
import '../../../documents/view/document_deletion_dialog.dart';
import '../../../search/blocs/search_bloc.dart';
import '../../../search/blocs/search_event.dart';
import '../../../search/view/screens/search_screen.dart';
import '../../blocs/dashboard_bloc.dart';
import '../../blocs/dashboard_event.dart';
import '../../blocs/dashboard_state.dart';
import '../widgets/batch_action_bar.dart';
import '../widgets/dashboard_bottom_nav.dart';
import 'dashboard_library_view.dart';

/// Main navigation shell Scaffold.
/// Manages tab switching via IndexedStack and hosts the bottom navigation bar
/// (and BatchActionBar when selection mode is enabled).
/// Each nested tab screen manages its own Scaffold, AppBar, and local actions.
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  bool _isSearchSelectionMode = false;
  int _searchSelectedCount = 0;
  VoidCallback? _onSearchChat;
  VoidCallback? _onSearchShare;
  VoidCallback? _onSearchDelete;
  VoidCallback? _onSearchClose;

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

    final searchBloc = (() {
      try {
        return context.read<SearchBloc>();
      } catch (_) {
        return null;
      }
    })();

    final scaffold = BlocBuilder<DashboardBloc, DashboardState>(
      builder: (context, state) {
        return Scaffold(
          backgroundColor: AppColors.surfaceContainerLowest,
          resizeToAvoidBottomInset: false,
          body: IndexedStack(
            index: state.currentNavIndex,
            children: [
              // Tab 0: Document Library / Dashboard screen (with its own Scaffold, TopBar, and FAB)
              const DashboardLibraryView(),

              // Tab 1: Semantic Search & Similarity View (with its own Scaffold)
              SearchScreen(
                searchBloc: searchBloc,
                onNavigateToTab: (idx) {
                  context.read<DashboardBloc>().add(ChangeNavigationTab(idx));
                },
                onSelectionModeChanged: (isSelecting, count,
                    {onChat, onShare, onDelete, onClose}) {
                  setState(() {
                    _isSearchSelectionMode = isSelecting;
                    _searchSelectedCount = count;
                    _onSearchChat = onChat;
                    _onSearchShare = onShare;
                    _onSearchDelete = onDelete;
                    _onSearchClose = onClose;
                  });
                },
              ),

              // Tab 2: AI Chat & RAG Assistant (with its own Scaffold & ChatHeader)
              Builder(
                builder: (ctx) {
                  try {
                    ctx.read<ChatBloc>();
                    return ChatScreen(
                      showBottomNav: false,
                      showHeader: false,
                      onBackTap: () {
                        context
                            .read<DashboardBloc>()
                            .add(const ChangeNavigationTab(0));
                      },
                    );
                  } catch (_) {
                    return const SizedBox.shrink();
                  }
                },
              ),
            ],
          ),
          bottomNavigationBar: _buildBottomBar(context, state),
        );
      },
    );

    if (!hasDeletionCubit) {
      return scaffold;
    }

    return BlocListener<DocumentDeletionCubit, DocumentDeletionState>(
      listenWhen: (prev, curr) =>
          curr.status == DeletionStatus.success ||
          curr.status == DeletionStatus.failure,
      listener: (context, state) {
        if (state.status == DeletionStatus.success) {
          // 1. Refresh Dashboard document library
          context.read<DashboardBloc>().add(const LoadDashboardData());

          // 2. Refresh Search documents if search query is active
          try {
            final searchBloc = context.read<SearchBloc>();
            if (searchBloc.state.query.trim().isNotEmpty) {
              searchBloc.add(SearchQuerySubmitted(searchBloc.state.query));
            }
          } catch (_) {}

          final count = state.lastDeletedIds.length;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                count == 1 ? 'Document deleted' : 'Deleted $count file(s)',
              ),
              duration: const Duration(seconds: 2),
            ),
          );
        } else if (state.status == DeletionStatus.failure &&
            state.errorMessage != null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Delete failed: ${state.errorMessage}'),
              backgroundColor: AppColors.error,
              duration: const Duration(seconds: 3),
            ),
          );
        }
      },
      child: scaffold,
    );
  }

  Widget _buildBottomBar(BuildContext context, DashboardState state) {
    final isSearchTab = state.currentNavIndex == 1;
    final isDashboardTab = state.currentNavIndex == 0;

    // Independent search selection mode bar
    if (isSearchTab && _isSearchSelectionMode) {
      return BatchActionBar(
        selectedCount: _searchSelectedCount,
        onChatTap: () => _onSearchChat?.call(),
        onShareTap: () => _onSearchShare?.call(),
        onDeleteTap: () => _onSearchDelete?.call(),
        onCloseTap: () => _onSearchClose?.call(),
      );
    }

    // Independent dashboard selection mode bar
    if (isDashboardTab && state.isSelectionMode) {
      return BatchActionBar(
        selectedCount: state.selectedCount,
        onChatTap: () {
          context.read<DashboardBloc>().add(const ChangeNavigationTab(2));
        },
        onShareTap: () {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Sharing ${state.selectedCount} file(s)...',
              ),
              duration: const Duration(seconds: 2),
            ),
          );
        },
        onDeleteTap: () async {
          final dashboardBloc = context.read<DashboardBloc>();
          final selectedDocs = dashboardBloc.state.documents
              .where((doc) => doc.isSelected)
              .map((doc) => doc.id)
              .toList();
          final confirmed = await DocumentDeletionDialog.show(
            context,
            count: selectedDocs.length,
          );
          if (confirmed && context.mounted) {
            dashboardBloc.add(const ToggleSelectionMode(false));
            await context
                .read<DocumentDeletionCubit>()
                .deleteDocuments(selectedDocs);
          }
        },
        onCloseTap: () {
          context.read<DashboardBloc>().add(const ToggleSelectionMode(false));
        },
      );
    }

    return DashboardBottomNav(
      currentIndex: state.currentNavIndex,
      onTabSelected: (index) {
        context.read<DashboardBloc>().add(ChangeNavigationTab(index));
      },
    );
  }
}
