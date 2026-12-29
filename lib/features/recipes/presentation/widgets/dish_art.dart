import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../domain/entities/recipe.dart';

/// Clean illustrated placeholder shown when no recipe photo is available.
/// Displays a dish icon and the dish name without emojis or plant/raw item photos.
class DishArt extends StatelessWidget {
  final Recipe recipe;
  final double height;
  final double? width;
  final BorderRadius? borderRadius;
  final bool showIllustrationTag;

  const DishArt({
    super.key,
    required this.recipe,
    this.height = 140,
    this.width,
    this.borderRadius,
    this.showIllustrationTag = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return ClipRRect(
      borderRadius: widgetRadius(borderRadius),
      child: Container(
        height: height,
        width: width ?? double.infinity,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              scheme.surfaceContainerLow,
              AppColors.orange.withValues(alpha: 0.10),
            ],
          ),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg,
                vertical: AppSpacing.md,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: AppColors.orange.withValues(alpha: 0.14),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.restaurant_menu_rounded,
                      size: 26,
                      color: AppColors.orangeDark,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    recipe.title,
                    maxLines: 2,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontFamily: AppTypography.headingFont,
                      fontWeight: FontWeight.w700,
                      color: scheme.onSurface,
                      height: 1.2,
                    ),
                  ),
                ],
              ),
            ),
            if (showIllustrationTag)
              Positioned(
                bottom: AppSpacing.xs,
                left: AppSpacing.xs,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: scheme.surface.withValues(alpha: 0.85),
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                  child: Text(
                    'No photo',
                    style: AppTypography.cardMicro.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  BorderRadius widgetRadius(BorderRadius? r) =>
      r ?? BorderRadius.circular(AppRadius.lg);
}
