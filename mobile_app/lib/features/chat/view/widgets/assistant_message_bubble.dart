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
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  color: AppColors.primaryContainer,
                  borderRadius: BorderRadius.circular(6),
                ),
                alignment: Alignment.center,
                child: const Icon(
                  Icons.auto_awesome,
                  color: AppColors.onPrimary,
                  size: 13,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'OmniDoc AI',
                style: AppTypography.labelMd.copyWith(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // Message Body Card
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(
              horizontal: 16.0,
              vertical: 14.0,
            ),
            decoration: BoxDecoration(
              color: AppColors.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: AppColors.outlineVariant.withValues(alpha: 0.7),
                width: 1.0,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.03),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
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
                  for (var i = 0; i < message.synthesisPoints.length; i++) ...[
                    _buildSynthesisPoint(message.synthesisPoints[i]),
                    if (i < message.synthesisPoints.length - 1)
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
  static final RegExp _numberedRegex = RegExp(r'^\s*(\d+)[\.\)]\s+(.*)$');
  static final RegExp _quoteRegex = RegExp(r'^\s*>\s+(.*)$');
  static final RegExp _dividerRegex = RegExp(r'^[-*_]{3,}$');

  static const Set<String> _abbreviations = {
    'p',
    'pp',
    'pg',
    'fig',
    'eq',
    'sec',
    'no',
    'dr',
    'mr',
    'mrs',
    'ms',
    'prof',
    'vs',
    'etc',
    'inc',
    'ltd',
    'jr',
    'sr',
    'e.g',
    'i.e',
  };

  const _FormattedAnswerBody({
    required this.content,
    required this.citations,
    this.onCitationTap,
  });

  TextStyle get _proseStyle => AppTypography.bodyMd.copyWith(
        fontSize: 14.5,
        color: AppColors.onSurface,
        height: 1.58,
        letterSpacing: -0.05,
      );

  /// Splits dense prose blocks (> 180 chars) into scannable 1-2 sentence
  /// paragraphs while leaving abbreviations, decimals, and `[...]` untouched.
  List<String> _splitDenseParagraph(String text) {
    final trimmed = text.trim();
    if (trimmed.length <= 180) return [trimmed];

    final sentences = <String>[];
    var start = 0;
    var bracketDepth = 0;
    var inCode = false;

    for (var i = 0; i < trimmed.length - 2; i++) {
      final ch = trimmed[i];
      if (ch == '`') {
        inCode = !inCode;
        continue;
      }
      if (inCode) continue;
      if (ch == '[') {
        bracketDepth++;
        continue;
      }
      if (ch == ']' && bracketDepth > 0) {
        bracketDepth--;
        continue;
      }
      if (bracketDepth > 0) continue;

      if (ch == '.' || ch == '!' || ch == '?') {
        if (trimmed[i + 1] != ' ') continue;

        var nextIdx = i + 1;
        while (nextIdx < trimmed.length && trimmed[nextIdx] == ' ') {
          nextIdx++;
        }
        if (nextIdx >= trimmed.length) continue;

        final nextChar = trimmed[nextIdx];
        final isSentenceStart =
            (nextChar.codeUnitAt(0) >= 65 && nextChar.codeUnitAt(0) <= 90) ||
                nextChar == '*' ||
                nextChar == '#';
        if (!isSentenceStart) continue;

        if (ch == '.') {
          if (i > 0 && trimmed[i - 1] == '.') continue;
          final beforeDot = trimmed.substring(start, i);
          final wordMatch = RegExp(r'([A-Za-z.]+)$').firstMatch(beforeDot);
          if (wordMatch != null) {
            final wordLower = wordMatch.group(1)!.toLowerCase();
            if (_abbreviations.contains(wordLower) || wordLower.length == 1) {
              continue;
            }
          }
        }

        final sentence = trimmed.substring(start, i + 1).trim();
        if (sentence.isNotEmpty) {
          sentences.add(sentence);
          start = nextIdx;
        }
      }
    }

    final tail = trimmed.substring(start).trim();
    if (tail.isNotEmpty) {
      sentences.add(tail);
    }

    if (sentences.length <= 1) return [trimmed];

    final paragraphs = <String>[];
    final buffer = StringBuffer();

    for (final sentence in sentences) {
      if (buffer.isEmpty) {
        buffer.write(sentence);
      } else if (buffer.length + sentence.length + 1 <= 240 &&
          buffer.length < 140) {
        buffer.write(' $sentence');
      } else {
        paragraphs.add(buffer.toString());
        buffer
          ..clear()
          ..write(sentence);
      }
    }
    if (buffer.isNotEmpty) {
      paragraphs.add(buffer.toString());
    }
    return paragraphs;
  }

  @override
  Widget build(BuildContext context) {
    final rawLines = content.replaceAll('\r\n', '\n').split('\n');
    final blocks = <Widget>[];

    void addBlock(Widget child, {double gapBefore = 10.0}) {
      if (blocks.isNotEmpty) {
        blocks.add(SizedBox(height: gapBefore));
      }
      blocks.add(child);
    }

    for (var i = 0; i < rawLines.length; i++) {
      final line = rawLines[i].trimRight();
      final trimmed = line.trim();
      if (trimmed.isEmpty) continue;

      if (_dividerRegex.hasMatch(trimmed)) {
        addBlock(
          Divider(
            height: 8,
            thickness: 1,
            color: AppColors.outlineVariant.withValues(alpha: 0.6),
          ),
        );
        continue;
      }

      final headingMatch = _headingRegex.firstMatch(trimmed);
      if (headingMatch != null) {
        addBlock(
          _InteractiveMessageLine(
            text: headingMatch.group(1)!.trim(),
            baseStyle: AppTypography.titleSm.copyWith(
              fontSize: 15.5,
              color: AppColors.primary,
              fontWeight: FontWeight.w700,
              height: 1.4,
            ),
            citations: citations,
            onCitationTap: onCitationTap,
          ),
          gapBefore: 14.0,
        );
        continue;
      }

      final quoteMatch = _quoteRegex.firstMatch(line);
      if (quoteMatch != null) {
        addBlock(
          Container(
            padding: const EdgeInsets.only(left: 12.0, top: 2.0, bottom: 2.0),
            decoration: const BoxDecoration(
              border: Border(
                left: BorderSide(
                  color: AppColors.secondary,
                  width: 3.0,
                ),
              ),
            ),
            child: _InteractiveMessageLine(
              text: quoteMatch.group(1)!.trim(),
              baseStyle: _proseStyle.copyWith(
                color: AppColors.onSurfaceVariant,
              ),
              citations: citations,
              onCitationTap: onCitationTap,
            ),
          ),
        );
        continue;
      }

      final bulletMatch = _bulletRegex.firstMatch(line);
      if (bulletMatch != null) {
        addBlock(
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 6,
                height: 6,
                margin: const EdgeInsets.only(top: 8.5),
                decoration: const BoxDecoration(
                  color: AppColors.secondary,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _InteractiveMessageLine(
                  text: bulletMatch.group(1)!.trim(),
                  baseStyle: _proseStyle,
                  citations: citations,
                  onCitationTap: onCitationTap,
                ),
              ),
            ],
          ),
          gapBefore: 7.0,
        );
        continue;
      }

      final numberedMatch = _numberedRegex.firstMatch(line);
      if (numberedMatch != null) {
        addBlock(
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 24,
                child: Text(
                  '${numberedMatch.group(1)}.',
                  style: _proseStyle.copyWith(
                    color: AppColors.primaryContainer,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: _InteractiveMessageLine(
                  text: numberedMatch.group(2)!.trim(),
                  baseStyle: _proseStyle,
                  citations: citations,
                  onCitationTap: onCitationTap,
                ),
              ),
            ],
          ),
          gapBefore: 7.0,
        );
        continue;
      }

      for (final paragraph in _splitDenseParagraph(trimmed)) {
        addBlock(
          _InteractiveMessageLine(
            text: paragraph,
            baseStyle: _proseStyle,
            citations: citations,
            onCitationTap: onCitationTap,
          ),
        );
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: blocks,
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
    r'(\[[^\[\]]+\]\(https?://[^\s\)]+\)|\*\*[^*]+\*\*|`[^`]+`|\*(?!\s)[^*]+(?<!\s)\*|\[[^\[\]]+\]|https?://[^\s\)\]]+)',
  );
  static final RegExp _markdownLinkRegex = RegExp(
    r'^\[([^\[\]]+)\]\((https?://[^\s\)]+)\)$',
  );
  static final RegExp _docExtensionRegex = RegExp(
    r'\.(pdf|docx?|txt|png|jpe?g|webp|gif|mp3|wav|m4a|aac|ogg|flac)\b',
    caseSensitive: false,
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

  static final RegExp _inlinePageRegex = RegExp(
    r'(?:pages?|pg\.?|pp?\.?)\s*[:.]?\s*(\d+(?:\s*,\s*\d+)*)',
    caseSensitive: false,
  );
  static final RegExp _digitsRegex = RegExp(r'\d+');

  CitationItem? _matchCitation(String tokenInner) {
    final lower = tokenInner.toLowerCase();
    for (final citation in widget.citations) {
      final titleLower = citation.title.toLowerCase();
      if (titleLower.isNotEmpty && lower.contains(titleLower)) {
        return _withInlinePagesIfPresent(citation, tokenInner);
      }
      if (citation.url != null && citation.url!.toLowerCase() == lower) {
        return _withInlinePagesIfPresent(citation, tokenInner);
      }
    }
    return null;
  }

  CitationItem _withInlinePagesIfPresent(
    CitationItem citation,
    String tokenInner,
  ) {
    if (citation.type == DocumentType.image) return citation;

    final titleIdx = tokenInner.toLowerCase().indexOf(citation.title.toLowerCase());
    final remainder = titleIdx >= 0
        ? '${tokenInner.substring(0, titleIdx)} ${tokenInner.substring(titleIdx + citation.title.length)}'
        : tokenInner;

    final inlinePages = _extractPageNumbers(remainder);
    if (inlinePages.isEmpty) return citation;
    return citation.copyWith(pages: inlinePages);
  }

  List<int> _extractPageNumbers(String source) {
    final match = _inlinePageRegex.firstMatch(source);
    if (match == null) return const [];
    final pages = <int>[];
    for (final digitMatch in _digitsRegex.allMatches(match.group(1)!)) {
      final value = int.tryParse(digitMatch.group(0)!);
      if (value != null && value > 0 && !pages.contains(value)) {
        pages.add(value);
      }
    }
    return pages;
  }

  bool _looksLikeStandaloneCitation(String inner) {
    return _inlinePageRegex.hasMatch(inner) || _docExtensionRegex.hasMatch(inner);
  }

  DocumentType _inferTypeFromName(String name) {
    final lower = name.toLowerCase();
    if (lower.endsWith('.jpg') ||
        lower.endsWith('.jpeg') ||
        lower.endsWith('.png') ||
        lower.endsWith('.webp') ||
        lower.endsWith('.gif')) {
      return DocumentType.image;
    }
    if (lower.endsWith('.mp3') ||
        lower.endsWith('.wav') ||
        lower.endsWith('.m4a') ||
        lower.endsWith('.aac') ||
        lower.endsWith('.ogg') ||
        lower.endsWith('.flac')) {
      return DocumentType.audio;
    }
    if (lower.endsWith('.txt') ||
        lower.endsWith('.doc') ||
        lower.endsWith('.docx')) {
      return DocumentType.docx;
    }
    return DocumentType.pdf;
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
    return CitationItem(
      title: title,
      reference: '',
      type: _inferTypeFromName(title),
      url: rawUrl,
    );
  }

  String _formatInlineCitationLabel({
    required String title,
    required DocumentType type,
    required List<int> pages,
  }) {
    if (type == DocumentType.image || pages.isEmpty) {
      return title;
    }
    if (pages.length == 1) {
      return '$title · p. ${pages.first}';
    }
    return '$title · pp. ${pages.join(', ')}';
  }

  InlineSpan _buildInlineCitationPill({
    required String label,
    required DocumentType type,
    VoidCallback? onTap,
  }) {
    final isClickable = onTap != null;
    final IconData iconData;
    switch (type) {
      case DocumentType.image:
        iconData = Icons.image_outlined;
      case DocumentType.audio:
        iconData = Icons.graphic_eq;
      case DocumentType.docx:
        iconData = Icons.description_outlined;
      case DocumentType.pdf:
        iconData = Icons.picture_as_pdf_outlined;
    }

    return WidgetSpan(
      alignment: PlaceholderAlignment.middle,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2.0),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(6),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 230),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 7.0,
                  vertical: 2.0,
                ),
                decoration: BoxDecoration(
                  color: isClickable
                      ? AppColors.secondary.withValues(alpha: 0.1)
                      : AppColors.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: isClickable
                        ? AppColors.secondary.withValues(alpha: 0.3)
                        : AppColors.outlineVariant.withValues(alpha: 0.7),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      iconData,
                      size: 12,
                      color: isClickable
                          ? AppColors.secondary
                          : AppColors.textMuted,
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.labelSm.copyWith(
                          color: isClickable
                              ? AppColors.secondary
                              : AppColors.primaryContainer,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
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
      final mdLinkMatch = _markdownLinkRegex.firstMatch(token);
      if (mdLinkMatch != null) {
        final linkLabel = mdLinkMatch.group(1)!.trim();
        final linkUrl = mdLinkMatch.group(2)!;
        final target = _citationFromUrl(linkUrl);
        TapGestureRecognizer? recognizer;
        if (widget.onCitationTap != null) {
          recognizer = TapGestureRecognizer()
            ..onTap = () => widget.onCitationTap!(target);
          _recognizers.add(recognizer);
        }
        spans.add(
          TextSpan(
            text: linkLabel,
            recognizer: recognizer,
            style: const TextStyle(
              color: AppColors.secondary,
              fontWeight: FontWeight.w600,
              decoration: TextDecoration.underline,
              decorationColor: AppColors.secondary,
            ),
          ),
        );
      } else if (token.startsWith('**') &&
          token.endsWith('**') &&
          token.length > 4) {
        spans.add(
          TextSpan(
            text: token.substring(2, token.length - 2),
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              color: AppColors.primaryContainer,
            ),
          ),
        );
      } else if (token.startsWith('`') &&
          token.endsWith('`') &&
          token.length > 2) {
        spans.add(
          TextSpan(
            text: ' ${token.substring(1, token.length - 1)} ',
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: (widget.baseStyle.fontSize ?? 14) - 1,
              color: AppColors.primary,
              backgroundColor: AppColors.surfaceContainerLow,
              fontWeight: FontWeight.w500,
            ),
          ),
        );
      } else if (token.startsWith('*') &&
          token.endsWith('*') &&
          token.length > 2) {
        spans.add(
          TextSpan(
            text: token.substring(1, token.length - 1),
            style: const TextStyle(fontStyle: FontStyle.italic),
          ),
        );
      } else if (token.startsWith('[') && token.endsWith(']')) {
        final inner = token.substring(1, token.length - 1).trim();
        final matched = _matchCitation(inner);
        if (matched != null) {
          final label = _formatInlineCitationLabel(
            title: matched.title,
            type: matched.type,
            pages: matched.resolvedPages,
          );
          spans.add(
            _buildInlineCitationPill(
              label: label,
              type: matched.type,
              onTap: widget.onCitationTap != null
                  ? () => widget.onCitationTap!(matched)
                  : null,
            ),
          );
        } else if (_looksLikeStandaloneCitation(inner)) {
          final cleanedName = inner
              .replaceAll(
                RegExp(
                  r',?\s*(?:pages?|pg\.?|pp?\.?)\s*[:.]?\s*\d+(?:\s*,\s*\d+)*',
                  caseSensitive: false,
                ),
                '',
              )
              .trim();
          final docName = cleanedName.isEmpty ? inner : cleanedName;
          final docType = _inferTypeFromName(docName);
          final label = _formatInlineCitationLabel(
            title: docName,
            type: docType,
            pages: docType == DocumentType.image
                ? const []
                : _extractPageNumbers(inner),
          );
          spans.add(
            _buildInlineCitationPill(
              label: label,
              type: docType,
            ),
          );
        } else {
          spans.add(TextSpan(text: token));
        }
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
            style: const TextStyle(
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
