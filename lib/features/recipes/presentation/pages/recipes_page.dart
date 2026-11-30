import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/l10n/l10n_extensions.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/error_state.dart';
import '../../../../core/widgets/expiry_disclaimer.dart';
import '../../../../core/widgets/loading_skeleton.dart';
import '../../../../core/widgets/recipe_card.dart';
import '../../../../core/widgets/responsive_builder.dart';
import '../../../../core/widgets/section_header.dart';
import '../../../../core/widgets/pulsing_mic.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../cooking/presentation/pages/cooking_page.dart';
import '../../../settings/domain/entities/cuisine_tag.dart';
import '../../../shell/presentation/cubit/navigation_cubit.dart';
import '../../../voice/data/datasources/gemini_remote_datasource.dart';
import '../../data/datasources/saved_recipe_repository.dart';
import '../../domain/entities/diet_tag.dart';
import '../../domain/entities/ranked_recipe.dart';
import '../../domain/entities/recipe.dart';
import '../../domain/services/media_resolver.dart';
import '../../domain/entities/rescue_tier.dart';
import '../../domain/services/dish_image_resolver.dart';
import '../../domain/utils/recipe_query_parser.dart';
import '../cubit/rescue_suggestions_cubit.dart';
import '../cubit/rescue_suggestions_state.dart';
import '../widgets/recipe_filter_bottom_sheet.dart';
import '../widgets/rescue_mission_hero_card.dart';
import '../widgets/rescue_plan_bucket_card.dart';
import '../widgets/urgency_strip.dart';
import 'recipe_detail_page.dart';

class RecipesPage extends StatefulWidget {
  const RecipesPage({super.key});

  @override
  State<RecipesPage> createState() => _RecipesPageState();
}

class _RecipesPageState extends State<RecipesPage> {
  final Map<String, String?> _photoUrls = {};

  @override
  void initState() {
    super.initState();
    _silentAiCheck();
    if (sl.isRegistered<MediaResolver>()) {
      sl<MediaResolver>().prefetchBundledRecipePhotos();
    }
  }

  Future<void> _silentAiCheck() async {
    if (sl.isRegistered<GeminiRemoteDataSource>()) {
      await sl<GeminiRemoteDataSource>().testConnection();
      if (mounted) setState(() {});
    }
  }

