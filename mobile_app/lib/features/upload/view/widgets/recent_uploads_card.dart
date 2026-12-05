import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/app_formatters.dart';
import '../../../../core/widgets/preview/file_preview_screen.dart';
import '../../../dashboard/repository/models/document_item.dart';
import '../../repository/models/upload_item.dart';

class RecentUploadsCard extends StatelessWidget {
  final List<UploadItem> uploads;
  final ValueChanged<String>? onRemoveItem;
  final ValueChanged<UploadItem>? onPreviewItem;
  final bool isExpanded;

  const RecentUploadsCard({
    super.key,
    required this.uploads,
    this.onRemoveItem,
    this.onPreviewItem,
    this.isExpanded = false,
  });

  @override
  Widget build(BuildContext context) {
    final listWidget = Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: AppColors.outlineVariant,
          width: 1.0,
        ),
      ),
      child: uploads.isEmpty
          ? Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  vertical: 16.0,
                  horizontal: 16.0,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.cloud_upload_outlined,
                      size: 28,
                      color: AppColors.outline.withValues(alpha: 0.5),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'No uploads yet',
                      style: AppTypography.bodySm.copyWith(
                        color: AppColors.outline,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Upload docs, images, or audio to stage them here',
                      textAlign: TextAlign.center,
                      style: AppTypography.labelSm.copyWith(
                        color: AppColors.outline.withValues(alpha: 0.7),
                      ),
                    ),
                  ],
                ),
              ),
            )
          : ListView.separated(
              shrinkWrap: !isExpanded,
              physics: isExpanded
                  ? const AlwaysScrollableScrollPhysics(
                      parent: BouncingScrollPhysics(),
                    )
                  : const NeverScrollableScrollPhysics(),
              itemCount: uploads.length,
              separatorBuilder: (context, index) => const Divider(
                height: 1,
                color: AppColors.outlineVariant,
              ),
              itemBuilder: (context, index) {
                final item = uploads[index];
                return _buildUploadRow(context, item);
              },
            ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Header (never scrolls)
        Row(
          children: [
            Text(
              'Recent Uploads',
              style: AppTypography.titleSm.copyWith(
                fontWeight: FontWeight.w700,
                color: AppColors.primary,
              ),
            ),
            if (uploads.isNotEmpty) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: AppColors.outlineVariant,
                    width: 1,
                  ),
                ),
                child: Text(
                  '${uploads.length} selected',
                  style: AppTypography.labelSm.copyWith(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 10),

        // List Container or Empty State (only this scrolls if isExpanded is true)
        if (isExpanded)
          Expanded(child: listWidget)
        else
          listWidget,
      ],
    );
  }

  Widget _buildUploadRow(BuildContext context, UploadItem item) {
    final sizeLabel = _resolveSizeLabel(item);
    final hasTranscription = item.transcriptionFilePath != null &&
        item.transcriptionFilePath!.isNotEmpty;
    final showTranscriptionButton =
        item.type == DocumentType.audio &&
            (item.isTranscribing || hasTranscription);

    return InkWell(
      key: Key('upload_item_${item.id}'),
      onTap: onPreviewItem != null ? () => onPreviewItem!(item) : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 12.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Row(
                    children: [
                      // Document Type Icon Badge (40x40 matching DocumentCard)
                      _buildIconBadge(item.type),
                      const SizedBox(width: 12),

                      // Name & Optional File Size (no status/progress texts)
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
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            if (sizeLabel.isNotEmpty) ...[
                              const SizedBox(height: 3),
                              Text(
                                sizeLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.labelSm.copyWith(
                                  color: item.type == DocumentType.audio
                                      ? AppColors.secondary
                                      : AppColors.outline,
                                  fontWeight: item.type == DocumentType.audio
                                      ? FontWeight.w600
                                      : FontWeight.w400,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),

                // Upload Status & Delete Action (transcription spinner lives in bottom button)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (!item.isTranscribing) _buildStatusIndicator(item),
                    if (onRemoveItem != null &&
                        item.status != UploadProcessingStatus.processing &&
                        !item.isTranscribing) ...[
                      if (item.status != UploadProcessingStatus.queued)
                        const SizedBox(width: 6),
                      IconButton(
                        key: Key('delete_upload_${item.id}'),
                        icon: const Icon(
                          Icons.close,
                          size: 18,
                          color: AppColors.outline,
                        ),
                        tooltip: 'Remove file',
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(
                          minWidth: 28,
                          minHeight: 28,
                        ),
                        onPressed: () => onRemoveItem!(item.id),
                      ),
                    ],
                  ],
                ),
              ],
            ),
            if (showTranscriptionButton) ...[
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  key: Key('transcription_button_${item.id}'),
                  onPressed: item.isTranscribing
                      ? null
                      : () {
                          FilePreviewScreen.push(
                            context,
                            title: '${item.title} (Transcript)',
                            type: DocumentType.docx,
                            filePath: item.transcriptionFilePath,
                          );
                        },
                  style: OutlinedButton.styleFrom(
                    backgroundColor: AppColors.audioBg.withValues(alpha: 0.55),
                    disabledBackgroundColor:
                        AppColors.audioBg.withValues(alpha: 0.45),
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
                  child: item.isTranscribing
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.0,
                            color: AppColors.secondary,
                          ),
                        )
                      : Row(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(
                              Icons.description_outlined,
                              size: 16,
                              color: AppColors.secondary,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'View Transcription',
                              style: AppTypography.labelMd.copyWith(
                                color: AppColors.primary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _resolveSizeLabel(UploadItem item) {
    if (item.fileSize != null && item.fileSize! > 0) {
      return AppFormatters.formatBytes(item.fileSize!);
    }
    final raw = item.stageDescription.trim();
    if (raw.isEmpty) return '';
    final lower = raw.toLowerCase();
    if (lower.contains('transcrib') ||
        lower.contains('upload') ||
        lower.contains('process') ||
        lower.contains('failed') ||
        lower.contains('ready')) {
      return '';
    }
    return raw;
  }

  Widget _buildIconBadge(DocumentType type) {
    final IconData icon;
    final Color iconColor;
    final Color bgColor;
    final Color borderColor;

    switch (type) {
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

  Widget _buildStatusIndicator(UploadItem item) {
    switch (item.status) {
      case UploadProcessingStatus.queued:
        return const SizedBox.shrink();
      case UploadProcessingStatus.processing:
        return SizedBox(
          width: 18,
          height: 18,
          child: CircularProgressIndicator(
            value: (item.progress != null &&
                    item.progress! > 0.0 &&
                    item.progress! < 1.0)
                ? item.progress
                : null,
            strokeWidth: 2,
            color: AppColors.primary,
          ),
        );
      case UploadProcessingStatus.completed:
        return const Icon(
          Icons.check_circle,
          size: 20,
          color: AppColors.secondary,
        );
      case UploadProcessingStatus.failed:
        return const Icon(
          Icons.error_outline,
          size: 20,
          color: AppColors.error,
        );
    }
  }
}
