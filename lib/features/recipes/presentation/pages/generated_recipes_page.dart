import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/recipe_card.dart';
import '../../domain/entities/ranked_recipe.dart';
import 'recipe_detail_page.dart';

class GeneratedRecipesPage extends StatelessWidget {
  const GeneratedRecipesPage({
    super.key,
    required this.recipes,
    required this.selectedIngredients,
    required this.mealType,
    required this.maxMinutes,
    required this.onChangeFilters,
  });

  final List<RankedRecipe> recipes;
  final List<String> selectedIngredients;
  final String mealType;
  final int maxMinutes;
  final VoidCallback onChangeFilters;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Generated Recipes'),
        actions: [
          TextButton.icon(
            onPressed: () {
              Navigator.pop(context);
              onChangeFilters();
            },
            icon: const Icon(Icons.tune_rounded, size: 18),
            label: const Text('Change filters'),
          ),
        ],
      ),
      body: SafeArea(
        child: recipes.isEmpty
            ? Center(
                child: EmptyState(
                  icon: Icons.soup_kitchen_outlined,
                  title: 'No recipes generated',
                  message: 'Try broadening your selected ingredients or expanding the cooking time limit.',
                  actionLabel: 'Adjust selection',
                  onAction: () {
                    Navigator.pop(context);
                    onChangeFilters();
                  },
                ),
              )
            : ListView(
                padding: const EdgeInsets.all(AppSpacing.md),
                children: [
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: AppColors.orange.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      border: Border.all(color: AppColors.orange.withValues(alpha: 0.2)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.auto_awesome_rounded, color: AppColors.orange, size: 20),
                            const SizedBox(width: AppSpacing.xs),
                            Text(
                              'Targeted Meal: $mealType • Max ${maxMinutes}m',
                              style: text.labelMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                                color: AppColors.orange,
                              ),
                            ),
                          ],
                        ),
                        if (selectedIngredients.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(
                            'Prioritizing: ${selectedIngredients.join(", ")}',
                            style: text.bodySmall?.copyWith(color: AppColors.inkSoft),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),

                  ...recipes.map((r) {
                    final haveCount = r.recipe.ingredients.length - r.missingIngredients.length;
                    final totalCount = r.recipe.ingredients.length;

                    return Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.md),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          RecipeCard(
                            title: r.recipe.title,
                            reason: r.reason,
                            minutes: r.recipe.minutes,
                            badges: [
                              'Have $haveCount of $totalCount',
                              ...r.badges.map((b) => b.label),
                            ],
                            substitution: r.recipe.substitutions.isNotEmpty
                                ? 'Substitute with ${r.recipe.substitutions.first.substitute}'
                                : null,
                            featured: false,
                            recipe: r.recipe,
                            onTap: () {
                              HapticFeedback.lightImpact();
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => RecipeDetailPage(rankedRecipe: r),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
      ),
    );
  }
}
