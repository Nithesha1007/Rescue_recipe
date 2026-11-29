import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/constants/app_strings.dart';
import '../../../../core/domain/expiry_priority.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/expiry_disclaimer.dart';
import '../../../../core/widgets/freshness_ring.dart';
import '../../../../core/widgets/loading_skeleton.dart';
import '../../../../core/widgets/responsive_builder.dart';
import '../../../../core/widgets/voice_orb.dart';
import '../../../../core/widgets/wave_clipper.dart';
import '../../../ingredients/domain/entities/ingredient.dart';
import '../../../ingredients/presentation/cubit/inventory_cubit.dart';
import '../../../ingredients/presentation/cubit/inventory_state.dart';
import '../../../ingredients/presentation/widgets/add_ingredient_sheet.dart';
import '../../../recipes/presentation/cubit/rescue_suggestions_cubit.dart';
import '../../../recipes/presentation/cubit/rescue_suggestions_state.dart';
import '../../../recipes/presentation/widgets/ai_generate_sheet.dart';
import '../../../settings/presentation/cubit/settings_cubit.dart';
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
                  // 1. Kitchen Pulse Card (Replaces 4+2 stat tiles)
                  const _KitchenPulseCard(),
                  const SizedBox(height: 20), // 20dp between sections

                  // 2. Quick Actions: exactly 3 tiles (Add, Scan, Generate)
                  _QuickActionsRow(onAdd: _openAddSheet),
                  const SizedBox(height: 20),

                  // 3. Expiring Soon List
                  const _ExpiringSoonCardsSection(),
                  const SizedBox(height: 20),

                  // 4. Today's Rescue Mission Teaser
                  const _TodayRescueMissionTeaser(),
                  const SizedBox(height: 20),

                  // 5. Food Rescue Radar
                  const _RescueRadarCard(),
                  const SizedBox(height: 20),

                  // 6. Tip Card
                  _FoodWasteTipCard(
                    tip: _foodWasteTips[_tipIndex],
                    onNext: _nextTip,
                  ),
                  const SizedBox(height: 20),

                  // 7. Disclaimer
                  const ExpiryDisclaimer(),
                  const SizedBox(height: 88), // Clears bottom navigation bar cleanly
                ],
              ),
            ),
          ),
        ),
      ],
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
            colors: [tokens.heroStart, tokens.heroEnd],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            child: Column(
              children: [
                const SizedBox(height: AppSpacing.sm),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        greeting,
                        style: text.titleMedium?.copyWith(
                          color: tokens.onHero,
                          fontWeight: FontWeight.w600,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.settings_outlined),
                      color: tokens.onHero,
                      tooltip: 'Settings',
                      onPressed: () {
                        context.read<NavigationCubit>().select(NavTab.profile);
                      },
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'What food needs rescuing today?',
                  style: text.headlineSmall?.copyWith(
                    color: tokens.onHero,
                    fontWeight: FontWeight.bold,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.sm),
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
                const SizedBox(height: 48), // Clearance above wave edge
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 1. Kitchen Pulse Card: One rounded card (AppRadius.xl) with soft warm gradient surface,
/// hairline border, and 3 equal columns separated by vertical dividers.
class _KitchenPulseCard extends StatelessWidget {
  const _KitchenPulseCard();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final tokens = context.tokens;

    return BlocBuilder<InventoryCubit, InventoryState>(
      builder: (context, invState) {
        return BlocBuilder<RescueSuggestionsCubit, RescueSuggestionsState>(
          builder: (context, sugState) {
            if (invState is! InventoryLoaded && invState is! InventoryEmpty) {
              return Container(
                height: 110,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppRadius.xl),
                  border: Border.all(color: tokens.hairline),
                ),
                child: const LoadingSkeleton(
                  height: 110,
                  radius: AppRadius.xl,
                ),
              );
            }

            final items = invState is InventoryLoaded ? invState.items : <Ingredient>[];
            final today = DateTime.now();
            final todayDate = DateTime(today.year, today.month, today.day);

            final totalItems = items.length;
            final expiringSoon = items.where((i) {
              if (!i.status.isActive) return false;
              final p = i.priority(today: todayDate);
              return p == ExpiryPriority.critical || p == ExpiryPriority.high;
            }).length;

            final readyRecipes = sugState.cookableRecipesCount;

            return LayoutBuilder(
              builder: (ctx, constraints) {
                final isStacked = constraints.maxWidth < (96 * 3) || textScale > 1.3;

                return Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(AppRadius.xl),
                    border: Border.all(color: tokens.hairline),
                    gradient: LinearGradient(
                      colors: [
                        theme.colorScheme.surfaceContainerHigh.withValues(alpha: 0.95),
                        theme.colorScheme.surfaceContainer.withValues(alpha: 0.85),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.md,
                  ),
                  child: isStacked
                      ? Column(
                          children: [
                            _buildItem(
                              context: context,
                              icon: Icons.kitchen_rounded,
                              iconColor: AppColors.orange,
                              count: totalItems,
                              caption: 'in your kitchen',
                              onTap: () => context.read<NavigationCubit>().select(NavTab.kitchen),
                            ),
                            Divider(color: tokens.hairline, height: AppSpacing.md),
                            _buildItem(
                              context: context,
                              icon: Icons.timer_outlined,
                              iconColor: AppColors.critical,
                              count: expiringSoon,
                              caption: 'need action today',
                              hasPulsingDot: expiringSoon > 0,
                              onTap: () {
                                final nav = context.read<NavigationCubit>();
                                nav.select(NavTab.kitchen);
                              },
                            ),
                            Divider(color: tokens.hairline, height: AppSpacing.md),
                            _buildItem(
                              context: context,
                              icon: Icons.restaurant_menu_rounded,
                              iconColor: AppColors.low,
                              count: readyRecipes,
                              caption: 'you can cook',
                              onTap: () => context.read<NavigationCubit>().select(NavTab.recipes),
                            ),
                          ],
                        )
                      : IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(
                                child: _buildItem(
                                  context: context,
                                  icon: Icons.kitchen_rounded,
                                  iconColor: AppColors.orange,
                                  count: totalItems,
                                  caption: 'in your kitchen',
                                  onTap: () => context.read<NavigationCubit>().select(NavTab.kitchen),
                                ),
                              ),
                              VerticalDivider(
                                color: tokens.hairline,
                                width: 1,
                                thickness: 1,
                                indent: 6,
                                endIndent: 6,
                              ),
                              Expanded(
                                child: _buildItem(
                                  context: context,
                                  icon: Icons.timer_outlined,
                                  iconColor: AppColors.critical,
                                  count: expiringSoon,
                                  caption: 'need action today',
                                  hasPulsingDot: expiringSoon > 0,
                                  onTap: () => context.read<NavigationCubit>().select(NavTab.kitchen),
                                ),
                              ),
                              VerticalDivider(
                                color: tokens.hairline,
                                width: 1,
                                thickness: 1,
                                indent: 6,
                                endIndent: 6,
                              ),
                              Expanded(
                                child: _buildItem(
                                  context: context,
                                  icon: Icons.restaurant_menu_rounded,
                                  iconColor: AppColors.low,
                                  count: readyRecipes,
                                  caption: 'you can cook',
                                  onTap: () => context.read<NavigationCubit>().select(NavTab.recipes),
                                ),
                              ),
                            ],
                          ),
                        ),
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _buildItem({
    required BuildContext context,
    required IconData icon,
    required Color iconColor,
    required int count,
    required String caption,
    bool hasPulsingDot = false,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    final text = theme.textTheme;

    return InkWell(
      onTap: () {
        HapticFeedback.lightImpact();
        onTap();
      },
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: iconColor.withValues(alpha: 0.15),
                  ),
                  child: Icon(icon, size: 16, color: iconColor),
                ),
                if (hasPulsingDot) ...[
                  const SizedBox(width: 4),
                  Container(
                    width: 7,
                    height: 7,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.critical,
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 4),
            TweenAnimationBuilder<int>(
              tween: IntTween(begin: 0, end: count),
              duration: AppDurations.normal,
              builder: (ctx, val, _) {
                return Text(
                  '$val',
                  style: text.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    fontFamily: AppTypography.headingFont,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                );
              },
            ),
            const SizedBox(height: 2),
            Text(
              caption,
              style: AppTypography.cardMicro.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

/// 2. Quick Actions: Exactly 3 equal tiles in one row: Add, Scan, Generate.
/// 56dp squircle container, vertical gradient, subtle shadow, hairline border, press-scale animation.
class _QuickActionsRow extends StatelessWidget {
  const _QuickActionsRow({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _QuickActionTile(
            icon: Icons.add_circle,
            label: 'Add',
            gradientStart: AppColors.actionAddStart,
            gradientEnd: AppColors.actionAddEnd,
            onTap: onAdd,
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: _QuickActionTile(
            icon: Icons.photo_camera_rounded,
            label: 'Scan',
            gradientStart: AppColors.actionScanStart,
            gradientEnd: AppColors.actionScanEnd,
            onTap: () => ScanIngredientsSheet.show(context),
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: _QuickActionTile(
            icon: Icons.auto_awesome,
            label: 'Generate',
            gradientStart: AppColors.actionGenerateStart,
            gradientEnd: AppColors.actionGenerateEnd,
            onTap: () => AiGenerateSheet.show(context),
          ),
        ),
      ],
    );
  }
}

class _QuickActionTile extends StatefulWidget {
  const _QuickActionTile({
    required this.icon,
    required this.label,
    required this.gradientStart,
    required this.gradientEnd,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color gradientStart;
  final Color gradientEnd;
  final VoidCallback onTap;

  @override
  State<_QuickActionTile> createState() => _QuickActionTileState();
}

class _QuickActionTileState extends State<_QuickActionTile> {
  double _scale = 1.0;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final text = context.text;

    return GestureDetector(
      onTapDown: (_) => setState(() => _scale = 0.95),
      onTapUp: (_) {
        setState(() => _scale = 1.0);
        HapticFeedback.lightImpact();
        widget.onTap();
      },
      onTapCancel: () => setState(() => _scale = 1.0),
      child: AnimatedScale(
        scale: _scale,
        duration: const Duration(milliseconds: 120),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.md, horizontal: 4),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(color: tokens.hairline),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16), // squircle
                  gradient: LinearGradient(
                    colors: [widget.gradientStart, widget.gradientEnd],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: widget.gradientStart.withValues(alpha: 0.25),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Icon(widget.icon, color: AppColors.white, size: 28),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                widget.label,
                style: text.labelMedium?.copyWith(fontWeight: FontWeight.bold),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RescueRadarCard extends StatelessWidget {
  const _RescueRadarCard();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;

    return BlocBuilder<InventoryCubit, InventoryState>(
      builder: (context, state) {
        if (state is! InventoryLoaded || state.items.isEmpty) {
          return const SizedBox.shrink();
        }

        final today = DateTime.now();
        final criticalCount = state.items.where((i) => i.status.isActive && i.priority(today: today) == ExpiryPriority.critical).length;
        final highCount = state.items.where((i) => i.status.isActive && i.priority(today: today) == ExpiryPriority.high).length;

        final isUrgent = (criticalCount + highCount) > 0;

        return AppCard(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isUrgent
                      ? AppColors.orange.withValues(alpha: 0.15)
                      : AppColors.low.withValues(alpha: 0.15),
                ),
                child: Icon(
                  Icons.radar_rounded,
                  color: isUrgent ? AppColors.orange : AppColors.low,
                  size: 24,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Rescue Radar',
                      style: text.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isUrgent
                          ? '$criticalCount urgent item(s) detected. Prioritize recipes that cook them today!'
                          : 'All kitchen ingredients are in safe windows. Keep tracking freshness.',
                      style: text.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                    ),
                  ],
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
                    child: Text(
                      "Today's Rescue Mission",
                      style: text.labelLarge?.copyWith(
                        color: AppColors.orange,
                        fontWeight: FontWeight.bold,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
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
            Builder(
              builder: (context) {
                final scale = MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 2.2);
                final cardHeight = 120.0 + (scale - 1.0) * 56.0;
                return SizedBox(
                  height: cardHeight,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: expiringItems.length,
                    separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.sm),
                    itemBuilder: (ctx, idx) {
                      final item = expiringItems[idx];
                      final days = item.daysLeft(today: today);

                      return Container(
                        width: 280,
                        height: cardHeight,
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surface,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      border: Border.all(color: context.tokens.hairline),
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
                                    context.read<RescueSuggestionsCubit>().toggleFocusIngredient(item.name);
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
            );
              },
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
