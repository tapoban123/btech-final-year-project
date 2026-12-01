import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/preview/file_preview_screen.dart';
import '../../../documents/cubits/document_deletion_cubit.dart';
import '../../repository/models/document_item.dart';

class DocumentCard extends StatelessWidget {
  final DocumentItem item;
  final VoidCallback onToggleSelect;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onMoreTap;
  final VoidCallback? onViewTranscriptionTap;
  final bool isSelectionMode;
  final String? badgeText;
  final bool? isDeleting;

  const DocumentCard({
    super.key,
    required this.item,
    required this.onToggleSelect,
    this.isSelectionMode = false,
    this.onTap,
    this.onLongPress,
    this.onMoreTap,
    this.onViewTranscriptionTap,
    this.badgeText,
    this.isDeleting,
  });

  @override
  Widget build(BuildContext context) {
    final deleting = isDeleting ??
        (() {
          try {
            return context.select<DocumentDeletionCubit, bool>(
              (cubit) => cubit.state.isDeleting(item.id),
            );
          } catch (_) {
            return false;
          }
        })();

    return InkWell(
      onTap: deleting
          ? null
          : (isSelectionMode ? onToggleSelect : (onTap ?? onToggleSelect)),
      onLongPress: deleting ? null : onLongPress,
      borderRadius: BorderRadius.circular(8),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 12.0),
        decoration: BoxDecoration(
          color: item.isSelected
              ? AppColors.surfaceContainerLow
              : AppColors.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: item.isSelected && isSelectionMode
                ? AppColors.secondary
                : AppColors.outlineVariant,
            width: 1.0,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                // Selection indicator (only when selection mode is enabled)
                if (isSelectionMode) ...[
                  _buildSelectionCircle(),
                  const SizedBox(width: 12),
                ],

                // Document Type Icon Badge (40x40)
                _buildIconBadge(),
                const SizedBox(width: 12),

                // Title & Metadata
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        item.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.labelLg.copyWith(
                          color: AppColors.primary,
                          fontWeight: item.isSelected
                              ? FontWeight.w600
                              : FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 3),
                      _buildMetadataRow(),
                    ],
                  ),
                ),

                // More Options (Kebab Menu) or In-Progress Deletion Spinner
                if (deleting)
                  const SizedBox(
                    width: 32,
                    height: 32,
                    child: Center(
                      child: SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.0,
                          color: AppColors.error,
                        ),
                      ),
                    ),
                  )
                else
                  IconButton(
                    icon: const Icon(
                      Icons.more_vert,
                      size: 20,
                      color: AppColors.onSurfaceVariant,
                    ),
                    splashRadius: 18,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 32,
                      minHeight: 32,
                    ),
                    onPressed: onMoreTap ?? () {},
                  ),
              ],
            ),
            if (_hasTranscription) ...[
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  key: Key('view_transcription_button_${item.id}'),
                  onPressed: (isSelectionMode || deleting)
                      ? null
                      : (onViewTranscriptionTap ??
                          () => _openTranscriptionPreview(context)),
                  icon: const Icon(
                    Icons.description_outlined,
                    size: 16,
                    color: AppColors.secondary,
                  ),
                  label: Text(
                    'View Transcription',
                    style: AppTypography.labelMd.copyWith(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    backgroundColor: AppColors.audioBg.withValues(alpha: 0.55),
                    side: BorderSide(
                      color: AppColors.secondary.withValues(alpha: 0.28),
                      width: 1.0,
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    minimumSize: const Size(double.infinity, 36),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  bool get _hasTranscription =>
      item.type == DocumentType.audio &&
      ((item.transcriptionUrl != null && item.transcriptionUrl!.isNotEmpty) ||
          (item.transcriptionFilePath != null &&
              item.transcriptionFilePath!.isNotEmpty));

  void _openTranscriptionPreview(BuildContext context) {
    FilePreviewScreen.push(
      context,
      title: '${item.title} (Transcript)',
      type: DocumentType.docx,
      url: item.transcriptionUrl,
      filePath: item.transcriptionFilePath,
    );
  }

  Widget _buildSelectionCircle() {
    if (item.isSelected) {
      return Container(
        width: 20,
        height: 20,
        decoration: BoxDecoration(
          color: AppColors.secondary,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: AppColors.secondary.withValues(alpha: 0.2),
              blurRadius: 4,
              spreadRadius: 1,
            ),
          ],
        ),
        child: const Icon(
          Icons.check,
          color: AppColors.surfaceContainerLowest,
          size: 13,
        ),
      );
    }

    return Container(
      width: 20,
      height: 20,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.surfaceContainerLowest,
        border: Border.all(
          color: AppColors.outlineVariant,
          width: 1.2,
        ),
      ),
    );
  }

  Widget _buildIconBadge() {
    final IconData icon;
    final Color iconColor;
    final Color bgColor;
    final Color borderColor;

    switch (item.type) {
      case DocumentType.pdf:
        icon = Icons.picture_as_pdf_outlined;
        iconColor = AppColors.error;
        bgColor = AppColors.pdfBg;
        borderColor = AppColors.outlineVariant;
        break;
      case DocumentType.image:
        icon = Icons.image_outlined;
        iconColor = AppColors.primary;
        bgColor = AppColors.imageBg;
        borderColor = AppColors.outlineVariant;
        break;
      case DocumentType.audio:
        icon = Icons.graphic_eq;
        iconColor = AppColors.secondary;
        bgColor = AppColors.audioBg;
        borderColor = AppColors.secondary.withValues(alpha: 0.3);
        break;
      case DocumentType.docx:
        icon = Icons.description_outlined;
        iconColor = AppColors.primary;
        bgColor = AppColors.docBg;
        borderColor = AppColors.outlineVariant;
        break;
    }

    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: borderColor, width: 1),
      ),
      alignment: Alignment.center,
      child: Icon(
        icon,
        size: 22,
        color: iconColor,
      ),
    );
  }

  Widget _buildMetadataRow() {
    final isAudio = item.type == DocumentType.audio;

    return Row(
      children: [
        // Size or duration
        Flexible(
          fit: FlexFit.loose,
          child: Text(
            isAudio && item.duration != null ? item.duration! : item.fileSize,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.labelSm.copyWith(
              color: isAudio ? AppColors.secondary : AppColors.outline,
              fontWeight: isAudio ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ),
        const SizedBox(width: 6),
        const Text('•', style: TextStyle(color: AppColors.outline, fontSize: 10)),
        const SizedBox(width: 6),
        Text(
          item.date,
          style: AppTypography.labelSm.copyWith(
            color: AppColors.outline,
          ),
        ),
        if (badgeText != null) ...[
          const SizedBox(width: 6),
          const Text('•', style: TextStyle(color: AppColors.outline, fontSize: 10)),
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
            decoration: BoxDecoration(
              color: AppColors.secondary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(4),
              border: Border.all(
                color: AppColors.secondary.withValues(alpha: 0.3),
                width: 0.8,
              ),
            ),
            child: Text(
              badgeText!,
              style: AppTypography.labelSm.copyWith(
                color: AppColors.secondary,
                fontWeight: FontWeight.w700,
                fontSize: 10,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

