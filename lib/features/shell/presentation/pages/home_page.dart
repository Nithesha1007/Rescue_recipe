import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/constants/app_strings.dart';
import '../../../../core/domain/expiry_priority.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/expiry_disclaimer.dart';
import '../../../../core/widgets/freshness_ring.dart';
import '../../../../core/widgets/responsive_builder.dart';
import '../../../../core/widgets/stat_tile.dart';
import '../../../../core/widgets/voice_orb.dart';
import '../../../../core/widgets/wave_clipper.dart';
import '../../../ingredients/presentation/cubit/inventory_cubit.dart';
import '../../../ingredients/presentation/cubit/inventory_state.dart';
import '../../../ingredients/presentation/widgets/add_ingredient_sheet.dart';
import '../../../insights/presentation/cubit/insights_cubit.dart';
import '../../../insights/presentation/cubit/insights_state.dart';
import '../../../notifications/presentation/pages/notifications_center_page.dart';
import '../../../recipes/presentation/cubit/rescue_suggestions_cubit.dart';
import '../../../recipes/presentation/cubit/rescue_suggestions_state.dart';
import '../../../recipes/presentation/widgets/ai_generate_sheet.dart';
import '../../../settings/presentation/cubit/settings_cubit.dart';
import '../../../shopping/presentation/pages/shopping_list_page.dart';
import '../../../voice/presentation/bloc/voice_input_bloc.dart';
import '../../../voice/presentation/bloc/voice_input_event.dart';
import '../../../voice/presentation/pages/voice_input_page.dart';
import '../../../voice/presentation/widgets/scan_ingredients_sheet.dart';
import '../cubit/navigation_cubit.dart';

