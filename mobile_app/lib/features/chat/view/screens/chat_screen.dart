import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:share_plus/share_plus.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/omni_doc_app_bar.dart';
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
          0.0,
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
        final chatBody = Column(
          children: [
            // 1. Chat Feed Area: scrollable message list or empty state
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
                      : ListView.builder(
                          controller: _scrollController,
                          reverse: true,
                          physics: const BouncingScrollPhysics(),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16.0,
                            vertical: 12.0,
                          ),
                          itemCount: state.messages.length + 1,
                          itemBuilder: (context, index) {
                            if (index == state.messages.length) {
                              return Center(
                                child: Padding(
                                  padding: const EdgeInsets.only(
                                    top: 8.0,
                                    bottom: 16.0,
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
                              );
                            }

                            final message = state
                                .messages[state.messages.length - 1 - index];
                            if (message.sender == MessageSender.user) {
                              return UserMessageBubble(message: message);
                            }
                            return AssistantMessageBubble(
                              message: message,
                              sharePlus: widget.sharePlus,
                              onCitationTap: (citation) =>
                                  _openCitationPreview(context, citation),
                              onAccurateTap: () {
                                context.read<ChatBloc>().add(
                                      SubmitMessageFeedback(
                                        messageId: message.id,
                                        isAccurate: true,
                                      ),
                                    );
                              },
                            );
                          },
                        ),
                ),
              ),
            ),

            // 2. Sticky Bottom Input Bar
            Container(
              width: double.infinity,
              decoration: const BoxDecoration(
                color: AppColors.surfaceContainerLowest,
                border: Border(
                  top: BorderSide(
                    color: AppColors.outlineVariant,
                    width: 0.5,
                  ),
                ),
              ),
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
        );

        final isKeyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;

        return Scaffold(
          backgroundColor: AppColors.surfaceContainerLowest,
          resizeToAvoidBottomInset: true,
          appBar: _buildMinimalAppBar(context),
          body: SafeArea(
            top: false,
            child: chatBody,
          ),
          bottomNavigationBar: widget.showBottomNav && !isKeyboardOpen
              ? DashboardBottomNav(
                  currentIndex: 2,
                  onTabSelected: (index) {
                    if (widget.onBackTap != null && index == 0) {
                      widget.onBackTap!();
                    } else if (index == 0) {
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
    return OmniDocAppBar(
      titleText: 'AI Chat',
      leadingBadgeIcon: Icons.auto_awesome,
      backIconColor: AppColors.primaryContainer,
      onBackTap: widget.showHeader
          ? () {
              if (widget.onBackTap != null) {
                widget.onBackTap!();
              } else if (Navigator.canPop(context)) {
                Navigator.pop(context);
              }
            }
          : null,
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
        initialPage: citation.targetPage,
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
