import 'dart:io';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import '../../../features/dashboard/repository/models/document_item.dart';
import '../../services/document_cache_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import 'audio_previewer.dart';
import 'image_previewer.dart';
import 'pdf_previewer.dart';
import 'text_previewer.dart';

/// Standalone preview screen displaying documents (PDF, images, audio).
/// Replaces the bottom-sheet modal with a dedicated full-page experience.
class FilePreviewScreen extends StatefulWidget {
  final String title;
  final DocumentType type;
  final String? filePath;
  final String? url;
  final int initialPage;
  final AudioPlayer? player;
  final DocumentCacheService? cacheService;

  const FilePreviewScreen({
    super.key,
    required this.title,
    required this.type,
    this.filePath,
    this.url,
    this.initialPage = 1,
    this.player,
    this.cacheService,
  });

  /// Navigates to the standalone preview screen using [Navigator.push].
  static Future<T?> push<T>(
    BuildContext context, {
    required String title,
    required DocumentType type,
    String? filePath,
    String? url,
    int initialPage = 1,
    AudioPlayer? player,
    DocumentCacheService? cacheService,
  }) {
    return Navigator.of(context).push<T>(
      MaterialPageRoute(
        builder: (_) => FilePreviewScreen(
          title: title,
          type: type,
          filePath: filePath,
          url: url,
          initialPage: initialPage,
          player: player,
          cacheService: cacheService,
        ),
      ),
    );
  }

  /// Backward-compatible alias for [push].
  static Future<T?> show<T>(
    BuildContext context, {
    required String title,
    required DocumentType type,
    String? filePath,
    String? url,
    int initialPage = 1,
    AudioPlayer? player,
    DocumentCacheService? cacheService,
  }) {
    return push<T>(
      context,
      title: title,
      type: type,
      filePath: filePath,
      url: url,
      initialPage: initialPage,
      player: player,
      cacheService: cacheService,
    );
  }

  @override
  State<FilePreviewScreen> createState() => _FilePreviewScreenState();
}

class _FilePreviewScreenState extends State<FilePreviewScreen> {
  String? _resolvedFilePath;
  late bool _isLoading;
  String? _errorMessage;
  double _downloadProgress = 0.0;

  DocumentCacheService get _cacheService =>
      widget.cacheService ?? DocumentCacheService();

  @override
  void initState() {
    super.initState();
    final hasValidLocalFile =
        widget.filePath != null && File(widget.filePath!).existsSync();
    _isLoading = !hasValidLocalFile &&
        (widget.url != null && widget.url!.trim().isNotEmpty);
    if (hasValidLocalFile) {
      _resolvedFilePath = widget.filePath;
    }
    _resolveDocumentFile();
  }

  Future<void> _resolveDocumentFile() async {
    // 1. If valid local file path is already present, use it directly
    if (widget.filePath != null && File(widget.filePath!).existsSync()) {
      if (mounted) {
        setState(() {
          _resolvedFilePath = widget.filePath;
          _isLoading = false;
          _errorMessage = null;
        });
      }
      return;
    }

    // 2. If remote URL is provided, check cache or download with loader
    final url = widget.url;
    if (url != null && url.trim().isNotEmpty) {
      final cacheFilename = (_isTextDocument &&
              !widget.title.toLowerCase().endsWith('.txt'))
          ? '${widget.title}.txt'
          : widget.title;

      final cached =
          await _cacheService.getCachedFilePath(url, filename: cacheFilename);
      if (cached != null) {
        if (mounted) {
          setState(() {
            _resolvedFilePath = cached;
            _isLoading = false;
            _errorMessage = null;
          });
        }
        return;
      }

      // First fetch: show loader while downloading and caching with progress
      if (mounted) {
        setState(() {
          _isLoading = true;
          _downloadProgress = 0.0;
          _errorMessage = null;
        });
      }

      try {
        final downloadedPath = await _cacheService.downloadAndCache(
          url,
          filename: cacheFilename,
          onProgress: (progress, received, total) {
            if (mounted) {
              setState(() {
                _downloadProgress = progress;
              });
            }
          },
        );
        if (mounted) {
          setState(() {
            _resolvedFilePath = downloadedPath;
            _isLoading = false;
            _errorMessage = null;
          });
        }
      } catch (_) {
        if (mounted) {
          setState(() {
            _isLoading = false;
            _errorMessage = 'Failed to load document preview';
          });
        }
      }
      return;
    }

    // 3. Fallback when neither file nor remote URL is provided
    if (mounted) {
      setState(() {
        _resolvedFilePath = widget.filePath;
        _isLoading = false;
        _errorMessage = null;
      });
    }
  }

