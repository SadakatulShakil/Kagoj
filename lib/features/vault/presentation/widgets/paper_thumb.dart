import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../../../core/services/file_storage_service.dart';
import '../../../../database/app_database.dart';
import 'paper_display.dart';

/// The paper's thumbnail, or a document/PDF icon when there is none.
/// Sized by its parent; [cacheWidth] keeps decoded thumbnails small.
class PaperThumb extends StatelessWidget {
  const PaperThumb({super.key, required this.paper, this.cacheWidth = 320});

  final Paper paper;
  final int cacheWidth;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final placeholder = Center(
      child: Icon(
        paper.isPdf ? Icons.picture_as_pdf_rounded : Icons.description_outlined,
        size: 28.r,
        color: primary,
      ),
    );
    final thumb = paper.thumbPath;
    return ColoredBox(
      color: primary.withValues(alpha: 0.08),
      child: thumb == null
          ? placeholder
          : Image.file(
              FileStorageService().file(thumb),
              fit: BoxFit.cover,
              width: double.infinity,
              height: double.infinity,
              cacheWidth: cacheWidth,
              errorBuilder: (_, _, _) => placeholder,
            ),
    );
  }
}
