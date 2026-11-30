import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/responsive_builder.dart';
import '../../data/datasources/saved_recipe_repository.dart';
import '../../domain/entities/ranked_recipe.dart';
import '../../domain/services/media_resolver.dart';
import '../cubit/rescue_suggestions_cubit.dart';
import '../widgets/recipe_image.dart';
import 'recipe_detail_page.dart';

class GeneratedRecipesPage extends StatefulWidget {
  const GeneratedRecipesPage({
    super.key,
    required this.recipes,
    required this.selectedIngredients,
    required this.mealType,
    required this.maxMinutes,
    required this.onChangeFilters,
    this.difficulty = 'Any',
    this.servings = 2,
    this.fallbackReason,
  });

  final List<RankedRecipe> recipes;
  final List<String> selectedIngredients;
  final String mealType;
  final int maxMinutes;
  final String difficulty;
  final int servings;
  final String? fallbackReason;
  final VoidCallback onChangeFilters;

  @override
  State<GeneratedRecipesPage> createState() => _GeneratedRecipesPageState();
}

class _GeneratedRecipesPageState extends State<GeneratedRecipesPage> {
  final Map<String, String> _photoUrls = {};

  @override
  void initState() {
    super.initState();
    _resolveAllPhotos();
  }

  Future<void> _resolveAllPhotos() async {
    if (!sl.isRegistered<MediaResolver>()) return;
    final resolver = sl<MediaResolver>();
    for (final r in widget.recipes) {
      final res = await resolver.resolveRecipeMedia(
        recipeTitle: r.recipe.title,
        imageQuery: r.recipe.imageQuery,
        cuisine: r.recipe.cuisine,
      );
      if (mounted && res != null && res.url.isNotEmpty) {
        setState(() => _photoUrls[r.recipe.id] = res.url);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final tokens = context.tokens;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Recipe ideas',
          maxLines: 1,
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.tune_rounded),
            tooltip: 'Change filters',
            onPressed: () {
              Navigator.pop(context);
              widget.onChangeFilters();
            },
          ),
        ],
      ),
      body: SafeArea(
        child: widget.recipes.isEmpty
            ? Center(
                child: EmptyState(
                  icon: Icons.soup_kitchen_outlined,
                  title: 'No recipes generated',
                  message: 'Try broadening your selected ingredients or expanding the time limit.',
                  actionLabel: 'Change filters',
                  onAction: () {
                    Navigator.pop(context);
                    widget.onChangeFilters();
                  },
                ),
              )
            : ResponsiveBuilder(
                builder: (context, size, _) {
                  final isTwoCol = !size.isCompact;
                  return ListView(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    children: [
                      // 7. Summary line as slim chip row
                      Wrap(
                        spacing: AppSpacing.xs,
                        runSpacing: AppSpacing.xs,
                        children: [
                          _SummaryChip(icon: Icons.restaurant_rounded, label: widget.mealType),
                          _SummaryChip(icon: Icons.timer_outlined, label: '${widget.maxMinutes} min'),
                          _SummaryChip(
                            icon: Icons.kitchen_rounded,
                            label: '${widget.selectedIngredients.length} items',
                          ),
                          if (widget.fallbackReason != null)
                            _SummaryChip(
                              icon: Icons.info_outline_rounded,
                              label: widget.fallbackReason!,
                            ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.md),
                      if (!isTwoCol)
                        for (final r in widget.recipes) ...[
                          _GeneratedRecipeCard(
                            ranked: r,
                            photoUrl: _photoUrls[r.recipe.id],
                            tokens: tokens,
                            text: text,
                            onChanged: () => setState(() {}),
                          ),
                          const SizedBox(height: AppSpacing.md),
                        ]
                      else
                        for (int i = 0; i < widget.recipes.length; i += 2) ...[
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: _GeneratedRecipeCard(
                                  ranked: widget.recipes[i],
                                  photoUrl: _photoUrls[widget.recipes[i].recipe.id],
                                  tokens: tokens,
                                  text: text,
                                  onChanged: () => setState(() {}),
                                ),
                              ),
                              const SizedBox(width: AppSpacing.md),
                              Expanded(
                                child: i + 1 < widget.recipes.length
                                    ? _GeneratedRecipeCard(
                                        ranked: widget.recipes[i + 1],
                                        photoUrl: _photoUrls[widget.recipes[i + 1].recipe.id],
                                        tokens: tokens,
                                        text: text,
                                        onChanged: () => setState(() {}),
                                      )
                                    : const SizedBox.shrink(),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.md),
                        ],
                    ],
                  );
                },
              ),
      ),
    );
  }
}

class _SummaryChip extends StatelessWidget {
  const _SummaryChip({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 4),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: context.tokens.hairline),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: AppColors.orange),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w600),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

class _GeneratedRecipeCard extends StatelessWidget {
  const _GeneratedRecipeCard({
    required this.ranked,
    required this.photoUrl,
    required this.tokens,
    required this.text,
    required this.onChanged,
  });

  final RankedRecipe ranked;
  final String? photoUrl;
  final AppTokens tokens;
  final TextTheme text;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final recipe = ranked.recipe;
    final totalCount = recipe.ingredients.length;
    final haveCount = (totalCount - ranked.missingIngredients.length).clamp(0, totalCount);
    final isSaved = sl.isRegistered<SavedRecipeRepository>()
        ? sl<SavedRecipeRepository>().isSaved(recipe.id)
        : false;

    return AppCard(
      padding: EdgeInsets.zero,
      onTap: () {
        HapticFeedback.lightImpact();
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => RecipeDetailPage(rankedRecipe: ranked),
          ),
        );
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 160),
            child: Stack(
              children: [
                RecipeImage(
                  recipe: recipe,
                  photoUrl: photoUrl,
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(AppRadius.lg),
                    topRight: Radius.circular(AppRadius.lg),
                  ),
                ),
                Positioned(
                  top: AppSpacing.xs,
                  right: AppSpacing.xs,
                  child: IconButton.filledTonal(
                    icon: Icon(
                      isSaved ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                      color: isSaved ? AppColors.critical : AppColors.inkSoft,
                      size: 18,
                    ),
                    onPressed: () {
                      if (sl.isRegistered<RescueSuggestionsCubit>()) {
                        sl<RescueSuggestionsCubit>().toggleSaveRecipe(recipe);
                      }
                      onChanged();
                    },
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  recipe.title,
                  style: text.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: [
                    _MetaPill(icon: Icons.timer_outlined, label: '${recipe.minutes} min'),
                    _MetaPill(icon: Icons.speed_rounded, label: recipe.difficulty),
                    _MetaPill(
                      icon: Icons.check_circle_outline_rounded,
                      label: 'Have $haveCount of $totalCount',
                      color: AppColors.low,
                    ),
                    for (final m in ranked.missingIngredients.take(2))
                      _MetaPill(
                        icon: Icons.add_shopping_cart_rounded,
                        label: m.name,
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MetaPill extends StatelessWidget {
  const _MetaPill({required this.icon, required this.label, this.color});
  final IconData icon;
  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? Theme.of(context).colorScheme.onSurfaceVariant;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: c),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(color: c),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
