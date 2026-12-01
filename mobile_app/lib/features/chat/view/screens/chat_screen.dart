import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:share_plus/share_plus.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/preview/file_preview_screen.dart';
import '../../../dashboard/repository/models/document_item.dart';
import '../../../dashboard/view/widgets/dashboard_bottom_nav.dart';
import '../../blocs/chat_bloc.dart';
import '../../blocs/chat_event.dart';
import '../../blocs/chat_state.dart';
import '../../repository/models/chat_message.dart';
import '../widgets/assistant_message_bubble.dart';
import '../widgets/chat_input_bar.dart';
import '../widgets/user_message_bubble.dart';
import '../../../../core/utils/app_formatters.dart';
import '../../../../core/utils/app_snackbar.dart';

class ChatScreen extends StatefulWidget {
  final bool showBottomNav;
  final VoidCallback? onBackTap;
  final bool showHeader;
  final SharePlus? sharePlus;

  const ChatScreen({
    super.key,
    this.showBottomNav = true,
    this.onBackTap,
    this.showHeader = false,
    this.sharePlus,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _inputController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    context.read<ChatBloc>().add(const LoadChatData());
  }

  @override
  void dispose() {
    _inputController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ChatBloc, ChatState>(
      listener: (context, state) {
        if (state.status == ChatStatus.success ||
            state.status == ChatStatus.sending) {
          _scrollToBottom();
        } else if (state.status == ChatStatus.failure &&
            state.errorMessage != null) {
          AppSnackBar.showError(
            context,
            'Unable to get a response. Please try again.',
          );
        }
      },
      builder: (context, state) {
        return Scaffold(
          backgroundColor: AppColors.surfaceContainerLowest,
          appBar: _buildMinimalAppBar(context),
          body: SafeArea(
            child: Column(
              children: [
                // 1. Chat Feed Area: static widget if empty, scrollable ListView if messages exist
                Expanded(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 480),
                      child: state.messages.isEmpty
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 24.0,
                                  vertical: 32.0,
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.chat_bubble_outline,
                                      size: 40,
                                      color: AppColors.outline,
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      'Start a conversation',
                                      style: AppTypography.titleSm.copyWith(
                                        color: AppColors.onSurfaceVariant,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Ask questions about your uploaded documents',
                                      style: AppTypography.bodySm.copyWith(
                                        color: AppColors.outline,
                                      ),
                                      textAlign: TextAlign.center,
                                    ),
                                  ],
                                ),
                              ),
                            )
                          : ListView(
                              controller: _scrollController,
                              physics: const BouncingScrollPhysics(),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16.0,
                                vertical: 12.0,
                              ),
                              children: [
                                // Timestamp divider
                                Center(
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 8.0,
                                    ),
                                    child: Text(
                                      AppFormatters.formatHeaderTimestamp(),
                                      style: AppTypography.labelSm.copyWith(
                                        color: AppColors.outline,
                                        fontWeight: FontWeight.w600,
                                        letterSpacing: 0.8,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 8),

                                // Message Bubbles
                                for (final message in state.messages) ...[
                                  if (message.sender == MessageSender.user)
                                    UserMessageBubble(message: message)
                                  else
                                    AssistantMessageBubble(
                                      message: message,
                                      sharePlus: widget.sharePlus,
                                      onCitationTap: (citation) =>
                                          _openCitationPreview(
                                              context, citation),
                                      onAccurateTap: () {
                                        context.read<ChatBloc>().add(
                                              SubmitMessageFeedback(
                                                messageId: message.id,
                                                isAccurate: true,
                                              ),
                                            );
                                      },
                                    ),
                                ],
                              ],
                            ),
                    ),
                  ),
                ),

                // 2. Bottom Input Bar
                Container(
                  color: AppColors.surfaceContainerLowest,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16.0,
                    vertical: 10.0,
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 480),
                      child: ChatInputBar(
                        controller: _inputController,
                        isSending: state.status == ChatStatus.sending,
                        onSend: (text) {
                          context.read<ChatBloc>().add(SendChatMessage(text));
                        },
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          bottomNavigationBar: widget.showBottomNav
              ? DashboardBottomNav(
                  currentIndex: 2, // Chat Tab Active
                  onTabSelected: (index) {
                    if (widget.onBackTap != null && index == 0) {
                      widget.onBackTap!();
                    } else if (index == 0) {
                      // Navigate back to Home/Dashboard
                      if (Navigator.canPop(context)) {
                        Navigator.pop(context);
                      }
                    } else if (index == 1) {
                      AppSnackBar.showInfo(
                        context,
                        'Semantic Search & Similarity',
                      );
                    }
                  },
                )
              : null,
        );
      },
    );
  }

  PreferredSizeWidget _buildMinimalAppBar(BuildContext context) {
    return PreferredSize(
      preferredSize: const Size.fromHeight(56),
      child: Container(
        decoration: const BoxDecoration(
          color: AppColors.surfaceContainerLowest,
          border: Border(
            bottom: BorderSide(
              color: AppColors.outlineVariant,
              width: 1.0,
            ),
          ),
        ),
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding:
                const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
            child: Row(
              children: [
                if (widget.showHeader) ...[
                  InkWell(
                    onTap: () {
                      if (widget.onBackTap != null) {
                        widget.onBackTap!();
                      } else if (Navigator.canPop(context)) {
                        Navigator.pop(context);
                      }
                    },
                    borderRadius: BorderRadius.circular(8),
                    child: const SizedBox(
                      width: 32,
                      height: 32,
                      child: Icon(
                        Icons.arrow_back,
                        color: AppColors.primaryContainer,
                        size: 20,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: AppColors.primaryContainer,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  alignment: Alignment.center,
                  child: const Icon(
                    Icons.auto_awesome,
                    size: 16,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  'AI Chat',
                  style: AppTypography.titleMd.copyWith(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _openCitationPreview(BuildContext context, CitationItem citation) {
    final primaryUrl = citation.url?.trim();
    final transcriptUrl = citation.transcriptionUrl?.trim();

    if (primaryUrl != null && primaryUrl.isNotEmpty) {
      FilePreviewScreen.push(
        context,
        title: citation.title,
        type: citation.type,
        url: primaryUrl,
      );
      return;
    }

    if (transcriptUrl != null && transcriptUrl.isNotEmpty) {
      FilePreviewScreen.push(
        context,
        title: '${citation.title} (Transcript)',
        type: DocumentType.docx,
        url: transcriptUrl,
      );
      return;
    }

    AppSnackBar.showInfo(
      context,
      'Preview URL is unavailable for ${citation.title}',
    );
  }
}