  void _showConversationalVoiceSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => _VoiceRecipeQuerySheet(
        onApply: (query) {
          _applyParsedQuery(query);
        },
      ),
    );
  }

  void _applyParsedQuery(ParsedRecipeQuery query) {
    final cubit = context.read<RescueSuggestionsCubit>();
    if (query.reset) {
      cubit.resetFilters();
      return;
    }
    cubit.applyFilters(
      maxMinutes: query.maxMinutes,
      focusIngredient: query.focusIngredient,
      excludeIngredient: query.excludeIngredient,
      diet: query.diet,
      cuisine: query.cuisine,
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

  Future<void> _resolveRecipeImage(Recipe recipe) async {
    if (_photoUrls.containsKey(recipe.id)) return;
    if (sl.isRegistered<DishImageResolver>()) {
      final url = await sl<DishImageResolver>().resolvePhotoUrl(
        imageQuery: recipe.imageQuery,
        title: recipe.title,
        cuisine: recipe.cuisine,
      );
      if (mounted) {
        setState(() => _photoUrls[recipe.id] = url);
      }
    }
  }

  int _countActiveFilters(RescueSuggestionsState state) {
    int count = 0;
    if (state.activeTimeFilter != null) count++;
    if (state.activeFocusFilter != null && state.activeFocusFilter!.isNotEmpty) count++;
    if (state.activeExcludeFilter != null && state.activeExcludeFilter!.isNotEmpty) count++;
    if (state.dietPreference != DietTag.none) count++;
    if (state.cuisinePreference != CuisineTag.any) count++;
    return count;
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<RescueSuggestionsCubit, RescueSuggestionsState>(
      builder: (context, state) {
        final l10n = context.l10n;
        final activeFilterCount = _countActiveFilters(state);
        final atRiskCount = state.atRiskIngredients.length;
        final subtitle = l10n.recipesItemsNeedAttention(atRiskCount);

        return Scaffold(
          appBar: AppBar(
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  l10n.recipesTitle,
                  style: context.text.titleLarge?.copyWith(fontWeight: FontWeight.bold),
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
                    preferredSize: const Size.fromHeight(4.0),
                    child: SizedBox(
                      height: 4.0,
                      child: LinearProgressIndicator(
                        backgroundColor: AppColors.orange.withValues(alpha: 0.2),
                        valueColor: const AlwaysStoppedAnimation<Color>(AppColors.orange),
                      ),
                    ),
                  )
                : null,
          ),
          body: SafeArea(
            child: ContentContainer(
              vertical: AppSpacing.xs,
              child: Column(
                children: [
                  _buildAiStatusBar(context, state: state),
                  _buildSegmentTabs(context, state),
                  if (state.selectedSegment == 0) ...[
                    _buildControlsRow(context, state, activeFilterCount),
                    _buildActiveFilterChips(context, state),
                  ],
                  Expanded(
                    child: Builder(
                      builder: (context) {
                        if (state.isLoading && state.displayRecipes.isEmpty) {
                          return _buildLoadingView();
                        }
                        if (state.errorMessage != null && state.displayRecipes.isEmpty) {
                          return ErrorState(
                            message: state.errorMessage!,
                            retryLabel: 'Try again',
                            onRetry: () => context.read<RescueSuggestionsCubit>().forceRegenerate(),
                          );
                        }
                        if (state.activeIngredients.isEmpty && state.selectedSegment != 1) {
                          return _buildEmptyKitchenView(context, state);
                        }
                        if (state.displayRecipes.isEmpty) {
                          return _buildNoMatchesView(context, state);
                        }
                        return _buildLoadedView(context, state);
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildSegmentTabs(BuildContext context, RescueSuggestionsState state) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              onTap: () => context.read<RescueSuggestionsCubit>().switchSegment(0),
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
                    context.l10n.recipesSegmentForYou,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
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
                        context.l10n.recipesSegmentSaved,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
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
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs, vertical: AppSpacing.xs),
      child: Row(
        children: [
          // Search / Filter pill
          Expanded(
            child: InkWell(
              onTap: () => _showConversationalVoiceSheet(context),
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
                    const Icon(Icons.mic_rounded, size: 18, color: AppColors.orange),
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
                    padding: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(
                      color: AppColors.orange,
                      shape: BoxShape.circle,
                    ),
                    constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                    child: Text(
                      '$activeFilterCount',
                      style: AppTypography.badgeTiny.copyWith(
                        color: AppColors.white,
                        height: 1,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAiStatusBar(BuildContext context, {required RescueSuggestionsState state}) {
    // Silent check per session; remove "No API key" yellow chip from this tab (display only in Profile > AI).
    return const SizedBox.shrink();
  }

  Widget _buildActiveFilterChips(BuildContext context, RescueSuggestionsState state) {
    final cubit = context.read<RescueSuggestionsCubit>();
    final hasFilters = state.hasActiveFilters;
    if (!hasFilters) return const SizedBox.shrink();

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        children: [
          if (state.activeTimeFilter != null) ...[
            const SizedBox(width: AppSpacing.xs),
            InputChip(
              avatar: const Icon(Icons.timer_outlined, size: 14),
              label: Text('≤ ${state.activeTimeFilter} min'),
              onDeleted: () => cubit.applyFilter(maxMinutes: null),
            ),
          ],
          if (state.activeFocusFilter != null && state.activeFocusFilter!.isNotEmpty) ...[
            const SizedBox(width: AppSpacing.xs),
            InputChip(
              avatar: const Icon(Icons.eco_outlined, size: 14),
              label: Text('Using: ${state.activeFocusFilter}'),
              onDeleted: () => cubit.toggleFocusIngredient(state.activeFocusFilter!),
            ),
          ],
          if (state.activeExcludeFilter != null && state.activeExcludeFilter!.isNotEmpty) ...[
            const SizedBox(width: AppSpacing.xs),
            InputChip(
              avatar: const Icon(Icons.block_rounded, size: 14),
              label: Text('No: ${state.activeExcludeFilter}'),
              onDeleted: () => cubit.applyFilter(excludeIngredient: ''),
            ),
          ],
          if (state.dietPreference != DietTag.none) ...[
            const SizedBox(width: AppSpacing.xs),
            InputChip(
              avatar: const Icon(Icons.restaurant_outlined, size: 14),
              label: Text(state.dietPreference.displayName),
              onDeleted: () => cubit.updateDiet(DietTag.none),
            ),
          ],
          if (state.cuisinePreference != CuisineTag.any) ...[
            const SizedBox(width: AppSpacing.xs),
            InputChip(
              avatar: const Icon(Icons.public_rounded, size: 14),
              label: Text(state.cuisinePreference.displayName),
              onDeleted: () => cubit.applyFilter(cuisine: CuisineTag.any),
            ),
          ],
          if (hasFilters) ...[
            const SizedBox(width: AppSpacing.xs),
            TextButton(
              onPressed: () => cubit.resetFilters(),
              style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
              child: const Text('Clear all'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildLoadingView() {
    return const SingleChildScrollView(
      padding: EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(
            title: 'Generating rescue recipes...',
            subtitle: 'Evaluating expiring food to curate the highest-impact dishes.',
          ),
          SizedBox(height: AppSpacing.xl),
          LoadingSkeletonList(count: 3),
        ],
      ),
    );
  }

  Widget _buildEmptyKitchenView(BuildContext context, RescueSuggestionsState state) {
    if (state.expiredIngredients.isNotEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.event_busy_rounded, size: 48, color: AppColors.critical),
              const SizedBox(height: AppSpacing.md),
              Text(
                'All kitchen items are expired',
                style: context.text.titleMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Your items are past their shelf-life and excluded from active rescue planning for safety. Check food condition before using, or add new ingredients.',
                style: context.text.bodyMedium?.copyWith(color: AppColors.inkSoft),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.lg),
              FilledButton.icon(
                onPressed: () => context.read<NavigationCubit>().select(NavTab.kitchen),
                icon: const Icon(Icons.kitchen_rounded),
                label: const Text('Go to Kitchen'),
              ),
            ],
          ),
        ),
      );
    }

    return Center(
      child: EmptyState(
        icon: Icons.kitchen_outlined,
        title: 'Your kitchen is empty',
        message: 'Add ingredients first so we can rank rescue recipes based on what is about to expire.',
        actionLabel: 'Go to kitchen',
        onAction: () => context.read<NavigationCubit>().select(NavTab.kitchen),
      ),
    );
  }

  Widget _buildNoMatchesView(BuildContext context, RescueSuggestionsState state) {
    if (state.selectedSegment == 1) {
      return const Center(
        child: EmptyState(
          icon: Icons.bookmark_border_rounded,
          title: 'No saved recipes yet',
          message: 'Tap the bookmark icon on any recipe card to save it for offline cooking.',
        ),
      );
    }

    final activeFilterText = state.activeFilterSummary;
    final message = activeFilterText != null
        ? 'No recipes match active filters ($activeFilterText). Try clearing or widening filters.'
        : 'Try adjusting your filters to see more rescue ideas.';

    return Center(
      child: EmptyState(
        icon: Icons.filter_alt_off_outlined,
        title: 'No recipes match',
        message: message,
        actionLabel: 'Clear filters',
        onAction: () {
          context.read<RescueSuggestionsCubit>().resetFilters();
        },
      ),
    );
  }

  Widget _buildLoadedView(BuildContext context, RescueSuggestionsState state) {
    final cubit = context.read<RescueSuggestionsCubit>();
    final recipes = state.displayRecipes;
    for (final r in recipes) {
      _resolveRecipeImage(r.recipe);
    }

    final tiers = state.tierSections;
    final cookNow = tiers[RescueTierType.cookNow] ?? [];
    final almostThere = tiers[RescueTierType.almostThere] ?? [];
    final usesYourItems = tiers[RescueTierType.usesYourItems] ?? [];
    final ideasForLater = tiers[RescueTierType.ideasForLater] ?? [];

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
            if (state.selectedSegment == 0) ...[
              // Expired items advisory chip if any exist in kitchen
              if (state.expiredIngredients.isNotEmpty) ...[
                Container(
                  margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 8),
                  decoration: BoxDecoration(
                    color: AppColors.critical.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    border: Border.all(color: AppColors.critical.withValues(alpha: 0.25)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.info_outline_rounded, size: 16, color: AppColors.critical),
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

              // 1. Urgency Strip
              if (state.atRiskIngredients.isNotEmpty) ...[
                UrgencyStrip(
                  expiringItems: state.atRiskIngredients,
                  activeFocusIngredient: state.activeFocusFilter,
                  onTapItem: (itemName) {
                    cubit.toggleFocusIngredient(itemName);
                  },
                ),
                const SizedBox(height: AppSpacing.md),
              ],

              // 2. Today's Rescue Mission Hero Card
              if (state.heroRecipe != null) ...[
                RescueMissionHeroCard(
                  rankedRecipe: state.heroRecipe!,
                  photoUrl: _photoUrls[state.heroRecipe!.recipe.id],
                  onViewRecipe: () {
                    HapticFeedback.lightImpact();
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => RecipeDetailPage(rankedRecipe: state.heroRecipe!),
                      ),
                    );
                  },
                  onStartCooking: () {
                    HapticFeedback.lightImpact();
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => CookingPage(recipe: state.heroRecipe!.recipe),
                      ),
                    );
                  },
                ),
                const SizedBox(height: AppSpacing.lg),
              ],

              // 3. Rescue Plan Buckets
              if (state.buckets.isNotEmpty) ...[
                for (final bucket in state.buckets) ...[
                  RescuePlanBucketCard(
                    bucket: bucket,
                    onTapRecipe: (ranked) {
                      HapticFeedback.lightImpact();
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => RecipeDetailPage(rankedRecipe: ranked),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
                const SizedBox(height: AppSpacing.sm),
              ],
            ],

            // 4. Tiered Sections
            if (state.selectedSegment == 1) ...[
              _buildRecipeGrid(context, recipes),
            ] else ...[
              // Tier 1: Cook now
              if (cookNow.isNotEmpty) ...[
                _SectionTierHeader(
                  icon: Icons.bolt_rounded,
                  iconColor: AppColors.orange,
                  title: context.l10n.recipesTierCookNow,
                  subtitle: context.l10n.recipesTierCookNowSub,
                ),
                const SizedBox(height: AppSpacing.sm),
                _buildRecipeGrid(context, cookNow),
                const SizedBox(height: AppSpacing.lg),
              ],

              // Tier 2: Almost there
              if (almostThere.isNotEmpty) ...[
                _SectionTierHeader(
                  icon: Icons.hourglass_top_rounded,
                  iconColor: AppColors.medium,
                  title: context.l10n.recipesTierAlmost,
                  subtitle: context.l10n.recipesTierAlmostSub,
                ),
                const SizedBox(height: AppSpacing.sm),
                _buildRecipeGrid(context, almostThere),
                const SizedBox(height: AppSpacing.lg),
              ],

              // Tier 3: Uses your items
              if (usesYourItems.isNotEmpty) ...[
                _SectionTierHeader(
                  icon: Icons.shopping_bag_outlined,
                  iconColor: AppColors.orange,
                  title: context.l10n.recipesTierUsesItems,
                  subtitle: context.l10n.recipesTierUsesItemsSub,
                ),
                const SizedBox(height: AppSpacing.sm),
                _buildRecipeGrid(context, usesYourItems),
                const SizedBox(height: AppSpacing.lg),
              ],

              // Tier 4: Ideas for later
              if (ideasForLater.isNotEmpty) ...[
                _SectionTierHeader(
                  icon: Icons.bookmark_added_outlined,
                  iconColor: AppColors.inkSoft,
                  title: context.l10n.recipesTierIdeasLater,
                  subtitle: context.l10n.recipesTierIdeasLaterSub,
                ),
                const SizedBox(height: AppSpacing.sm),
                _buildRecipeGrid(context, ideasForLater),
                const SizedBox(height: AppSpacing.lg),
              ],
            ],

            const SizedBox(height: AppSpacing.md),
            const ExpiryDisclaimer(),
            const SizedBox(height: AppSpacing.xl),
          ],
        ),
      ),
    );
  }

  Widget _buildRecipeGrid(BuildContext context, List<RankedRecipe> items) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isTwoCol = constraints.maxWidth >= 600;
        if (!isTwoCol) {
          return Column(
            children: items.map((r) {
              return Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.md),
                child: _buildRecipeItem(context, r),
              );
            }).toList(),
          );
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                children: [
                  for (int i = 0; i < items.length; i += 2)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.md),
                      child: _buildRecipeItem(context, items[i]),
                    ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                children: [
                  for (int i = 1; i < items.length; i += 2)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.md),
                      child: _buildRecipeItem(context, items[i]),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildRecipeItem(BuildContext context, RankedRecipe item) {
    final isSaved = sl.isRegistered<SavedRecipeRepository>()
        ? sl<SavedRecipeRepository>().isSaved(item.recipe.id)
        : false;

    return RecipeCard(
      title: item.recipe.title,
      reason: item.reason,
      minutes: item.recipe.minutes,
      badges: item.badges.map((b) => b.label).toList(),
      substitution: item.recipe.substitutions.isNotEmpty
          ? 'Substitute with ${item.recipe.substitutions.first.substitute}'
          : null,
      featured: false,
      isSaved: isSaved,
      recipe: item.recipe,
      photoUrl: _photoUrls[item.recipe.id],
      onTap: () {
        HapticFeedback.lightImpact();
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => RecipeDetailPage(rankedRecipe: item),
          ),
        );
      },
      onBookmarkTap: () {
        context.read<RescueSuggestionsCubit>().toggleSaveRecipe(item.recipe);
        setState(() {});
      },
    );
  }
}

class _SectionTierHeader extends StatelessWidget {
  const _SectionTierHeader({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: iconColor.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(AppRadius.sm),
          ),
          child: Icon(icon, size: 18, color: iconColor),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: context.text.titleMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: context.text.bodySmall?.copyWith(color: AppColors.inkSoft),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _VoiceRecipeQuerySheet extends StatefulWidget {
  final ValueChanged<ParsedRecipeQuery> onApply;

  const _VoiceRecipeQuerySheet({required this.onApply});

  @override
  State<_VoiceRecipeQuerySheet> createState() => _VoiceRecipeQuerySheetState();
}

class _VoiceRecipeQuerySheetState extends State<_VoiceRecipeQuerySheet> {
  final TextEditingController _controller = TextEditingController();
  ParsedRecipeQuery? _parsedQuery;
  bool _isListening = false;

  void _updateQuery(String text) {
    if (text.trim().isEmpty) {
      setState(() => _parsedQuery = null);
    } else {
      setState(() {
        _parsedQuery = RecipeQueryParser.parse(text);
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Container(
      padding: EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.md, AppSpacing.lg, AppSpacing.lg + bottomInset),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: theme.dividerColor.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                const Icon(Icons.auto_awesome_rounded, color: AppColors.orange, size: 20),
                const SizedBox(width: 8),
                Text(
                  'Search or Ask for a Recipe',
                  style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Speak or type (e.g. "dinner in 20 mins", "vegetarian without onion", "use spinach"):',
              style: theme.textTheme.bodySmall?.copyWith(color: AppColors.inkSoft),
            ),
            const SizedBox(height: AppSpacing.md),
            Center(
              child: PulsingMic(
                state: _isListening ? PulsingMicState.listening : PulsingMicState.idle,
                size: 56,
                onTap: () {
                  setState(() => _isListening = !_isListening);
                },
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _controller,
              autofocus: true,
              decoration: InputDecoration(
                hintText: 'e.g. ready in 15 minutes, vegetarian',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
                prefixIcon: const Icon(Icons.mic_rounded, color: AppColors.orange),
                suffixIcon: _controller.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear_rounded),
                        onPressed: () {
                          _controller.clear();
                          _updateQuery('');
                        },
                      )
                    : null,
              ),
              onChanged: _updateQuery,
            ),
            if (_parsedQuery != null && !_parsedQuery!.reset) ...[
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: [
                  if (_parsedQuery!.maxMinutes != null)
                    Chip(
                      avatar: const Icon(Icons.timer_outlined, size: 14),
                      label: Text('≤ ${_parsedQuery!.maxMinutes} min'),
                      backgroundColor: AppColors.orange.withValues(alpha: 0.15),
                    ),
                  if (_parsedQuery!.diet != null && _parsedQuery!.diet != DietTag.none)
                    Chip(
                      avatar: const Icon(Icons.eco_rounded, size: 14),
                      label: Text(_parsedQuery!.diet!.displayName),
                      backgroundColor: AppColors.limeSoft.withValues(alpha: 0.6),
                    ),
                  if (_parsedQuery!.focusIngredient != null)
                    Chip(
                      avatar: const Icon(Icons.check_circle_outline_rounded, size: 14),
                      label: Text('Use ${_parsedQuery!.focusIngredient}'),
                      backgroundColor: AppColors.orange.withValues(alpha: 0.15),
                    ),
                  if (_parsedQuery!.excludeIngredient != null)
                    Chip(
                      avatar: const Icon(Icons.block_rounded, size: 14),
                      label: Text('No ${_parsedQuery!.excludeIngredient}'),
                      backgroundColor: AppColors.critical.withValues(alpha: 0.12),
                    ),
                  if (_parsedQuery!.cuisine != null && _parsedQuery!.cuisine != CuisineTag.any)
                    Chip(
                      avatar: const Icon(Icons.public_rounded, size: 14),
                      label: Text(_parsedQuery!.cuisine!.displayName),
                      backgroundColor: AppColors.medium.withValues(alpha: 0.2),
                    ),
                ],
              ),
            ],
            const SizedBox(height: AppSpacing.lg),
            Row(
              children: [
                Expanded(
                  child: AppButton(
                    label: 'Cancel',
                    variant: AppButtonVariant.outlined,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: AppButton(
                    label: 'Apply Filters',
                    variant: AppButtonVariant.filled,
                    onPressed: () {
                      final text = _controller.text.trim();
                      Navigator.of(context).pop();
                      if (text.isNotEmpty) {
                        final parsed = RecipeQueryParser.parse(text);
                        widget.onApply(parsed);
                      }
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

