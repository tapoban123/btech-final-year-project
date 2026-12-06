import 'dart:io';
import 'package:flutter/material.dart';
import 'package:pdfx/pdfx.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';

class PdfPreviewer extends StatefulWidget {
  final String? filePath;
  final String title;
  final int initialPage;

  const PdfPreviewer({
    super.key,
    required this.filePath,
    required this.title,
    this.initialPage = 1,
  });

  @override
  State<PdfPreviewer> createState() => _PdfPreviewerState();
}

class _PdfPreviewerState extends State<PdfPreviewer> {
  PdfController? _pdfController;
  int _pageCount = 0;
  int _currentPage = 1;
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _initPdf();
  }

  @override
  void didUpdateWidget(covariant PdfPreviewer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.filePath != oldWidget.filePath) {
      _pdfController?.dispose();
      _pdfController = null;
      _isLoading = true;
      _errorMessage = null;
      _currentPage = 1;
      _pageCount = 0;
      _initPdf();
    } else if (widget.initialPage != oldWidget.initialPage &&
        _pdfController != null &&
        _pageCount > 0) {
      final targetPage = widget.initialPage.clamp(1, _pageCount);
      _pdfController!.animateToPage(
        targetPage,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
      setState(() => _currentPage = targetPage);
    }
  }

  Future<void> _initPdf() async {
    if (widget.filePath == null || !File(widget.filePath!).existsSync()) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = 'PDF file path not found';
        });
      }
      return;
    }

    try {
      final doc = await PdfDocument.openFile(widget.filePath!);
      if (!mounted) {
        await doc.close();
        return;
      }
      final totalPages = doc.pagesCount;
      final targetPage =
          totalPages > 0 ? widget.initialPage.clamp(1, totalPages) : 1;
      _pdfController = PdfController(
        document: Future.value(doc),
        initialPage: targetPage,
      );
      setState(() {
        _pageCount = totalPages;
        _currentPage = targetPage;
        _isLoading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = 'Failed to load PDF preview';
        });
      }
    }
  }

  @override
  void dispose() {
    _pdfController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Container(
        height: 320,
        alignment: Alignment.center,
        child: const CircularProgressIndicator(
          color: AppColors.primary,
        ),
      );
    }

    if (_errorMessage != null || _pdfController == null) {
      return Container(
        height: 280,
        alignment: Alignment.center,
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: AppColors.surfaceContainerLow,
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Icon(
                Icons.picture_as_pdf_outlined,
                size: 28,
                color: AppColors.outline,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              widget.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.titleSm.copyWith(
                fontWeight: FontWeight.w600,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              _errorMessage ?? 'Unable to display PDF preview',
              textAlign: TextAlign.center,
              style: AppTypography.bodySm.copyWith(
                color: AppColors.outline,
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      color: AppColors.surfaceContainerLowest,
      child: Stack(
        alignment: Alignment.bottomCenter,
        children: [
          PdfView(
            controller: _pdfController!,
            scrollDirection: Axis.vertical,
            onPageChanged: (page) {
              if (mounted) {
                setState(() => _currentPage = page);
              }
            },
          ),
          if (_pageCount > 0)
            Positioned(
              bottom: 16,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.85),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.15),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Text(
                  'Page $_currentPage of $_pageCount',
                  style: AppTypography.labelSm.copyWith(
                    color: AppColors.onPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
