import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/app_snackbar.dart';
import '../../../dashboard/repository/models/document_item.dart';
import '../../repository/models/chat_message.dart';
import '../../utils/chat_share_helper.dart';
import 'grounding_citation_card.dart';

class AssistantMessageBubble extends StatelessWidget {
  final ChatMessage message;
  final VoidCallback? onCopyTap;
  final VoidCallback? onShareTap;
  final VoidCallback? onAccurateTap;
  final VoidCallback? onExportTap;
  final ValueChanged<CitationItem>? onCitationTap;
  final SharePlus? sharePlus;

  const AssistantMessageBubble({
    super.key,
    required this.message,
    this.onCopyTap,
    this.onShareTap,
    this.onAccurateTap,
    this.onExportTap,
    this.onCitationTap,
    this.sharePlus,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 16.0, bottom: 20.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Assistant Identity Tag
          Row(
            children: [
              Container(
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  color: AppColors.primaryContainer,
                  borderRadius: BorderRadius.circular(4),
                ),
                alignment: Alignment.center,
                child: const Icon(
                  Icons.auto_awesome,
                  color: AppColors.onPrimary,
                  size: 12,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                'OmniDoc AI',
                style: AppTypography.labelMd.copyWith(
                  color: AppColors.primaryContainer,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // Message Body Card
          Container(
            padding: const EdgeInsets.all(16.0),
            decoration: BoxDecoration(
              color: AppColors.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: AppColors.outlineVariant,
                width: 1.0,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (message.content.trim().isNotEmpty)
                  _FormattedAnswerBody(
                    content: message.content,
                    citations: message.citations,
                    onCitationTap: onCitationTap,
                  ),

                if (message.synthesisPoints.isNotEmpty) ...[
                  if (message.content.trim().isNotEmpty)
                    const SizedBox(height: 12),
                  for (final point in message.synthesisPoints) ...[
                    _buildSynthesisPoint(point),
                    const SizedBox(height: 10),
                  ],
                ],
              ],
            ),
          ),

          if (message.citations.isNotEmpty) ...[
            const SizedBox(height: 8),
            GroundingCitationCard(
              citations: message.citations,
              onCitationTap: onCitationTap,
            ),
          ],

          // Quick Action Row: Copy & Share
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.only(left: 4.0),
            child: Row(
              children: [
                _buildActionItem(
                  icon: Icons.content_copy_outlined,
                  label: 'Copy',
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: message.content));
                    AppSnackBar.showSuccess(
                      context,
                      'Response copied to clipboard',
                    );
                    onCopyTap?.call();
                  },
                ),
                const SizedBox(width: 16),
                Builder(
                  builder: (shareButtonContext) => _buildActionItem(
                    icon: Icons.share_outlined,
                    label: 'Share',
                    onTap: () => _handleShareTap(shareButtonContext),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _handleShareTap(BuildContext shareButtonContext) async {
    if (onShareTap != null) {
      onShareTap!();
      return;
    }
    if (onExportTap != null) {
      onExportTap!();
      return;
    }

    final origin = ChatShareHelper.computeShareOrigin(shareButtonContext);
    try {
      final result = await ChatShareHelper.shareMessage(
        message,
        sharePositionOrigin: origin,
        sharePlus: sharePlus,
      );
      if (!shareButtonContext.mounted) return;
      if (result.status == ShareResultStatus.unavailable) {
        AppSnackBar.showInfo(
          shareButtonContext,
          'Sharing is unavailable on this device',
        );
      }
    } catch (_) {
      if (shareButtonContext.mounted) {
        AppSnackBar.showError(
          shareButtonContext,
          'Failed to share response. Please try again.',
        );
      }
    }
  }

  Widget _buildSynthesisPoint(SynthesisPoint point) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 20,
          height: 20,
          decoration: BoxDecoration(
            color: AppColors.surfaceContainerLow,
            shape: BoxShape.circle,
            border: Border.all(
              color: AppColors.outlineVariant,
              width: 1,
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            '${point.number}',
            style: AppTypography.labelSm.copyWith(
              color: AppColors.primaryContainer,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: RichText(
            text: TextSpan(
              style: AppTypography.bodyMd.copyWith(
                color: AppColors.onSurface,
                height: 1.45,
              ),
              children: [
                TextSpan(
                  text: '${point.title}: ',
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    color: AppColors.primaryContainer,
                  ),
                ),
                _buildHighlightedDescription(
                  point.description,
                  point.highlight,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  TextSpan _buildHighlightedDescription(String description, String? highlight) {
    if (highlight == null || !description.contains(highlight)) {
      return TextSpan(text: description);
    }

    final parts = description.split(highlight);
    return TextSpan(
      children: [
        TextSpan(text: parts[0]),
        TextSpan(
          text: highlight,
          style: const TextStyle(
            color: AppColors.secondary,
            fontWeight: FontWeight.w600,
          ),
        ),
        if (parts.length > 1) TextSpan(text: parts[1]),
      ],
    );
  }

  Widget _buildActionItem({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    Color? textColor,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(4),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4.0, vertical: 2.0),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: textColor ?? AppColors.outline,
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: AppTypography.labelSm.copyWith(
                color: textColor ?? AppColors.outline,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FormattedAnswerBody extends StatelessWidget {
  final String content;
  final List<CitationItem> citations;
  final ValueChanged<CitationItem>? onCitationTap;

  static final RegExp _headingRegex = RegExp(r'^#{1,3}\s+(.*)$');
  static final RegExp _bulletRegex = RegExp(r'^\s*[\*\-•]\s+(.*)$');
  static final RegExp _numberedRegex = RegExp(r'^\s*(\d+)\.\s+(.*)$');

  const _FormattedAnswerBody({
    required this.content,
    required this.citations,
    this.onCitationTap,
  });

  @override
  Widget build(BuildContext context) {
    final rawLines = content.replaceAll('\r\n', '\n').split('\n');
    final widgets = <Widget>[];

    for (var i = 0; i < rawLines.length; i++) {
      final line = rawLines[i].trimRight();
      if (line.trim().isEmpty) {
        if (widgets.isNotEmpty && widgets.last is! SizedBox) {
          widgets.add(const SizedBox(height: 8));
        }
        continue;
      }

      final headingMatch = _headingRegex.firstMatch(line.trim());
      if (headingMatch != null) {
        widgets.add(
          _InteractiveMessageLine(
            text: headingMatch.group(1)!.trim(),
            baseStyle: AppTypography.titleSm.copyWith(
              color: AppColors.primary,
              fontWeight: FontWeight.w700,
              height: 1.4,
            ),
            citations: citations,
            onCitationTap: onCitationTap,
          ),
        );
        widgets.add(const SizedBox(height: 6));
        continue;
      }

      final bulletMatch = _bulletRegex.firstMatch(line);
      if (bulletMatch != null) {
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 8.0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 6,
                  height: 6,
                  margin: const EdgeInsets.only(top: 8.0),
                  decoration: const BoxDecoration(
                    color: AppColors.secondary,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _InteractiveMessageLine(
                    text: bulletMatch.group(1)!.trim(),
                    baseStyle: AppTypography.bodyMd.copyWith(
                      color: AppColors.onSurface,
                      height: 1.5,
                    ),
                    citations: citations,
                    onCitationTap: onCitationTap,
                  ),
                ),
              ],
            ),
          ),
        );
        continue;
      }

      final numberedMatch = _numberedRegex.firstMatch(line);
      if (numberedMatch != null) {
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 8.0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 22,
                  child: Text(
                    '${numberedMatch.group(1)}.',
                    style: AppTypography.bodyMd.copyWith(
                      color: AppColors.primaryContainer,
                      fontWeight: FontWeight.w600,
                      height: 1.5,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: _InteractiveMessageLine(
                    text: numberedMatch.group(2)!.trim(),
                    baseStyle: AppTypography.bodyMd.copyWith(
                      color: AppColors.onSurface,
                      height: 1.5,
                    ),
                    citations: citations,
                    onCitationTap: onCitationTap,
                  ),
                ),
              ],
            ),
          ),
        );
        continue;
      }

      widgets.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 8.0),
          child: _InteractiveMessageLine(
            text: line.trim(),
            baseStyle: AppTypography.bodyMd.copyWith(
              color: AppColors.onSurface,
              height: 1.5,
            ),
            citations: citations,
            onCitationTap: onCitationTap,
          ),
        ),
      );
    }

    if (widgets.isNotEmpty && widgets.last is SizedBox) {
      widgets.removeLast();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: widgets,
    );
  }
}

class _InteractiveMessageLine extends StatefulWidget {
  final String text;
  final TextStyle baseStyle;
  final List<CitationItem> citations;
  final ValueChanged<CitationItem>? onCitationTap;

  const _InteractiveMessageLine({
    required this.text,
    required this.baseStyle,
    required this.citations,
    this.onCitationTap,
  });

  @override
  State<_InteractiveMessageLine> createState() =>
      _InteractiveMessageLineState();
}

class _InteractiveMessageLineState extends State<_InteractiveMessageLine> {
  static final RegExp _tokenRegex = RegExp(
    r'(\*\*[^*]+\*\*|\[[^\[\]]+\]|https?://[^\s\)\]]+)',
  );

  final List<TapGestureRecognizer> _recognizers = [];

  @override
  void dispose() {
    _clearRecognizers();
    super.dispose();
  }

  void _clearRecognizers() {
    for (final recognizer in _recognizers) {
      recognizer.dispose();
    }
    _recognizers.clear();
  }

  CitationItem? _matchCitation(String tokenInner) {
    final lower = tokenInner.toLowerCase();
    for (final citation in widget.citations) {
      final titleLower = citation.title.toLowerCase();
      if (titleLower.isNotEmpty && lower.contains(titleLower)) {
        return citation;
      }
      if (citation.url != null && citation.url!.toLowerCase() == lower) {
        return citation;
      }
    }
    return null;
  }

  CitationItem _citationFromUrl(String rawUrl) {
    for (final citation in widget.citations) {
      if (citation.url == rawUrl || citation.transcriptionUrl == rawUrl) {
        return citation;
      }
    }
    final uri = Uri.tryParse(rawUrl);
    final rawName =
        (uri != null && uri.pathSegments.isNotEmpty) ? uri.pathSegments.last : 'Document';
    final title = rawName.isEmpty ? 'Document' : rawName;
    final lower = title.toLowerCase();
    final DocumentType type;
    if (lower.endsWith('.jpg') ||
        lower.endsWith('.jpeg') ||
        lower.endsWith('.png') ||
        lower.endsWith('.webp')) {
      type = DocumentType.image;
    } else if (lower.endsWith('.mp3') ||
        lower.endsWith('.wav') ||
        lower.endsWith('.m4a')) {
      type = DocumentType.audio;
    } else if (lower.endsWith('.txt') ||
        lower.endsWith('.doc') ||
        lower.endsWith('.docx')) {
      type = DocumentType.docx;
    } else {
      type = DocumentType.pdf;
    }
    return CitationItem(
      title: title,
      reference: '',
      type: type,
      url: rawUrl,
    );
  }

  @override
  Widget build(BuildContext context) {
    _clearRecognizers();

    final spans = <InlineSpan>[];
    var currentIndex = 0;

    for (final match in _tokenRegex.allMatches(widget.text)) {
      if (match.start > currentIndex) {
        spans.add(
          TextSpan(text: widget.text.substring(currentIndex, match.start)),
        );
      }

      final token = match.group(0)!;
      if (token.startsWith('**') && token.endsWith('**') && token.length > 4) {
        spans.add(
          TextSpan(
            text: token.substring(2, token.length - 2),
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              color: AppColors.primaryContainer,
            ),
          ),
        );
      } else if (token.startsWith('[') && token.endsWith(']')) {
        final inner = token.substring(1, token.length - 1);
        final matched = _matchCitation(inner);
        TapGestureRecognizer? recognizer;
        if (matched != null && widget.onCitationTap != null) {
          recognizer = TapGestureRecognizer()
            ..onTap = () => widget.onCitationTap!(matched);
          _recognizers.add(recognizer);
        }
        spans.add(
          TextSpan(
            text: token,
            recognizer: recognizer,
            style: TextStyle(
              color: AppColors.secondary,
              fontWeight: FontWeight.w600,
              decoration:
                  recognizer != null ? TextDecoration.underline : null,
              decorationColor: AppColors.secondary,
            ),
          ),
        );
      } else if (token.startsWith('http://') || token.startsWith('https://')) {
        final target = _citationFromUrl(token);
        TapGestureRecognizer? recognizer;
        if (widget.onCitationTap != null) {
          recognizer = TapGestureRecognizer()
            ..onTap = () => widget.onCitationTap!(target);
          _recognizers.add(recognizer);
        }
        spans.add(
          TextSpan(
            text: target.title,
            recognizer: recognizer,
            style: TextStyle(
              color: AppColors.secondary,
              fontWeight: FontWeight.w600,
              decoration: TextDecoration.underline,
              decorationColor: AppColors.secondary,
            ),
          ),
        );
      }

      currentIndex = match.end;
    }

    if (currentIndex < widget.text.length) {
      spans.add(TextSpan(text: widget.text.substring(currentIndex)));
    }

    return Text.rich(
      TextSpan(
        style: widget.baseStyle,
        children: spans.isEmpty ? [TextSpan(text: widget.text)] : spans,
      ),
    );
  }
}
