import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/l10n/l10n_extensions.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/expiry_disclaimer.dart';
import '../../../cooking/presentation/pages/cooking_page.dart';
import '../../../settings/presentation/cubit/settings_cubit.dart';
import '../../data/datasources/saved_recipe_repository.dart';
import '../../domain/entities/ranked_recipe.dart';
import '../cubit/rescue_suggestions_cubit.dart';
import '../cubit/rescue_suggestions_state.dart';
import '../widgets/ai_generate_sheet.dart';
import '../widgets/recipe_filter_bottom_sheet.dart';
import '../widgets/recipe_photos.dart';
import '../widgets/urgency_strip.dart';
import 'recipe_detail_page.dart';
import 'rescue_recipe_card.dart';

class RecipesPage extends StatefulWidget {
  const RecipesPage({super.key});

  @override
  State<RecipesPage> createState() => _RecipesPageState();
}

class _RecipesPageState extends State<RecipesPage> {
  /// Cache of resolved photo URLs and credits keyed by recipe ID.
  final Map<String, String> _photoUrls = {};
  final Map<String, String?> _photoCredits = {};

  // Track in-flight requests to avoid redundant calls.
  final Set<String> _resolving = {};
  bool _prefetchedTop = false;

  /// Resolves the photo URL for a recipe via [RecipePhotoLoader].
  /// AI fallback is restricted to the hero recipe and first 3 cards ([allowAi]).
  void _resolveRecipeImage(RankedRecipe ranked, {bool allowAi = false}) {
    final recipe = ranked.recipe;
    final id = recipe.id;
    if (_photoUrls.containsKey(id) || _resolving.contains(id)) return;

    if (recipe.imageUrl != null && recipe.imageUrl!.isNotEmpty) {
      _photoUrls[id] = recipe.imageUrl!;
      return;
    }

    _resolving.add(id);
    final settingAllowsAi = sl.isRegistered<SettingsCubit>()
        ? sl<SettingsCubit>().state.preferences.allowAiIllustration
        : true;
    RecipePhotoLoader.load(
      recipe,
      allowAiIllustration: allowAi && settingAllowsAi,
    ).then((photo) {
      _resolving.remove(id);
      if (photo != null && photo.url.isNotEmpty && mounted) {
        setState(() {
          _photoUrls[id] = photo.url;
          _photoCredits[id] = photo.credit;
        });
      }
    }).catchError((_) {
      _resolving.remove(id);
    });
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

  void _openFilterSheet(BuildContext context) {
    final cubit = context.read<RescueSuggestionsCubit>();
    final state = cubit.state;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => RecipeFilterBottomSheet(
        initialTime: state.activeTimeFilter,
        initialDiet: state.dietPreference,
        initialCuisine: state.cuisinePreference,
        initialExclude: state.activeExcludeFilter,
        onApply: ({maxMinutes, diet, cuisine, excludeIngredient, reset = false}) {
          if (reset) {
            cubit.resetFilters();
          } else {
            cubit.applyFilter(
              maxMinutes: maxMinutes,
              diet: diet,
              cuisine: cuisine,
              excludeIngredient: excludeIngredient,
            );
          }
        },
      ),
    );
  }

