import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../../core/theme/app_theme_colors.dart';

/// Star toggle for a paper.
class FavoriteButton extends StatelessWidget {
  const FavoriteButton({
    super.key,
    required this.isFavorite,
    required this.onPressed,
    this.size,
  });

  final bool isFavorite;
  final VoidCallback onPressed;
  final double? size;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: (isFavorite ? 'vault.favorite_remove' : 'vault.favorite_add').tr,
      visualDensity: VisualDensity.compact,
      onPressed: onPressed,
      icon: Icon(
        isFavorite ? Icons.star_rounded : Icons.star_outline_rounded,
        size: size ?? 22.r,
        color: isFavorite ? AppColors.accent : null,
      ),
    );
  }
}
