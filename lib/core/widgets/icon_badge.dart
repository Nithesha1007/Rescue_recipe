import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Shared orange-tinted icon badge used across settings rows and section headers.
class IconBadge extends StatelessWidget {
  const IconBadge({
    super.key,
    required this.icon,
    this.size = AppSizes.iconBadge,
    this.iconSize = AppSizes.iconBadgeIcon,
    this.radius = AppSizes.iconBadgeRadius,
    this.isCircle = false,
    this.isPremium = false,
    this.color,
    this.backgroundAlpha = AppSizes.iconBadgeBgAlpha,
  });

  final IconData icon;
  final double size;
  final double iconSize;
  final double radius;
  final bool isCircle;
  final bool isPremium;
  final Color? color;
  final double backgroundAlpha;

  @override
  Widget build(BuildContext context) {
    final effectiveColor = color ?? AppColors.orange;

    if (isPremium) {
      final effectiveSize =
          size == AppSizes.iconBadge ? AppSizes.iconBadgePremium : size;
      final effectiveIconSize = iconSize == AppSizes.iconBadgeIcon
          ? AppSizes.iconBadgePremiumIcon
          : iconSize;

      return Container(
        width: effectiveSize,
        height: effectiveSize,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              effectiveColor.withValues(alpha: 0.22),
              AppColors.amber.withValues(alpha: 0.14),
            ],
          ),
          border: Border.all(
            color: effectiveColor.withValues(alpha: 0.28),
            width: 1,
          ),
        ),
        child: Center(
          child: Icon(
            icon,
            size: effectiveIconSize,
            color: effectiveColor,
          ),
        ),
      );
    }

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: effectiveColor.withValues(alpha: backgroundAlpha),
        shape: isCircle ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: isCircle ? null : BorderRadius.circular(radius),
      ),
      child: Center(
        child: Icon(
          icon,
          size: iconSize,
          color: effectiveColor,
        ),
      ),
    );
  }
}