  bool get _isTextDocument {
    final path = (_resolvedFilePath ?? widget.filePath ?? '').toLowerCase();
    final url = (widget.url ?? '').toLowerCase();
    final title = widget.title.toLowerCase();
    return path.endsWith('.txt') ||
        url.endsWith('.txt') ||
        title.endsWith('.txt') ||
        title.contains('transcript');
  }

  IconData _getIconForType(DocumentType type) {
    if (_isTextDocument) {
      return Icons.description_outlined;
    }
    switch (type) {
      case DocumentType.pdf:
        return Icons.picture_as_pdf_outlined;
      case DocumentType.image:
        return Icons.image_outlined;
      case DocumentType.audio:
        return Icons.audiotrack_outlined;
      case DocumentType.docx:
        return Icons.description_outlined;
    }
  }

  Widget _buildLoader() {
    final hasProgress = _downloadProgress > 0 && _downloadProgress <= 1.0;
    final percentText = '${(_downloadProgress * 100).toInt()}%';
    final isImage = widget.type == DocumentType.image;

    return Center(
      child: SizedBox(
        width: 76,
        height: 76,
        child: Stack(
          alignment: Alignment.center,
          children: [
            SizedBox(
              width: 76,
              height: 76,
              child: CircularProgressIndicator(
                value: hasProgress ? _downloadProgress : null,
                strokeWidth: 3.5,
                strokeCap: StrokeCap.round,
                color: isImage ? Colors.white : AppColors.primary,
                backgroundColor: isImage
                    ? Colors.white24
                    : AppColors.surfaceContainerHigh,
              ),
            ),
            if (hasProgress)
              Text(
                percentText,
                style: AppTypography.titleSm.copyWith(
                  color: isImage ? Colors.white : AppColors.primary,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.5,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorView() {
    final isImage = widget.type == DocumentType.image;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.cloud_off_outlined,
              size: 40,
              color: AppColors.error,
            ),
            const SizedBox(height: 12),
            Text(
              _errorMessage ?? 'Failed to load document preview',
              style: AppTypography.titleSm.copyWith(
                color: isImage ? Colors.white : AppColors.primary,
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: _resolveDocumentFile,
              icon: const Icon(Icons.refresh, size: 16),
              label: const Text('Retry'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPreviewContent() {
    if (_isLoading) {
      return _buildLoader();
    }

    if (_errorMessage != null) {
      return _buildErrorView();
    }

    if (_isTextDocument) {
      return TextPreviewer(
        filePath: _resolvedFilePath,
        title: widget.title,
      );
    }

    switch (widget.type) {
      case DocumentType.image:
        return Center(
          child: ImagePreviewer(
            filePath: _resolvedFilePath,
            title: widget.title,
          ),
        );
      case DocumentType.audio:
        return Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20.0),
            child: AudioPreviewer(
              filePath: _resolvedFilePath,
              title: widget.title,
              player: widget.player,
            ),
          ),
        );
      case DocumentType.pdf:
      case DocumentType.docx:
        return PdfPreviewer(
          filePath: _resolvedFilePath,
          title: widget.title,
          initialPage: widget.initialPage,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isImage = widget.type == DocumentType.image;

    return Scaffold(
      backgroundColor: isImage ? Colors.black : AppColors.surfaceContainerLowest,
      appBar: AppBar(
        backgroundColor:
            isImage ? Colors.black : AppColors.surfaceContainerLowest,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          key: const Key('close_preview_modal_button'),
          icon: Icon(
            Icons.arrow_back,
            color: isImage ? Colors.white : AppColors.primary,
          ),
          tooltip: 'Back',
          onPressed: () => Navigator.of(context).pop(),
        ),
        titleSpacing: 0,
        title: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: isImage
                    ? Colors.white12
                    : AppColors.surfaceContainerLow,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                _getIconForType(widget.type),
                size: 18,
                color: isImage ? Colors.white : AppColors.primary,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                widget.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.titleSm.copyWith(
                  fontWeight: FontWeight.w600,
                  color: isImage ? Colors.white : AppColors.primary,
                ),
              ),
            ),
            const SizedBox(width: 16),
          ],
        ),
      ),
      body: SafeArea(
        child: _buildPreviewContent(),
      ),
    );
  }
}
