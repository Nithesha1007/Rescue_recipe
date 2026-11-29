import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/di/injection.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/error_state.dart';
import '../../../../core/widgets/expiry_disclaimer.dart';
import '../../../../core/widgets/loading_skeleton.dart';
import '../../../../core/widgets/recipe_card.dart';
import '../../../../core/widgets/responsive_builder.dart';
import '../../../../core/widgets/section_header.dart';
import '../../../cooking/presentation/pages/cooking_page.dart';
import '../../../settings/domain/entities/cuisine_tag.dart';
import '../../../shell/presentation/cubit/navigation_cubit.dart';
import '../../../voice/data/datasources/gemini_remote_datasource.dart';
import '../../data/datasources/saved_recipe_repository.dart';
import '../../domain/entities/diet_tag.dart';
import '../../domain/entities/ranked_recipe.dart';
import '../../domain/entities/recipe.dart';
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
  }

  Future<void> _silentAiCheck() async {
    if (sl.isRegistered<GeminiRemoteDataSource>()) {
      await sl<GeminiRemoteDataSource>().testConnection();
      if (mounted) setState(() {});
    }
  }

  void _showConversationalVoiceDialog(BuildContext context) {
    final controller = TextEditingController();
    showDialog<void>(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.mic, color: AppColors.orange),
            SizedBox(width: 8),
            Text('Ask for a Recipe'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Speak or type what you need (e.g. "something in 15 minutes", "without onions", "use tomatoes first", "vegetarian"):',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              autofocus: true,
              decoration: const InputDecoration(
                hintText: 'e.g. ready in 20 minutes with spinach',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dlgCtx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final text = controller.text.trim();
              Navigator.of(dlgCtx).pop();
              if (text.isNotEmpty) {
                final parsed = RecipeQueryParser.parse(text);
                _applyParsedQuery(parsed);
              }
            },
            child: const Text('Apply'),
          ),
        ],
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
        final activeFilterCount = _countActiveFilters(state);
        final atRiskCount = state.atRiskIngredients.length;
        final subtitle = atRiskCount > 0
            ? '$atRiskCount ${atRiskCount == 1 ? 'item needs' : 'items need'} attention'
            : 'Your food is in great shape!';

        return Scaffold(
          appBar: AppBar(
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Rescue',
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
                    'For you',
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
                        'Saved',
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
              onTap: () => _showConversationalVoiceDialog(context),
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
                        'Search recipes...',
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
    final config = sl.isRegistered<AppConfig>() ? sl<AppConfig>() : null;
    final bool hasKey = config?.hasGeminiKey == true;

    final String statusText;
    final IconData statusIcon;
    final Color statusColor;

    if (!hasKey) {
      statusText = 'No API key (bundled recipes active)';
      statusIcon = Icons.key_off_rounded;
      statusColor = AppColors.medium;
    } else if (state.offlineReason != null) {
      statusText = state.offlineReason!;
      statusIcon = Icons.offline_bolt_rounded;
      statusColor = AppColors.medium;
    } else if (state.source == RecipeSource.gemini) {
      statusText = 'AI recipes active';
      statusIcon = Icons.auto_awesome_rounded;
      statusColor = AppColors.low;
    } else {
      statusText = 'Bundled rescue recipes';
      statusIcon = Icons.menu_book_rounded;
      statusColor = AppColors.inkSoft;
    }

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 6),
      decoration: BoxDecoration(
        color: statusColor.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: statusColor.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(statusIcon, size: 14, color: statusColor),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              statusText,
              style: context.text.labelSmall?.copyWith(
                color: statusColor,
                fontWeight: FontWeight.bold,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (state.offlineReason != null || !hasKey) ...[
            const SizedBox(width: 6),
            InkWell(
              onTap: () {
                HapticFeedback.lightImpact();
                context.read<RescueSuggestionsCubit>().forceRegenerate();
              },
              child: Text(
                'Retry',
                style: context.text.labelSmall?.copyWith(
                  color: AppColors.orange,
                  fontWeight: FontWeight.bold,
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }



  Widget _buildActiveFilterChips(BuildContext context, RescueSuggestionsState state) {
    final cubit = context.read<RescueSuggestionsCubit>();
    final hasFilters = state.hasActiveFilters;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        children: [
          ActionChip(
            avatar: const Icon(Icons.mic, size: 16, color: AppColors.orange),
            label: const Text('Ask by voice'),
            onPressed: () => _showConversationalVoiceDialog(context),
          ),
          const SizedBox(width: AppSpacing.xs),
          ActionChip(
            avatar: const Icon(Icons.tune_rounded, size: 16),
            label: const Text('Filters'),
            onPressed: () => _openFilterSheet(context),
          ),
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
                const _SectionTierHeader(
                  icon: Icons.bolt_rounded,
                  iconColor: AppColors.orange,
                  title: 'Cook now',
                  subtitle: 'All main ingredients available in your kitchen',
                ),
                const SizedBox(height: AppSpacing.sm),
                _buildRecipeGrid(context, cookNow),
                const SizedBox(height: AppSpacing.lg),
              ],

              // Tier 2: Almost there
              if (almostThere.isNotEmpty) ...[
                const _SectionTierHeader(
                  icon: Icons.hourglass_top_rounded,
                  iconColor: AppColors.medium,
                  title: 'Almost there',
                  subtitle: 'Only 1-2 ingredients missing',
                ),
                const SizedBox(height: AppSpacing.sm),
                _buildRecipeGrid(context, almostThere),
                const SizedBox(height: AppSpacing.lg),
              ],

              // Tier 3: Uses your items
              if (usesYourItems.isNotEmpty) ...[
                const _SectionTierHeader(
                  icon: Icons.shopping_bag_outlined,
                  iconColor: AppColors.orange,
                  title: 'Uses your items',
                  subtitle: 'Uses at least 1 ingredient from your kitchen',
                ),
                const SizedBox(height: AppSpacing.sm),
                _buildRecipeGrid(context, usesYourItems),
                const SizedBox(height: AppSpacing.lg),
              ],

              // Tier 4: Ideas for later
              if (ideasForLater.isNotEmpty) ...[
                const _SectionTierHeader(
                  icon: Icons.bookmark_added_outlined,
                  iconColor: AppColors.inkSoft,
                  title: 'Ideas for later',
                  subtitle: 'Needs grocery shopping',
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