const List<String> _foodWasteTips = [
  'Store potatoes and onions separately: onions emit ethylene gas that makes potatoes sprout faster.',
  'Place limp celery, carrots, or radishes in an ice-water bath for 30 minutes to restore their crisp crunch.',
  'Freeze overripe brown bananas for smoothies, banana bread, or dairy-free nice cream.',
  'Save vegetable peels, carrot tops, and onion skins in a freezer bag to boil rich vegetable stock.',
  'Wrap fresh herbs in a damp paper towel and store in an airtight container to double their fridge life.',
  'Store tomatoes stem-side down at room temperature to keep them juicy and prevent mealy texture.',
  'Bread stays fresh longer when sliced and frozen; pop slices straight into the toaster as needed.',
  'Revive stale bread or dinner rolls by sprinkling with drops of water and baking at 180°C for 5 minutes.',
  'Keep an "Eat Me First" bin or front row in your fridge for anything expiring in the next 48 hours.',
  'Store apples away from other fruits unless you intentionally want to speed up their ripening.',
  'Pickle leftover cucumber, carrot, or radish slices in warm vinegar, salt, and water for quick pickles.',
  'Freeze leftover tomato paste or coconut milk in ice cube trays for easy single-portion recipe cooking.',
  'Blend leftover wilted greens, spinach, or herbs with garlic, oil, and nuts into a vibrant quick pesto.',
  'Wash berries only right before eating them—moisture in the carton promotes mold growth.',
  'Cooked rice cools and separates best overnight, making it ideal for flavorful fried rice or pulao.',
];

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _tipIndex = 0;

  @override
  void initState() {
    super.initState();
    context.read<InsightsCubit>().loadInsights();
    _tipIndex = Random().nextInt(_foodWasteTips.length);
  }

  void _nextTip() {
    setState(() {
      _tipIndex = (_tipIndex + 1) % _foodWasteTips.length;
    });
  }

  void _openVoiceInput() {
    context.read<VoiceInputBloc>().add(const StartListening());
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const VoiceInputPage(),
      ),
    );
  }

  void _openAddSheet() {
    AddIngredientSheet.show(
      context,
      onAdd: (ingredient, addAnother) async {
        await context.read<InventoryCubit>().add(ingredient);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Added ${ingredient.displayName}')),
          );
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(child: _HeroHeader(onSpeak: _openVoiceInput)),
        SliverSafeArea(
          top: false,
          sliver: SliverToBoxAdapter(
            child: ContentContainer(
              vertical: AppSpacing.md,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 1. Quick Actions Row (Add, Scan, Kitchen, Generate, Shopping)
                  _buildQuickActionsRow(context),
                  const SizedBox(height: AppSpacing.lg),

                  // 2. 4 Kitchen Overview Stat Cards in a 2x2 grid
                  const _KitchenOverviewStatsGrid(),
                  const SizedBox(height: AppSpacing.lg),

                  // 3. Score & Streak Tiles (equal height)
                  const _HomeScoreAndStreakSection(),
                  const SizedBox(height: AppSpacing.lg),

                  // 4. "Today's rescue mission" teaser from RescueSuggestionsCubit
                  const _TodayRescueMissionTeaser(),
                  const SizedBox(height: AppSpacing.lg),

                  // 5. "Expiring soon" cards with photo, quantity+unit, days left & "Use now" button
                  const _ExpiringSoonCardsSection(),
                  const SizedBox(height: AppSpacing.lg),

                  // 6. Food Waste Tip Card
                  _FoodWasteTipCard(
                    tip: _foodWasteTips[_tipIndex],
                    onNext: _nextTip,
                  ),
                  const SizedBox(height: AppSpacing.xl),

                  // 7. Expiry Disclaimer
                  const ExpiryDisclaimer(),
                  const SizedBox(height: AppSpacing.xxl),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildQuickActionsRow(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm, horizontal: AppSpacing.xs),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            _actionButton(
              context,
              icon: Icons.add_circle_outline_rounded,
              label: 'Add',
              color: AppColors.orange,
              onTap: _openAddSheet,
            ),
            _actionButton(
              context,
              icon: Icons.photo_camera_rounded,
              label: 'Scan',
              color: AppColors.confettiBlue,
              onTap: () => ScanIngredientsSheet.show(context),
            ),
            _actionButton(
              context,
              icon: Icons.kitchen_rounded,
              label: 'Pantry',
              color: AppColors.low,
              onTap: () => context.read<NavigationCubit>().select(NavTab.kitchen),
            ),
            _actionButton(
              context,
              icon: Icons.auto_awesome_rounded,
              label: 'Generate',
              color: AppColors.confettiPurple,
              onTap: () => AiGenerateSheet.show(context),
            ),
            _actionButton(
              context,
              icon: Icons.shopping_cart_outlined,
              label: 'Shopping',
              color: AppColors.lime,
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const ShoppingListPage()),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _actionButton(
    BuildContext context, {
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    final text = Theme.of(context).textTheme;
    return InkWell(
      borderRadius: BorderRadius.circular(AppRadius.md),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: color.withValues(alpha: 0.15),
              ),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(height: 4),
            Text(label, style: text.labelSmall?.copyWith(fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}

class _HeroHeader extends StatelessWidget {
  const _HeroHeader({required this.onSpeak});

  final VoidCallback onSpeak;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final text = context.text;
    final prefs = context.watch<SettingsCubit>().state.preferences;
    final greeting = prefs.displayName.isNotEmpty
        ? 'Hello, ${prefs.displayName} 👋'
        : AppStrings.appName;

    return ClipPath(
      clipper: const WaveClipper(),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [tokens.heroStart, tokens.heroEnd],
          ),
        ),
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const SizedBox(width: 40),
                    Expanded(
                      child: Text(
                        greeting,
                        style: text.headlineSmall?.copyWith(
                          fontFamily: AppTypography.headingFont,
                          color: tokens.onHero,
                          fontWeight: FontWeight.bold,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.notifications_outlined, color: AppColors.white),
                      tooltip: 'Notifications',
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const NotificationsCenterPage()),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  AppStrings.tagline,
                  style: text.bodySmall?.copyWith(color: tokens.onHeroMuted),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                ),
                const SizedBox(height: AppSpacing.md),
                GestureDetector(
                  onTap: onSpeak,
                  child: const VoiceOrb(
                    size: 110,
                    semanticLabel: 'Tap to speak ingredients',
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Speak your ingredients',
                  style: text.bodySmall?.copyWith(
                    color: tokens.onHeroMuted,
                    fontWeight: FontWeight.w500,
                  ),
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _KitchenOverviewStatsGrid extends StatelessWidget {
  const _KitchenOverviewStatsGrid();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<InventoryCubit, InventoryState>(
      builder: (context, invState) {
        return BlocBuilder<RescueSuggestionsCubit, RescueSuggestionsState>(
          builder: (context, sugState) {
            int total = 0;
            int expiringSoon = 0;
            int expired = 0;

            if (invState is InventoryLoaded) {
              total = invState.items.length;
              final today = DateTime.now();
              for (final i in invState.items) {
                final p = i.priority(today: today);
                if (p == ExpiryPriority.expired) expired++;
                if (p == ExpiryPriority.critical || p == ExpiryPriority.high) expiringSoon++;
              }
            }

            final recipesAvailable = sugState.cookableRecipesCount;

            return LayoutBuilder(
              builder: (ctx, constraints) {
                final itemWidth = (constraints.maxWidth - AppSpacing.sm) / 2;
                return Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    SizedBox(
                      width: itemWidth,
                      child: StatTile(
                        icon: Icons.kitchen_outlined,
                        value: '$total',
                        label: 'Total Items',
                      ),
                    ),
                    SizedBox(
                      width: itemWidth,
                      child: StatTile(
                        icon: Icons.timer_outlined,
                        value: '$expiringSoon',
                        label: 'Expiring Soon',
                      ),
                    ),
                    SizedBox(
                      width: itemWidth,
                      child: StatTile(
                        icon: Icons.error_outline_rounded,
                        value: '$expired',
                        label: 'Expired Items',
                      ),
                    ),
                    SizedBox(
                      width: itemWidth,
                      child: StatTile(
                        icon: Icons.restaurant_menu_rounded,
                        value: '$recipesAvailable',
                        label: 'Recipes Available',
                      ),
                    ),
                  ],
                );
              },
            );
          },
        );
      },
    );
  }
}

class _HomeScoreAndStreakSection extends StatelessWidget {
  const _HomeScoreAndStreakSection();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<InsightsCubit, InsightsState>(
      builder: (context, state) {
        int score = 0;
        int streak = 0;
        if (state.status == InsightsStatus.loaded && state.summary != null) {
          score = state.summary!.rescueScore;
          streak = state.summary!.currentStreak;
        }

        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  onTap: () {
                    context.read<NavigationCubit>().select(NavTab.insights);
                  },
                  child: StatTile(
                    value: '$score',
                    label: 'Rescue Score',
                    caption: 'Game score',
                    icon: Icons.star_outline_rounded,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  onTap: () {
                    context.read<NavigationCubit>().select(NavTab.insights);
                  },
                  child: StatTile(
                    value: '$streak ${streak == 1 ? "day" : "days"}',
                    label: 'Rescue Streak',
                    caption: 'Daily kitchen use',
                    icon: Icons.local_fire_department_outlined,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _TodayRescueMissionTeaser extends StatelessWidget {
  const _TodayRescueMissionTeaser();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;

    return BlocBuilder<RescueSuggestionsCubit, RescueSuggestionsState>(
      builder: (context, state) {
        if (state.allRankedPool.isEmpty) {
          return const SizedBox.shrink();
        }

        final top = state.allRankedPool.first;
        return AppCard(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        const Icon(Icons.flash_on_rounded, color: AppColors.orange, size: 20),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            "Today's Rescue Mission",
                            style: text.titleSmall?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: AppColors.orange,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: () => context.read<NavigationCubit>().select(NavTab.recipes),
                    child: const Text('View Plan'),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                top.recipe.title,
                style: text.titleMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              Text(
                'Uses ${top.recipe.ingredients.take(2).map((i) => i.name).join(" and ")} • Ready in ${top.recipe.minutes} mins',
                style: text.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ExpiringSoonCardsSection extends StatelessWidget {
  const _ExpiringSoonCardsSection();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;

    return BlocBuilder<InventoryCubit, InventoryState>(
      builder: (context, state) {
        if (state is! InventoryLoaded) return const SizedBox.shrink();

        final today = DateTime.now();
        final expiringItems = state.items.where((i) {
          final p = i.priority(today: today);
          return p == ExpiryPriority.critical || p == ExpiryPriority.high;
        }).toList();

        if (expiringItems.isEmpty) return const SizedBox.shrink();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    'Expiring Soon',
                    style: text.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                  ),
                ),
                TextButton(
                  onPressed: () => context.read<NavigationCubit>().select(NavTab.kitchen),
                  child: const Text('See All'),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            SizedBox(
              height: 128,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: expiringItems.length,
                separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.sm),
                itemBuilder: (ctx, idx) {
                  final item = expiringItems[idx];
                  final days = item.daysLeft(today: today);

                  return Container(
                    width: 280,
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surface,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      border: Border.all(color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5)),
                    ),
                    child: Row(
                      children: [
                        FreshnessRing(
                          daysLeft: days,
                          ingredientName: item.name,
                          size: 44,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                item.displayName,
                                style: text.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${item.quantityLabel} • ${days == null ? "No date" : days <= 0 ? "Expires today!" : "$days days left"}',
                                style: text.labelSmall?.copyWith(
                                  color: (days != null && days <= 0) ? AppColors.critical : theme.colorScheme.onSurfaceVariant,
                                  fontWeight: (days != null && days <= 0) ? FontWeight.bold : FontWeight.normal,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 6),
                              Align(
                                alignment: Alignment.centerLeft,
                                child: FilledButton(
                                  style: FilledButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                    minimumSize: Size.zero,
                                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                  ),
                                  onPressed: () {
                                    context.read<NavigationCubit>().select(NavTab.recipes);
                                  },
                                  child: const Text('Use now', style: AppTypography.chipLabel),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

class _FoodWasteTipCard extends StatelessWidget {
  const _FoodWasteTipCard({
    required this.tip,
    required this.onNext,
  });

  final String tip;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      color: theme.colorScheme.primaryContainer.withValues(alpha: 0.25),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    const Icon(
                      Icons.lightbulb_rounded,
                      color: AppColors.orange,
                      size: AppSizes.iconSm,
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Flexible(
                      child: Text(
                        'Food Rescue Tip',
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: AppColors.orange,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.refresh_rounded, size: AppSizes.iconSm),
                tooltip: 'Next tip',
                onPressed: onNext,
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            tip,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurface,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }
}
