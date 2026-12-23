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

/// Grid-layout card: thumbnail on top (star over it), title, date, AI state.
class PaperGridCard extends StatelessWidget {
  const PaperGridCard({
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

  /// Width ÷ height the grid gives each card.
  static const double aspectRatio = 0.62;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final secondary = theme.brightness == Brightness.dark
        ? AppColors.textSecondaryDark
        : AppColors.textSecondaryLight;
    final failed = paper.aiStatus == AiStatus.failed;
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
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  PaperThumb(paper: paper),
                  Positioned(
                    top: 2.r,
                    right: 2.r,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: theme.cardColor.withValues(alpha: 0.85),
                        shape: BoxShape.circle,
                      ),
                      child: FavoriteButton(
                        key: Key('fav_${paper.id}'),
                        isFavorite: paper.isFavorite,
                        onPressed: onToggleFavorite,
                        size: 20.r,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(8.w, 6.h, 8.w, failed ? 0 : 8.h),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    paper.displayTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppFonts.style(
                      fontSize: 14.sp,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    BanglaNumber.date(paper.createdAt, pattern: 'd MMM y'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppFonts.style(fontSize: 11.sp, color: secondary),
                  ),
                  SizedBox(height: 4.h),
                  Row(
                    children: [
                      Flexible(child: AiStatusChip(status: paper.aiStatus)),
                      if (failed) ...[
                        const Spacer(),
                        FailedActions(paperId: paper.id, compact: true),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
