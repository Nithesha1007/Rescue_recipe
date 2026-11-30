import 'package:flutter/material.dart';
import '../../../../core/domain/ingredient_emoji.dart';
import '../../../../core/theme/app_theme.dart';
import '../../domain/entities/recipe.dart';

/// Warm pattern painter for DishArt.
class _DishPatternPainter extends CustomPainter {
  final Color patternColor;

  _DishPatternPainter({required this.patternColor});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = patternColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    const double step = 28.0;
    for (double x = 0; x < size.width; x += step) {
      for (double y = 0; y < size.height; y += step) {
        canvas.drawCircle(Offset(x + 14, y + 14), 4, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DishPatternPainter oldDelegate) =>
      oldDelegate.patternColor != patternColor;
}

/// Instant offline vector/emoji illustration for recipes.
class DishArt extends StatelessWidget {
  final Recipe recipe;
  final double height;
  final double? width;
  final BorderRadius? borderRadius;

  const DishArt({
    super.key,
    required this.recipe,
    this.height = 180,
    this.width,
    this.borderRadius,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    // Single dish emoji
    final emoji = _getMainEmoji(recipe);

    return ClipRRect(
      borderRadius: borderRadius ?? BorderRadius.circular(AppRadius.lg),
      child: Container(
        height: height,
        width: width ?? double.infinity,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              scheme.surfaceContainerLow,
              scheme.surfaceContainerHigh,
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            CustomPaint(
              painter: _DishPatternPainter(
                patternColor: scheme.outlineVariant.withValues(alpha: 0.35),
              ),
            ),
            Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      emoji,
                      style: theme.textTheme.displayMedium,
                    ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: scheme.surface.withValues(alpha: 0.85),
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                        border: Border.all(color: context.tokens.hairline),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(_getDishTypeIcon(recipe), size: 14, color: scheme.onSurfaceVariant),
                          const SizedBox(width: 4),
                          Text(
                            recipe.cuisine ?? 'Rescue Dish',
                            style: AppTypography.cardMicro.copyWith(
                              color: scheme.onSurfaceVariant,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _getMainEmoji(Recipe recipe) {
    final title = recipe.title.toLowerCase();
    if (title.contains('curry') || title.contains('dal') || title.contains('sambar')) {
      return '🍛';
    }
    if (title.contains('soup') || title.contains('stew') || title.contains('broth')) {
      return '🍲';
    }
    if (title.contains('fry') || title.contains('scramble') || title.contains('omlet') || title.contains('egg')) {
      return '🍳';
    }
    if (title.contains('rice') || title.contains('biryani') || title.contains('pulao')) {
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
    // Check primary non-pantry ingredient
    for (final ing in recipe.ingredients) {
      if (ing.isPantryStaple) continue;
      final e = IngredientEmoji.forIngredient(ing.name);
      if (e != IngredientEmoji.fallback) {
        return e;
      }
    }
    return '🥘';
  }

  IconData _getDishTypeIcon(Recipe recipe) {
    final title = recipe.title.toLowerCase();
    if (title.contains('soup') || title.contains('curry') || title.contains('dal') || title.contains('stew')) {
      return Icons.soup_kitchen_rounded;
    }
    if (title.contains('fry') || title.contains('scramble') || title.contains('hash') || title.contains('pan')) {
      return Icons.outdoor_grill_rounded;
    }
    if (title.contains('rice') || title.contains('bowl') || title.contains('salad')) {
      return Icons.rice_bowl_rounded;
    }
    return Icons.restaurant_rounded;
  }
}
