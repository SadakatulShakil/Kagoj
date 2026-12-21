import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:path/path.dart' as p;

import '../../../../core/theme/app_fonts.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/utils/bangla_number.dart';
import '../../models/capture_source.dart';

/// One page in the review grid: preview, page number, remove button.
class PageThumb extends StatelessWidget {
  const PageThumb({
    super.key,
    required this.source,
    required this.pageNumber,
    this.onRemove,
  });

  final CaptureSource source;
  final int pageNumber;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (source.isPdf)
            _PdfPreview(name: p.basename(source.path))
          else
            Image.file(
              File(source.path),
              fit: BoxFit.cover,
              // Decode at thumbnail size: 20 full-res photos would OOM.
              cacheWidth: 400,
              errorBuilder: (_, _, _) => Icon(
                Icons.broken_image_outlined,
                size: 36.r,
                color: theme.dividerColor,
              ),
            ),
          Positioned(
            left: 8.w,
            bottom: 8.h,
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(8.r),
              ),
              child: Text(
                'capture.page_n'.trParams({
                  'n': BanglaNumber.localizeDigits('$pageNumber'),
                }),
                style: AppFonts.style(fontSize: 12.sp, color: Colors.white),
              ),
            ),
          ),
          if (onRemove != null)
            Positioned(
              right: 4.w,
              top: 4.h,
              child: Material(
                color: Colors.black.withValues(alpha: 0.55),
                shape: const CircleBorder(),
                child: IconButton(
                  tooltip: 'capture.remove_page'.tr,
                  visualDensity: VisualDensity.compact,
                  icon: Icon(
                    Icons.close_rounded,
                    color: Colors.white,
                    size: 18.r,
                  ),
                  onPressed: onRemove,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _PdfPreview extends StatelessWidget {
  const _PdfPreview({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.danger.withValues(alpha: 0.06),
      padding: EdgeInsets.all(12.r),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.picture_as_pdf_rounded,
            size: 48.r,
            color: AppColors.danger,
          ),
          SizedBox(height: 8.h),
          Text(
            name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: AppFonts.style(fontSize: 12.sp),
          ),
        ],
      ),
    );
  }
}
