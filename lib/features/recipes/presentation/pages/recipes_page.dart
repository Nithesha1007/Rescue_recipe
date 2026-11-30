import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:rescue_recipe/core/di/injection.dart';
import 'package:rescue_recipe/core/l10n/l10n_extensions.dart';
import 'package:rescue_recipe/core/theme/app_theme.dart';
import 'package:rescue_recipe/core/widgets/expiry_disclaimer.dart';
import 'package:rescue_recipe/features/cooking/presentation/pages/cooking_page.dart';
import 'package:rescue_recipe/features/recipes/data/datasources/saved_recipe_repository.dart';
import 'package:rescue_recipe/features/recipes/domain/entities/ranked_recipe.dart';
import 'package:rescue_recipe/features/recipes/domain/entities/rescue_tier.dart';
import 'package:rescue_recipe/features/recipes/domain/services/media_resolver.dart';
import 'package:rescue_recipe/features/recipes/presentation/cubit/rescue_suggestions_cubit.dart';
import 'package:rescue_recipe/features/recipes/presentation/cubit/rescue_suggestions_state.dart';
import 'package:rescue_recipe/features/recipes/presentation/pages/recipe_detail_page.dart';
import 'package:rescue_recipe/features/recipes/presentation/pages/rescue_recipe_card.dart';
import 'package:rescue_recipe/features/recipes/presentation/widgets/urgency_strip.dart';

class RecipesPage extends StatefulWidget {
  const RecipesPage({super.key});

  @override
  State<RecipesPage> createState() => _RecipesPageState();
}

class _RecipesPageState extends State<RecipesPage> {
  /// Cache of resolved photo URLs keyed by recipe ID.
  final Map<String, String> _photoUrls = {};

  /// Trigger photo resolution for a recipe; updates state when resolved.
  void _resolveRecipeImage(dynamic recipe) {
    final id = recipe.id as String;
    if (_photoUrls.containsKey(id)) return;

    if (!sl.isRegistered<MediaResolver>()) return;
    final resolver = sl<MediaResolver>();

    resolver
        .resolveRecipeMedia(
          recipeTitle: recipe.title as String,
          imageQuery: recipe.cuisine as String?,
        )
        .then((result) {
      if (result != null && result.url.isNotEmpty && mounted) {
        setState(() => _photoUrls[id] = result.url);
      }
    }).catchError((_) {/* silent – DishArt placeholder will show */});
  }

  void _openDetail(RankedRecipe ranked) {
    HapticFeedback.lightImpact();
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => RecipeDetailPage(rankedRecipe: ranked)),
    );
  }

  void _openCooking(RankedRecipe ranked) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => CookingPage(recipe: ranked.recipe)),
    );
  }

  Widget _buildRescueCard(
    RankedRecipe ranked, {
    String? badgeLabel,
    IconData badgeIcon = Icons.bolt_rounded,
    bool featured = false,
  }) {
    final isSaved = sl.isRegistered<SavedRecipeRepository>()
        ? sl<SavedRecipeRepository>().isSaved(ranked.recipe.id)
        : false;

    return RescueRecipeCard(
      ranked: ranked,
      photoUrl: _photoUrls[ranked.recipe.id],
      badgeLabel: badgeLabel,
      badgeIcon: badgeIcon,
      featured: featured,
      isSaved: isSaved,
      onView: () => _openDetail(ranked),
      onStartCooking: () => _openCooking(ranked),
      onBookmarkTap: () {
        context.read<RescueSuggestionsCubit>().toggleSaveRecipe(ranked.recipe);
        setState(() {});
      },
    );
  }

  Map<String, String> _tierLabels(RescueSuggestionsState state) {
    final l10n = context.l10n;
    final map = <String, String>{};
    void add(RescueTierType type, String label) {
      for (final r in state.tierSections[type] ?? const <RankedRecipe>[]) {
        map[r.recipe.id] = label;
      }
    }

    add(RescueTierType.ideasForLater, l10n.recipesTierIdeasLater);
    add(RescueTierType.usesYourItems, l10n.recipesTierUsesItems);
    add(RescueTierType.almostThere, l10n.recipesTierAlmost);
    add(RescueTierType.cookNow, l10n.recipesTierCookNow);
    return map;
  }

  Widget _buildLoadedView(RescueSuggestionsState state) {
    final cubit = context.read<RescueSuggestionsCubit>();
    final recipes = state.displayRecipes;

    // Kick off image resolution for every visible recipe.
    for (final r in recipes) {
      _resolveRecipeImage(r.recipe);
    }

    final isForYou = state.selectedSegment == 0;
    final hero = isForYou ? state.heroRecipe : null;
    final tierLabels = _tierLabels(state);

    // Hero is shown on top, so don't repeat it in the list.
    final rest = recipes
        .where((r) => hero == null || r.recipe.id != hero.recipe.id)
        .toList();

    return RefreshIndicator(
      onRefresh: () async {
        HapticFeedback.lightImpact();
        await cubit.forceRegenerate();
      },
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (isForYou && state.expiredIngredients.isNotEmpty) ...[
              Container(
                margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: AppColors.critical.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(
                    color: AppColors.critical.withValues(alpha: 0.25),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.info_outline_rounded,
                      size: 16,
                      color: AppColors.critical,
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: Text(
                        '${state.expiredIngredients.length} item(s) are past date in kitchen—check carefully before consumption.',
                        style: context.text.labelSmall
                            ?.copyWith(color: AppColors.critical),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            if (isForYou && state.atRiskIngredients.isNotEmpty) ...[
              UrgencyStrip(
                expiringItems: state.atRiskIngredients,
                activeFocusIngredient: state.activeFocusFilter,
                onTapItem: cubit.toggleFocusIngredient,
              ),
              const SizedBox(height: AppSpacing.md),
            ],

            // Hero card (bigger image + mission badge)
            if (hero != null) ...[
              _buildRescueCard(
                hero,
                badgeLabel: "Today\u2019s rescue mission",
                featured: true,
              ),
              const SizedBox(height: AppSpacing.lg),
            ],

            // All remaining recipes
            for (final r in rest) ...[
              _buildRescueCard(
                r,
                badgeLabel: isForYou ? tierLabels[r.recipe.id] : null,
              ),
              const SizedBox(height: AppSpacing.lg),
            ],

            const ExpiryDisclaimer(),
            const SizedBox(height: AppSpacing.xl),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<RescueSuggestionsCubit, RescueSuggestionsState>(
      builder: (context, state) {
        if (state.isLoading) {
          return const Center(child: CircularProgressIndicator());
        }

        if (state.errorMessage != null && state.displayRecipes.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.cloud_off_rounded, size: 48),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    state.errorMessage!,
                    textAlign: TextAlign.center,
                    style: context.text.bodyMedium,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  FilledButton.icon(
                    onPressed: () =>
                        context.read<RescueSuggestionsCubit>().forceRegenerate(),
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Retry'),
                  ),
                ],
              ),
            ),
          );
        }

        if (state.displayRecipes.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.soup_kitchen_rounded, size: 48),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    'Add ingredients to get recipe ideas.',
                    textAlign: TextAlign.center,
                    style: context.text.bodyMedium,
                  ),
                ],
              ),
            ),
          );
        }

        return _buildLoadedView(state);
      },
    );
  }
}
