import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';

class TextPreviewer extends StatefulWidget {
  final String? filePath;
  final String title;

  const TextPreviewer({
    super.key,
    required this.filePath,
    required this.title,
  });

  @override
  State<TextPreviewer> createState() => _TextPreviewerState();
}

class _TextPreviewerState extends State<TextPreviewer> {
  String? _content;
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadTextContent();
  }

  @override
  void didUpdateWidget(covariant TextPreviewer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.filePath != widget.filePath) {
      setState(() {
        _loadTextContent();
      });
    }
  }

  void _loadTextContent() {
    final path = widget.filePath;
    if (path == null || path.isEmpty) {
      _content = null;
      _isLoading = false;
      _errorMessage = 'No file path provided for text preview.';
      return;
    }

    try {
      final file = File(path);
      if (!file.existsSync()) {
        _content = null;
        _isLoading = false;
        _errorMessage = 'Transcript file not found on device.';
        return;
      }

      _content = file.readAsStringSync();
      _isLoading = false;
      _errorMessage = null;
    } catch (e) {
      _content = null;
      _isLoading = false;
      _errorMessage = 'Failed to read text file: ${e.toString()}';
    }
  }

  void _copyToClipboard() {
    if (_content == null || _content!.isEmpty) return;
    Clipboard.setData(ClipboardData(text: _content!));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Transcription copied to clipboard'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.primary),
      );
    }

    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.error_outline,
                size: 36,
                color: AppColors.error,
              ),
              const SizedBox(height: 8),
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: AppTypography.bodySm.copyWith(
                  color: AppColors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final text = _content ?? '';
    final wordsCount =
        text.trim().isEmpty ? 0 : text.trim().split(RegExp(r'\s+')).length;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20.0, 16.0, 20.0, 32.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header toolbar: Word count & Copy button
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.outlineVariant),
                ),
                child: Text(
                  '$wordsCount words',
                  style: AppTypography.labelSm.copyWith(
                    color: AppColors.onSurfaceVariant,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              OutlinedButton.icon(
                onPressed: _copyToClipboard,
                icon: const Icon(Icons.copy_rounded, size: 14),
                label: const Text('Copy All'),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                  minimumSize: Size.zero,
                  visualDensity: VisualDensity.compact,
                  foregroundColor: AppColors.primary,
                  side: const BorderSide(color: AppColors.outlineVariant),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Main Transcript Text Area
          Container(
            padding: const EdgeInsets.all(16.0),
            decoration: BoxDecoration(
              color: AppColors.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: AppColors.outlineVariant.withValues(alpha: 0.6),
              ),
            ),
            child: Text(
              text.isEmpty ? '[Empty Transcription]' : text,
              style: AppTypography.bodyMd.copyWith(
                color: AppColors.primary,
                height: 1.6,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