  int _countActiveFilters(RescueSuggestionsState state) {
    int count = 0;
    if (state.activeTimeFilter != null) count++;
    if (state.activeFocusFilter != null && state.activeFocusFilter!.isNotEmpty) count++;
    if (state.activeExcludeFilter != null && state.activeExcludeFilter!.isNotEmpty) count++;
    return count;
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

    final resolvedUrl = _photoUrls[ranked.recipe.id] ?? ranked.recipe.imageUrl;

    return RescueRecipeCard(
      ranked: ranked,
      photoUrl: resolvedUrl,
      photoCredit: _photoCredits[ranked.recipe.id],
      isLoadingPhoto: resolvedUrl == null && _resolving.contains(ranked.recipe.id),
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

  Widget _buildSegmentTabs(BuildContext context, RescueSuggestionsState state) {
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.xs),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              onTap: () => context.read<RescueSuggestionsCubit>().switchSegment(0),
              borderRadius: BorderRadius.circular(AppRadius.md),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                      color: state.selectedSegment == 0 ? AppColors.orange : Colors.transparent,
                      width: 2.5,
                    ),
                  ),
                ),
                child: Center(
                  child: Text(
                    l10n.recipesSegmentForYou,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.titleSmall?.copyWith(
                      fontWeight: state.selectedSegment == 0 ? FontWeight.bold : FontWeight.normal,
                      color: state.selectedSegment == 0 ? AppColors.orange : AppColors.inkSoft,
                    ),
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: InkWell(
              onTap: () => context.read<RescueSuggestionsCubit>().switchSegment(1),
              borderRadius: BorderRadius.circular(AppRadius.md),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                      color: state.selectedSegment == 1 ? AppColors.orange : Colors.transparent,
                      width: 2.5,
                    ),
                  ),
                ),
                child: Center(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        state.selectedSegment == 1 ? Icons.bookmark_rounded : Icons.bookmark_outline_rounded,
                        size: 16,
                        color: state.selectedSegment == 1 ? AppColors.orange : AppColors.inkSoft,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        l10n.recipesSegmentSaved,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.titleSmall?.copyWith(
                          fontWeight: state.selectedSegment == 1 ? FontWeight.bold : FontWeight.normal,
                          color: state.selectedSegment == 1 ? AppColors.orange : AppColors.inkSoft,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildControlsRow(BuildContext context, RescueSuggestionsState state, int activeFilterCount) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.xs),
      child: Row(
        children: [
          // Search / ask for a recipe bar
          Expanded(
            child: InkWell(
              onTap: () => AiGenerateSheet.show(context),
              borderRadius: BorderRadius.circular(AppRadius.pill),
              child: Container(
                height: 42,
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  border: Border.all(color: context.tokens.hairline),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.search_rounded, size: 18, color: AppColors.inkSoft),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        context.l10n.recipesSearchHint,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.bodySmall?.copyWith(color: AppColors.inkSoft),
                      ),
                    ),
                    const Icon(Icons.auto_awesome_rounded, size: 16, color: AppColors.orange),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          // Filter button with active count badge
          Stack(
            alignment: Alignment.center,
            children: [
              IconButton.filledTonal(
                icon: const Icon(Icons.tune_rounded, size: 20),
                tooltip: 'Filter recipes',
                onPressed: () => _openFilterSheet(context),
              ),
              if (activeFilterCount > 0)
                Positioned(
                  right: 4,
                  top: 4,
                  child: Container(
                    padding: const EdgeInsets.all(5),
                    decoration: const BoxDecoration(
                      color: AppColors.orange,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      '$activeFilterCount',
                      style: AppTypography.badgeTiny.copyWith(
                        color: AppColors.white,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLoadedView(RescueSuggestionsState state) {
    final cubit = context.read<RescueSuggestionsCubit>();
    final recipes = state.displayRecipes;

    // Resolve real food photo for visible recipes
    if (!_prefetchedTop && recipes.isNotEmpty) {
      _prefetchedTop = true;
      Future.microtask(
        () => RecipePhotoLoader.prefetchTop(
          recipes.take(6).map((e) => e.recipe).toList(),
        ),
      );
    }
    for (int i = 0; i < recipes.length; i++) {
      _resolveRecipeImage(recipes[i], allowAi: i <= 3);
    }

    final isForYou = state.selectedSegment == 0;
    final hero = isForYou ? state.heroRecipe : null;

    // Hero card is displayed first; exclude it from the rest list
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
        // 16px screen padding around cards
        padding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 12,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Expired items warning banner
            if (isForYou && state.expiredIngredients.isNotEmpty) ...[
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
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
                        style: context.text.labelSmall?.copyWith(color: AppColors.critical),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            // UrgencyStrip
            if (isForYou && state.atRiskIngredients.isNotEmpty) ...[
              UrgencyStrip(
                expiringItems: state.atRiskIngredients,
                activeFocusIngredient: state.activeFocusFilter,
                onTapItem: cubit.toggleFocusIngredient,
              ),
              const SizedBox(height: 12),
            ],

            // First card: "Today's rescue mission" badge
            if (hero != null) ...[
              _buildRescueCard(
                hero,
                badgeLabel: "Today\u2019s rescue mission",
                badgeIcon: Icons.local_fire_department_rounded,
                featured: true,
              ),
              const SizedBox(height: 14),
            ],

            // Subsequent cards: 1 column on phones, 2-column grid from 600dp up;
            // tier badge on first card of the section only.
            LayoutBuilder(
              builder: (context, constraints) {
                final twoCols = constraints.maxWidth >= 600;
                if (!twoCols) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (int i = 0; i < rest.length; i++) ...[
                        _buildRescueCard(
                          rest[i],
                          badgeLabel: isForYou && i == 0 ? 'Cook now' : null,
                          badgeIcon: Icons.bolt_rounded,
                        ),
                        const SizedBox(height: 14),
                      ],
                    ],
                  );
                }

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (int i = 0; i < rest.length; i += 2) ...[
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: _buildRescueCard(
                              rest[i],
                              badgeLabel: isForYou && i == 0 ? 'Cook now' : null,
                              badgeIcon: Icons.bolt_rounded,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: i + 1 < rest.length
                                ? _buildRescueCard(
                                    rest[i + 1],
                                    badgeLabel: null,
                                  )
                                : const SizedBox.shrink(),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                    ],
                  ],
                );
              },
            ),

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
        final l10n = context.l10n;
        final atRiskCount = state.atRiskIngredients.length;
        final subtitle = atRiskCount == 0
            ? 'Nothing expires today'
            : l10n.recipesItemsNeedAttention(atRiskCount);
        final activeFilterCount = _countActiveFilters(state);

        return Scaffold(
          appBar: AppBar(
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  l10n.recipesTitle,
                  style: context.text.headlineMedium?.copyWith(
                    fontFamily: AppTypography.headingFont,
                    fontWeight: FontWeight.w700,
                    color: Theme.of(context).brightness == Brightness.dark
                        ? context.colors.onSurface
                        : AppColors.forest,
                  ),
                ),
                Text(
                  subtitle,
                  style: context.text.bodySmall?.copyWith(color: AppColors.inkSoft),
                ),
              ],
            ),
            actions: [
              IconButton(
                icon: const Icon(Icons.refresh_rounded),
                tooltip: 'Regenerate recipes',
                onPressed: () {
                  HapticFeedback.lightImpact();
                  context.read<RescueSuggestionsCubit>().forceRegenerate();
                },
              ),
            ],
            bottom: state.isUpdatingSuggestions
                ? PreferredSize(
                    preferredSize: const Size.fromHeight(3.0),
                    child: SizedBox(
                      height: 3.0,
                      child: LinearProgressIndicator(
                        backgroundColor: AppColors.orange.withValues(alpha: 0.2),
                        valueColor: const AlwaysStoppedAnimation<Color>(AppColors.orange),
                      ),
                    ),
                  )
                : null,
          ),
          body: SafeArea(
            child: Column(
              children: [
                _buildSegmentTabs(context, state),
                if (state.selectedSegment == 0)
                  _buildControlsRow(context, state, activeFilterCount),
                Expanded(
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: Builder(
                          builder: (context) {
                            if (state.isLoading && state.displayRecipes.isEmpty) {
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
                                        onPressed: () => context
                                            .read<RescueSuggestionsCubit>()
                                            .forceRegenerate(),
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
                        ),
                      ),
                      Positioned(
                        top: 0,
                        left: 0,
                        right: 0,
                        height: 14,
                        child: IgnorePointer(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Theme.of(context).colorScheme.surface,
                                  Theme.of(context).colorScheme.surface.withValues(alpha: 0.0),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
