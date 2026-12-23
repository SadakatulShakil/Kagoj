import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../../../core/theme/app_fonts.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/utils/bangla_number.dart';
import '../../../../database/app_database.dart';
import '../../../../database/enums.dart';
import 'ai_status_chip.dart';
import 'failed_actions.dart';
import 'favorite_button.dart';
import 'paper_display.dart';
import 'paper_thumb.dart';

/// List-layout row: thumbnail, title, date · pages, AI state, favourite star.
class PaperListTile extends StatelessWidget {
  const PaperListTile({
    super.key,
    required this.paper,
    required this.onTap,
    required this.onToggleFavorite,
    this.selected = false,
  });

  /// Highlighted: shown in the right pane on wide screens.
  final bool selected;

  final Paper paper;
  final VoidCallback onTap;
  final VoidCallback onToggleFavorite;

  @override
  Widget build(BuildContext context) {
    final secondary = Theme.of(context).brightness == Brightness.dark
        ? AppColors.textSecondaryDark
        : AppColors.textSecondaryLight;
    return Card(
      key: Key('paper_${paper.id}'),
      shape: selected
          ? RoundedRectangleBorder(
              // Same radius as the theme's cards.
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(
                color: Theme.of(context).colorScheme.primary,
                width: 2,
              ),
            )
          : null,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.fromLTRB(10.r, 10.r, 2.r, 10.r),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10.r),
                child: SizedBox(
                  width: 56.r,
                  height: 72.r,
                  child: PaperThumb(paper: paper, cacheWidth: 160),
                ),
              ),
              SizedBox(width: 12.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      paper.displayTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppFonts.style(
                        fontSize: 15.sp,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    SizedBox(height: 2.h),
                    Text(
                      '${BanglaNumber.date(paper.createdAt)} · ${paper.pagesLabel}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppFonts.style(fontSize: 12.sp, color: secondary),
                    ),
                    SizedBox(height: 6.h),
                    AiStatusChip(status: paper.aiStatus),
                    if (paper.aiStatus == AiStatus.failed)
                      Padding(
                        padding: EdgeInsets.only(top: 4.h),
                        child: FailedActions(paperId: paper.id),
                      ),
                  ],
                ),
              ),
              FavoriteButton(
                key: Key('fav_${paper.id}'),
                isFavorite: paper.isFavorite,
                onPressed: onToggleFavorite,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
