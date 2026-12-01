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

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 10.0),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: AppColors.outlineVariant.withValues(alpha: 0.5),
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
                size: 14,
                color: AppColors.outline,
              ),
              const SizedBox(width: 6),
              Text(
                'Sources:',
                style: AppTypography.labelSm.copyWith(
                  color: AppColors.outline,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8.0,
            runSpacing: 6.0,
            children: [
              for (final citation in citations) _buildCitationTag(citation),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCitationTag(CitationItem citation) {
    final hasUrl = (citation.url?.trim().isNotEmpty ?? false) ||
        (citation.transcriptionUrl?.trim().isNotEmpty ?? false);
    final iconData = _iconForType(citation.type);
    final iconColor = _iconColorForType(citation.type);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onCitationTap != null
            ? () => onCitationTap!(citation)
            : onInspectTap,
        borderRadius: BorderRadius.circular(6),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 5.0),
          constraints: const BoxConstraints(maxWidth: 260),
          decoration: BoxDecoration(
            color: AppColors.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(
              color: hasUrl
                  ? AppColors.secondary.withValues(alpha: 0.45)
                  : AppColors.outlineVariant,
              width: 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(iconData, size: 13, color: iconColor),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  citation.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.bodySm.copyWith(
                    color: AppColors.primaryContainer,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              if (citation.reference.isNotEmpty) ...[
                const SizedBox(width: 4),
                Text(
                  '(${citation.reference})',
                  style: AppTypography.bodySm.copyWith(
                    color: AppColors.secondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              const SizedBox(width: 5),
              Icon(
                Icons.open_in_new,
                size: 12,
                color: hasUrl ? AppColors.secondary : AppColors.outline,
              ),
            ],
          ),
        ),
      ),
    );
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
        return AppColors.secondary;
      case DocumentType.docx:
      case DocumentType.pdf:
        return AppColors.primaryContainer;
    }
  }
}
