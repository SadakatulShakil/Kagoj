import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:pdfx/pdfx.dart';

import '../../../../core/error/app_exception.dart';
import '../../../../core/services/file_storage_service.dart';
import '../../../../core/theme/app_fonts.dart';
import '../../../../core/utils/bangla_number.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../../database/app_database.dart';
import '../../../vault/presentation/widgets/paper_display.dart';

/// Arguments of [AppRoutes.pageViewer].
class PageViewerArgs {
  const PageViewerArgs({required this.paper, this.initialPage = 1});

  final Paper paper;

  /// 1-based.
  final int initialPage;
}

/// Full-screen pages with pinch / double-tap zoom. Images swipe sideways;
/// PDFs scroll through every page (pdfx).
class PageViewerPage extends StatelessWidget {
  const PageViewerPage({super.key, this.args});

  /// Defaults to `Get.arguments`.
  final PageViewerArgs? args;

  @override
  Widget build(BuildContext context) {
    final a =
        args ??
        switch (Get.arguments) {
          final PageViewerArgs v => v,
          _ => null,
        };
    return Theme(
      data: ThemeData.dark(useMaterial3: true),
      child: Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black,
          foregroundColor: Colors.white,
          title: Text(
            a?.paper.displayTitle ?? '',
            style: AppFonts.style(fontSize: 16.sp, color: Colors.white),
          ),
        ),
        body: a == null
            ? const EmptyView(
                icon: Icons.description_outlined,
                titleKey: 'paper.not_found',
                messageKey: null,
              )
            : a.paper.isPdf
            ? _PdfPages(args: a)
            : _ImagePages(args: a),
      ),
    );
  }
}

class _ImagePages extends StatefulWidget {
  const _ImagePages({required this.args});

  final PageViewerArgs args;

  @override
  State<_ImagePages> createState() => _ImagePagesState();
}

class _ImagePagesState extends State<_ImagePages> {
  late final PageController _pages;
  late int _current;

  /// Page swiping is off while zoomed in, so panning doesn't change page.
  bool _zoomed = false;

  Paper get _paper => widget.args.paper;

  @override
  void initState() {
    super.initState();
    _current = widget.args.initialPage.clamp(1, _paper.pageCount);
    _pages = PageController(initialPage: _current - 1);
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final storage = FileStorageService();
    return Stack(
      children: [
        PageView.builder(
          key: const Key('viewer_pages'),
          controller: _pages,
          physics: _zoomed
              ? const NeverScrollableScrollPhysics()
              : const PageScrollPhysics(),
          itemCount: _paper.pageCount,
          onPageChanged: (i) => setState(() => _current = i + 1),
          itemBuilder: (_, i) => _ZoomableImage(
            key: Key('viewer_page_${i + 1}'),
            file: storage.file(FileStorageService.pageRel(_paper.id, i + 1)),
            onZoomChanged: (z) {
              if (z != _zoomed) setState(() => _zoomed = z);
            },
          ),
        ),
        if (_paper.pageCount > 1)
          Positioned(
            bottom: 16.h,
            left: 0,
            right: 0,
            child: Center(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(16.r),
                ),
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: 12.w,
                    vertical: 4.h,
                  ),
                  child: Text(
                    'paper.page_of'.trParams({
                      'page': BanglaNumber.localizeDigits('$_current'),
                      'count': BanglaNumber.localizeDigits(
                        '${_paper.pageCount}',
                      ),
                    }),
                    key: const Key('viewer_counter'),
                    style: AppFonts.style(fontSize: 13.sp, color: Colors.white),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _ZoomableImage extends StatefulWidget {
  const _ZoomableImage({
    super.key,
    required this.file,
    required this.onZoomChanged,
  });

  final File file;
  final ValueChanged<bool> onZoomChanged;

  @override
  State<_ZoomableImage> createState() => _ZoomableImageState();
}

class _ZoomableImageState extends State<_ZoomableImage> {
  static const _doubleTapScale = 2.5;

  final _transform = TransformationController();
  TapDownDetails? _tap;

  @override
  void initState() {
    super.initState();
    _transform.addListener(
      () => widget.onZoomChanged(_transform.value.getMaxScaleOnAxis() > 1.01),
    );
  }

  @override
  void dispose() {
    _transform.dispose();
    super.dispose();
  }

  void _toggleZoom() {
    if (_transform.value.getMaxScaleOnAxis() > 1.01) {
      _transform.value = Matrix4.identity();
      return;
    }
    final p = _tap?.localPosition ?? Offset.zero;
    // Zoom around the tapped point.
    _transform.value = Matrix4.identity()
      ..translateByDouble(
        -p.dx * (_doubleTapScale - 1),
        -p.dy * (_doubleTapScale - 1),
        0,
        1,
      )
      ..scaleByDouble(_doubleTapScale, _doubleTapScale, 1, 1);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onDoubleTapDown: (d) => _tap = d,
      onDoubleTap: _toggleZoom,
      child: InteractiveViewer(
        transformationController: _transform,
        minScale: 1,
        maxScale: 6,
        child: Center(
          child: Image.file(
            widget.file,
            fit: BoxFit.contain,
            errorBuilder: (_, _, _) => Icon(
              Icons.broken_image_outlined,
              size: 48.r,
              color: Colors.white54,
            ),
          ),
        ),
      ),
    );
  }
}

class _PdfPages extends StatefulWidget {
  const _PdfPages({required this.args});

  final PageViewerArgs args;

  @override
  State<_PdfPages> createState() => _PdfPagesState();
}

class _PdfPagesState extends State<_PdfPages> {
  late final PdfControllerPinch _controller;

  @override
  void initState() {
    super.initState();
    final paper = widget.args.paper;
    _controller = PdfControllerPinch(
      document: PdfDocument.openFile(
        FileStorageService().absolute(paper.filePath),
      ),
      initialPage: widget.args.initialPage,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PdfViewPinch(
      controller: _controller,
      onDocumentError: (_) {},
      builders: PdfViewPinchBuilders<DefaultBuilderOptions>(
        options: const DefaultBuilderOptions(),
        errorBuilder: (_, _) => const ErrorView(error: StorageException()),
      ),
    );
  }
}
