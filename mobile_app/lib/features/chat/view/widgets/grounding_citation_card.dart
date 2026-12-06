import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../dashboard/repository/models/document_item.dart';
import '../../repository/models/chat_message.dart';

class GroundingCitationCard extends StatelessWidget {
  final List<CitationItem> citations;
  final VoidCallback? onInspectTap;
  final ValueChanged<CitationItem>? onCitationTap;

  const GroundingCitationCard({
    super.key,
    required this.citations,
    this.onInspectTap,
    this.onCitationTap,
  });

  @override
  Widget build(BuildContext context) {
    if (citations.isEmpty) return const SizedBox.shrink();

    final countLabel =
        citations.length == 1 ? '1 file' : '${citations.length} files';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12.0),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppColors.outlineVariant.withValues(alpha: 0.6),
          width: 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.menu_book_outlined,
                size: 15,
                color: AppColors.primaryContainer,
              ),
              const SizedBox(width: 6),
              Text(
                'Sources',
                style: AppTypography.labelMd.copyWith(
                  color: AppColors.primaryContainer,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8.0,
                  vertical: 2.0,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainerLowest,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: AppColors.outlineVariant.withValues(alpha: 0.6),
                  ),
                ),
                child: Text(
                  countLabel,
                  style: AppTypography.labelSm.copyWith(
                    color: AppColors.textMuted,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Column(
            children: [
              for (var i = 0; i < citations.length; i++) ...[
                _buildCitationRow(citations[i]),
                if (i < citations.length - 1) const SizedBox(height: 8),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCitationRow(CitationItem citation) {
    final hasUrl = (citation.url?.trim().isNotEmpty ?? false) ||
        (citation.transcriptionUrl?.trim().isNotEmpty ?? false);
    final formattedRef = citation.formattedReference;
    final typeLabel = _labelForType(citation.type);

    return Material(
      color: AppColors.surfaceContainerLowest,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onCitationTap != null
            ? () => onCitationTap!(citation)
            : onInspectTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 9.0),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: hasUrl
                  ? AppColors.secondary.withValues(alpha: 0.28)
                  : AppColors.outlineVariant.withValues(alpha: 0.7),
              width: 1,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: _badgeBgForType(citation.type),
                  borderRadius: BorderRadius.circular(8),
                ),
                alignment: Alignment.center,
                child: Icon(
                  _iconForType(citation.type),
                  size: 17,
                  color: _iconColorForType(citation.type),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      citation.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.labelLg.copyWith(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          typeLabel,
                          style: AppTypography.labelSm.copyWith(
                            color: AppColors.textMuted,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        if (formattedRef.isNotEmpty) ...[
                          Text(
                            '•',
                            style: AppTypography.labelSm.copyWith(
                              color: AppColors.outline,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6.0,
                              vertical: 1.5,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.secondary.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              formattedRef,
                              style: AppTypography.labelSm.copyWith(
                                color: AppColors.secondary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                Icons.open_in_new,
                size: 15,
                color: hasUrl ? AppColors.secondary : AppColors.outline,
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _labelForType(DocumentType type) {
    switch (type) {
      case DocumentType.pdf:
        return 'PDF';
      case DocumentType.image:
        return 'Image';
      case DocumentType.audio:
        return 'Audio';
      case DocumentType.docx:
        return 'Document';
    }
  }

  Color _badgeBgForType(DocumentType type) {
    switch (type) {
      case DocumentType.pdf:
        return AppColors.pdfBg;
      case DocumentType.image:
        return AppColors.imageBg;
      case DocumentType.audio:
        return AppColors.audioBg;
      case DocumentType.docx:
        return AppColors.docBg;
    }
  }

  IconData _iconForType(DocumentType type) {
    switch (type) {
      case DocumentType.audio:
        return Icons.graphic_eq;
      case DocumentType.image:
        return Icons.image_outlined;
      case DocumentType.docx:
        return Icons.description_outlined;
      case DocumentType.pdf:
        return Icons.picture_as_pdf_outlined;
    }
  }

  Color _iconColorForType(DocumentType type) {
    switch (type) {
      case DocumentType.audio:
        return AppColors.secondary;
      case DocumentType.image:
        return AppColors.primary;
      case DocumentType.docx:
        return AppColors.primaryContainer;
      case DocumentType.pdf:
        return AppColors.error;
    }
  }
}
