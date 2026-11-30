import 'package:flutter/material.dart';
import '../../../../core/domain/ingredient_emoji.dart';
import '../../../../core/theme/app_theme.dart';
import '../../domain/entities/recipe.dart';

/// Instant offline neutral placeholder for recipes with one dish emoji.
class DishArt extends StatelessWidget {
  final Recipe recipe;
  final double height;
  final double? width;
  final BorderRadius? borderRadius;

  const DishArt({
    super.key,
    required this.recipe,
    this.height = 140,
    this.width,
    this.borderRadius,
  });

  @override
  Widget build(BuildContext context) {
    // Single dish emoji
    final emoji = _getMainEmoji(recipe);

    return ClipRRect(
      borderRadius: borderRadius ?? BorderRadius.circular(AppRadius.lg),
      child: Container(
        height: height,
        width: width ?? double.infinity,
        color: AppColors.cream,
        child: Center(
          child: Text(
            emoji,
            style: AppTypography.placeholderEmoji,
          ),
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
}
