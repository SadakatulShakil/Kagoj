import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../../core/services/file_storage_service.dart';
import '../../../../core/theme/app_fonts.dart';
import '../../../../core/utils/bangla_number.dart';
import '../../../../database/app_database.dart';
import '../../../vault/presentation/widgets/paper_display.dart';
import '../../../vault/presentation/widgets/paper_thumb.dart';

/// The paper's pages as slivers: every stored page image, or the PDF's
/// first-page thumbnail. Tapping one opens the zoomable viewer at it.
class PaperPagesSliver extends StatelessWidget {
  const PaperPagesSliver({
    super.key,
    required this.paper,
    required this.onOpen,
  });

  final Paper paper;

  /// 1-based page to open full screen.
  final void Function(int page) onOpen;

  @override
  Widget build(BuildContext context) {
    if (paper.isPdf) {
      return SliverToBoxAdapter(
        child: _Tappable(
          onTap: () => onOpen(1),
          child: _PdfPreview(paper: paper),
        ),
      );
    }
    final storage = FileStorageService();
    return SliverList.separated(
      itemCount: paper.pageCount,
      separatorBuilder: (_, _) => SizedBox(height: 8.h),
      itemBuilder: (context, i) {
        final page = i + 1;
        return _Tappable(
          onTap: () => onOpen(page),
          child: _Framed(
            label: paper.pageCount > 1
                ? 'paper.page_of'.trParams({
                    'page': BanglaNumber.localizeDigits('$page'),
                    'count': BanglaNumber.localizeDigits('${paper.pageCount}'),
                  })
                : null,
            child: Image.file(
              storage.file(FileStorageService.pageRel(paper.id, page)),
              key: Key('paper_page_$page'),
              fit: BoxFit.fitWidth,
              width: double.infinity,
              cacheWidth: 1080,
              errorBuilder: (_, _, _) => SizedBox(
                height: 200.h,
                child: PaperThumb(paper: paper),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Tappable extends StatelessWidget {
  const _Tappable({required this.onTap, required this.child});

  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: 'viewer.open'.tr,
    child: GestureDetector(onTap: onTap, child: child),
  );
}

class _PdfPreview extends StatelessWidget {
  const _PdfPreview({required this.paper});

  final Paper paper;

  @override
  Widget build(BuildContext context) {
    return _Framed(
      label: 'paper.pdf_label'.trParams({'pages': paper.pagesLabel}),
      child: AspectRatio(
        aspectRatio: 0.75,
        child: PaperThumb(paper: paper, cacheWidth: 800),
      ),
    );
  }
}

class _Framed extends StatelessWidget {
  const _Framed({required this.child, this.label});

  final Widget child;
  final String? label;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(borderRadius: BorderRadius.circular(12.r), child: child),
        if (label != null)
          Padding(
            padding: EdgeInsets.only(top: 4.h, left: 4.w),
            child: Text(label!, style: AppFonts.style(fontSize: 12.sp)),
          ),
      ],
    );
  }
}
