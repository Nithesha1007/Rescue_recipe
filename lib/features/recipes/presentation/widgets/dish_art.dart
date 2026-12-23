import 'package:flutter/material.dart';
import '../../../../core/domain/ingredient_emoji.dart';
import '../../../../core/theme/app_theme.dart';
import '../../domain/entities/recipe.dart';

/// Premium cuisine-tinted DishArt placeholder for recipes without a verified photo.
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
    this.showIllustrationTag = true,
  });

  @override
  Widget build(BuildContext context) {
    final emoji = _getMainEmoji(recipe);
    final tint = _cuisineTint(recipe.cuisine);
    final scheme = Theme.of(context).colorScheme;

    return ClipRRect(
      borderRadius: borderRadius ?? BorderRadius.circular(AppRadius.lg),
      child: Container(
        height: height,
        width: width ?? double.infinity,
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: Alignment.center,
            radius: 0.95,
            colors: [
              tint.withValues(alpha: 0.25),
              scheme.surfaceContainerHigh,
            ],
          ),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Positioned(
              top: 22,
              left: 28,
              child: _ArtDot(size: 14, color: tint.withValues(alpha: 0.16)),
            ),
            Positioned(
              top: 38,
              right: 34,
              child: _ArtDot(size: 10, color: tint.withValues(alpha: 0.18)),
            ),
            Positioned(
              bottom: 30,
              left: 52,
              child: _ArtDot(size: 8, color: tint.withValues(alpha: 0.14)),
            ),
            Positioned(
              bottom: 24,
              right: 44,
              child: _ArtDot(size: 16, color: tint.withValues(alpha: 0.14)),
            ),
            Center(
              child: Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                  color: scheme.surface.withValues(alpha: 0.80),
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: Text(
                    emoji,
                    style: AppTypography.heroEmoji,
                  ),
                ),
              ),
            ),
            if (showIllustrationTag)
              Positioned(
                right: AppSpacing.md,
                top: AppSpacing.md,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: scheme.surface.withValues(alpha: 0.85),
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                    border: Border.all(color: context.tokens.hairline),
                  ),
                  child: Text(
                    'Illustration',
                    maxLines: 1,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Color _cuisineTint(String? cuisine) {
    final c = cuisine?.toLowerCase() ?? '';
    if (c.contains('south')) return AppColors.amber;
    if (c.contains('north')) return AppColors.orangeDark;
    if (c.contains('chinese')) return AppColors.orange;
    if (c.contains('continental')) return AppColors.low;
    return AppColors.orange;
  }

  String _getMainEmoji(Recipe recipe) {
    final title = recipe.title.toLowerCase();
    if (title.contains('curry') || title.contains('dal') || title.contains('sambar') || title.contains('rasam')) {
      return '🍛';
    }
    if (title.contains('soup') || title.contains('stew') || title.contains('broth')) {
      return '🍲';
    }
    if (title.contains('fry') || title.contains('scramble') || title.contains('omlet') || title.contains('egg')) {
      return '🍳';
    }
    if (title.contains('rice') || title.contains('biryani') || title.contains('pulao') || title.contains('upma')) {
      return '🍚';
    }
    if (title.contains('salad') || title.contains('bowl')) {
      return '🥗';
    }
    if (title.contains('pasta') || title.contains('noodle')) {
      return '🍝';
    }
    if (title.contains('sandwich') || title.contains('toast')) {
      return '🥪';
    }
    for (final ing in recipe.ingredients) {
      if (ing.isPantryStaple) continue;
      final e = IngredientEmoji.forIngredient(ing.name);
      if (e != IngredientEmoji.fallback) {
        return e;
      }
    }
    return '🥘';
  }
}

class _ArtDot extends StatelessWidget {
  const _ArtDot({required this.size, required this.color});
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}
