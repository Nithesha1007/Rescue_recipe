import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_page_scaffold.dart';
import '../../../../core/widgets/error_state.dart';
import '../../../../core/widgets/expiry_disclaimer.dart';
import '../../../../core/widgets/icon_badge.dart';
import '../../../../core/widgets/loading_skeleton.dart';
import '../../../../core/widgets/section_header.dart';
import '../../../../core/widgets/staggered_entry.dart';
import '../../../../core/widgets/weekly_bar_chart.dart';
import '../../../ingredients/presentation/widgets/ingredient_visual.dart';
import '../../../settings/presentation/cubit/settings_cubit.dart';
import '../../../shell/presentation/cubit/navigation_cubit.dart';
import '../../domain/entities/achievement.dart';
import '../../domain/entities/insights_summary.dart';
import '../cubit/insights_cubit.dart';
import '../cubit/insights_state.dart';

String _daysLabel(int n) => '$n ${n == 1 ? 'day' : 'days'}';

class InsightsPage extends StatefulWidget {
  const InsightsPage({super.key});

  @override
  State<InsightsPage> createState() => _InsightsPageState();
}

class _InsightsPageState extends State<InsightsPage> {
  final GlobalKey _shareCardKey = GlobalKey();

  static const List<String> _levels = [
    'Seedling',
    'Sprout',
    'Home Cook',
    'Chef',
    'Rescue Hero',
  ];

  @override
  void initState() {
    super.initState();
    context.read<InsightsCubit>().loadInsights();
  }

  void _showShareModal(BuildContext context, InsightsSummary summary, String currency) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final theme = Theme.of(ctx);
        final text = theme.textTheme;

        return Container(
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
          ),
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.outlineVariant,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Share Your Impact',
                  style: text.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Inspire your family and friends to reduce food waste!',
                  style: text.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.lg),
                RepaintBoundary(
                  key: _shareCardKey,
                  child: Container(
                    padding: const EdgeInsets.all(AppSpacing.xl),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [AppColors.forest, AppColors.forestMid],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(AppRadius.lg),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.forest.withValues(alpha: 0.3),
                          blurRadius: 16,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(6),
                                  decoration: BoxDecoration(
                                    color: AppColors.orange,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: const Icon(Icons.eco_rounded, color: AppColors.white, size: 20),
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                const Text(
                                  'RescueRecipe',
                                  style: AppTypography.shareTitle,
                                ),
                              ],
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: AppColors.white.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(AppRadius.pill),
                              ),
                              child: Text(
                                summary.levelName,
                                style: AppTypography.shareBadge,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.xl),
                        Text(
                          '${summary.rescuedCount}',
                          style: AppTypography.shareCount,
                        ),
                        const Text(
                          'Ingredients Rescued',
                          style: AppTypography.shareSubtitle,
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            Column(
                              children: [
                                Text(
                                  '$currency${summary.estimatedMoneySaved.toStringAsFixed(0)}',
                                  style: AppTypography.shareStatNum,
                                ),
                                const Text(
                                  'Saved (Estimated)',
                                  style: AppTypography.shareStatLabel,
                                ),
                              ],
                            ),
                            Container(width: 1, height: 32, color: AppColors.white.withValues(alpha: 0.2)),
                            Column(
                              children: [
                                Text(
                                  _daysLabel(summary.currentStreak),
                                  style: AppTypography.shareStatOrange,
                                ),
                                const Text(
                                  'Rescue Streak',
                                  style: AppTypography.shareStatLabel,
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.md),
                        const Text(
                          'Speak Your Ingredients. Rescue Your Food. Reduce Food Waste.',
                          textAlign: TextAlign.center,
                          style: AppTypography.shareTagline,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
                AppButton(
                  label: 'Share Summary',
                  icon: Icons.share_rounded,
                  onPressed: () {
                    Navigator.pop(ctx);
                    final textMessage =
                        'I rescued ${summary.rescuedCount} food items and saved an estimated $currency${summary.estimatedMoneySaved.toStringAsFixed(0)} with RescueRecipe!';
                    SharePlus.instance.share(ShareParams(text: textMessage));
                  },
                ),
                const SizedBox(height: AppSpacing.md),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showAchievementDetails(BuildContext context, Achievement achievement) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final theme = Theme.of(ctx);
        final text = theme.textTheme;

        return Container(
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
          ),
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.outlineVariant,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                CircleAvatar(
                  radius: 36,
                  backgroundColor: achievement.isUnlocked
                      ? AppColors.orange.withValues(alpha: 0.15)
                      : theme.colorScheme.outlineVariant.withValues(alpha: 0.2),
                  child: Icon(
                    _achievementIcon(achievement.id),
                    size: 40,
                    color: achievement.isUnlocked ? AppColors.orange : theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  achievement.title,
                  style: text.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  achievement.description,
                  style: text.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.lg),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: AppSpacing.sm,
                    children: [
                      Text('Status', style: text.labelMedium),
                      Text(
                        achievement.isUnlocked ? 'Unlocked' : 'In Progress (${achievement.progressHint})',
                        style: text.labelMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: achievement.isUnlocked ? AppColors.low : AppColors.orange,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                AppButton(
                  label: 'Close',
                  variant: AppButtonVariant.outlined,
                  onPressed: () => Navigator.pop(ctx),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppPageScaffold(
      title: 'Impact & Insights',
      padding: EdgeInsets.zero,
      body: BlocBuilder<InsightsCubit, InsightsState>(
        builder: (context, state) {
          return switch (state.status) {
            InsightsStatus.initial || InsightsStatus.loading => const Padding(
                padding: EdgeInsets.all(AppSpacing.lg),
                child: LoadingSkeletonList(count: 4),
              ),
            InsightsStatus.error => ErrorState(
                message: state.errorMessage ?? 'Failed to load insights.',
                onRetry: () => context.read<InsightsCubit>().loadInsights(),
              ),
            InsightsStatus.empty => _buildEmptyState(context),
            InsightsStatus.loaded => _buildLoadedState(context, state),
          };
        },
      ),
    );
  }

  // ───────────────────────── EMPTY STATE ─────────────────────────

  Widget _buildEmptyState(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return SingleChildScrollView(
      padding: EdgeInsets.symmetric(
        horizontal: AppPageScaffold.horizontalPadding(width),
        vertical: AppSpacing.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          StaggeredEntry(index: 0, child: _buildEmptyHero(context)),
          const SizedBox(height: AppSpacing.lg),
          StaggeredEntry(index: 1, child: _buildHowItWorksCard(context)),
          const SizedBox(height: AppSpacing.lg),
          StaggeredEntry(index: 2, child: _buildGhostChartCard(context)),
          const SizedBox(height: AppSpacing.lg),
          StaggeredEntry(index: 3, child: _buildLockedBadgesPreview(context)),
          const SizedBox(height: AppSpacing.lg),
          const ExpiryDisclaimer(),
          const SizedBox(height: AppSpacing.xl),
        ],
      ),
    );
  }

  Widget _buildEmptyHero(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tokens = context.tokens;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.orange.withValues(alpha: 0.12),
            scheme.surfaceContainerLow,
          ],
        ),
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: tokens.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SizedBox(
                width: 48,
                height: 48,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    CircularProgressIndicator(
                      value: 0.0,
                      strokeWidth: 4,
                      backgroundColor: scheme.outlineVariant.withValues(alpha: 0.4),
                      valueColor: const AlwaysStoppedAnimation<Color>(AppColors.orange),
                    ),
                    const _AnimatedIntCount(
                      target: 0,
                      suffix: '%',
                      style: AppTypography.chipLabel,
                      color: AppColors.orangeDark,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  'Your impact starts here',
                  style: AppTypography.insightsHeroTitle.copyWith(
                    color: scheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Cook a rescue recipe or mark an item as used to log your first rescue.',
            style: AppTypography.insightsBody.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, AppSizes.insightsGoKitchenHeight),
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            ),
            icon: const Icon(Icons.kitchen_rounded, size: AppSizes.iconSm),
            label: const FittedBox(
              fit: BoxFit.scaleDown,
              child: Text('Go to My Kitchen', maxLines: 1),
            ),
            onPressed: () {
              context.read<NavigationCubit>().select(NavTab.kitchen);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildHowItWorksCard(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    const steps = [
      (
        icon: Icons.mic_rounded,
        title: 'Add food',
        subtitle: 'Speak or type items and expiry.',
      ),
      (
        icon: Icons.restaurant_rounded,
        title: 'Cook recipes',
        subtitle: 'Use items expiring first.',
      ),
      (
        icon: Icons.local_fire_department_rounded,
        title: 'Build streak',
        subtitle: 'Track weekly food rescued.',
      ),
    ];

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const IconBadge(
                icon: Icons.auto_awesome_rounded,
                isPremium: true,
                size: 36,
                iconSize: 18,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  'How it works',
                  style: AppTypography.sectionTitle.copyWith(
                    color: scheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          LayoutBuilder(
            builder: (context, constraints) {
              final stackRows =
                  constraints.maxWidth < AppSizes.insightsHowItWorksMinWidth ||
                      textScale > 1.1;
              if (stackRows) {
                return Column(
                  children: [
                    for (int i = 0; i < steps.length; i++)
                      _timelineStepRow(
                        context,
                        stepNumber: i + 1,
                        title: steps[i].title,
                        subtitle: steps[i].subtitle,
                        showLineBelow: i < steps.length - 1,
                      ),
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (int i = 0; i < steps.length; i++) ...[
                    Expanded(
                      child: Column(
                        children: [
                          IconBadge(icon: steps[i].icon, isPremium: true),
                          const SizedBox(height: AppSpacing.sm),
                          Text(
                            steps[i].title,
                            textAlign: TextAlign.center,
                            style: AppTypography.insightsStepTitle.copyWith(
                              color: scheme.onSurface,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            steps[i].subtitle,
                            textAlign: TextAlign.center,
                            style: AppTypography.insightsStepCaption.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (i < steps.length - 1) const SizedBox(width: AppSpacing.sm),
                  ],
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _timelineStepRow(
    BuildContext context, {
    required int stepNumber,
    required String title,
    required String subtitle,
    required bool showLineBelow,
  }) {
    final scheme = Theme.of(context).colorScheme;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Column(
          children: [
            Container(
              width: 28,
              height: 28,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.orange.withValues(alpha: 0.14),
                border: Border.all(
                  color: AppColors.orange.withValues(alpha: 0.45),
                ),
              ),
              child: Text(
                '$stepNumber',
                style: AppTypography.chipLabel.copyWith(
                  color: AppColors.orangeDark,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (showLineBelow)
              Container(
                width: 2,
                height: 22,
                margin: const EdgeInsets.symmetric(vertical: 3),
                color: AppColors.orange.withValues(alpha: 0.25),
              ),
          ],
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 3, bottom: AppSpacing.sm),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTypography.insightsStepTitle.copyWith(
                    color: scheme.onSurface,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: AppTypography.insightsStepCaption.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildGhostChartCard(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final now = DateTime.now();
    final previewItems = <WeeklyBarChartItem>[
      WeeklyBarChartItem(dayLabel: 'Mon', rescuedCount: 2, usedCount: 1, discardedCount: 0, date: now),
      WeeklyBarChartItem(dayLabel: 'Tue', rescuedCount: 3, usedCount: 2, discardedCount: 0, date: now),
      WeeklyBarChartItem(dayLabel: 'Wed', rescuedCount: 1, usedCount: 2, discardedCount: 0, date: now),
      WeeklyBarChartItem(dayLabel: 'Thu', rescuedCount: 4, usedCount: 1, discardedCount: 0, date: now),
      WeeklyBarChartItem(dayLabel: 'Fri', rescuedCount: 2, usedCount: 1, discardedCount: 0, date: now),
      WeeklyBarChartItem(dayLabel: 'Sat', rescuedCount: 3, usedCount: 2, discardedCount: 0, date: now),
      WeeklyBarChartItem(dayLabel: 'Sun', rescuedCount: 2, usedCount: 1, discardedCount: 0, date: now),
    ];

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: [
              Text(
                'Weekly activity',
                style: AppTypography.sectionTitle.copyWith(
                  color: theme.colorScheme.onSurface,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: 2,
                ),
                decoration: BoxDecoration(
                  color: AppColors.orange.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Text(
                  'Preview',
                  style: text.labelSmall?.copyWith(
                    color: AppColors.orangeDark,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          WeeklyBarChart(items: previewItems, height: 132, isPreview: true),
          Text(
            'Sample preview — your real activity appears here after your first rescue.',
            style: text.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLockedBadgesPreview(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    const badges = <(String, String)>[
      ('first_rescue', 'First rescue'),
      ('3_day_streak', '3-day streak'),
      ('voice_chef', 'Voice chef'),
    ];

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const IconBadge(
                icon: Icons.emoji_events_outlined,
                isPremium: true,
                size: 36,
                iconSize: 18,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  'Achievements',
                  style: AppTypography.sectionTitle.copyWith(
                    color: theme.colorScheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final b in badges)
                Expanded(
                  child: Column(
                    children: [
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          IconBadge(
                            icon: _achievementIcon(b.$1),
                            isCircle: true,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                          Positioned(
                            right: -2,
                            bottom: -2,
                            child: Container(
                              padding: const EdgeInsets.all(2),
                              decoration: BoxDecoration(
                                color: theme.colorScheme.surface,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: context.tokens.hairline,
                                ),
                              ),
                              child: Icon(
                                Icons.lock_outline_rounded,
                                size: 11,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        b.$2,
                        textAlign: TextAlign.center,
                        style: text.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        'Locked',
                        textAlign: TextAlign.center,
                        style: AppTypography.cardMicro.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  // ───────────────────────── LOADED STATE ─────────────────────────

  Widget _buildLoadedState(BuildContext context, InsightsState state) {
    final summary = state.summary;
    if (summary == null) return const SizedBox.shrink();

    final currency = context.watch<SettingsCubit>().state.preferences.currencySymbol;
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final width = MediaQuery.sizeOf(context).width;

    return RefreshIndicator(
      onRefresh: () => context.read<InsightsCubit>().loadInsights(),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.symmetric(
          horizontal: AppPageScaffold.horizontalPadding(width),
          vertical: AppSpacing.sm,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            StaggeredEntry(
              index: 0,
              child: _buildHeroSummaryCard(context, summary, currency),
            ),
            const SizedBox(height: AppSpacing.lg),

            // 2x2 Bento Stats Grid
            StaggeredEntry(
              index: 1,
              child: _BentoStatsGrid(
                items: [
                  _BentoStatData(
                    icon: Icons.eco_rounded,
                    tint: AppColors.low,
                    intValue: summary.rescuedCount,
                    label: 'Rescued',
                  ),
                  _BentoStatData(
                    icon: Icons.check_circle_outline_rounded,
                    tint: AppColors.orange,
                    intValue: summary.usedCount,
                    label: 'Used',
                  ),
                  _BentoStatData(
                    icon: Icons.delete_outline_rounded,
                    tint: AppColors.critical,
                    intValue: summary.discardedCount,
                    label: 'Discarded',
                  ),
                  _BentoStatData(
                    icon: Icons.savings_outlined,
                    tint: AppColors.forestMid,
                    intValue: summary.estimatedMoneySaved.round(),
                    prefix: currency,
                    label: 'Saved (est.)',
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),

            // Wide Streak Bento Tile
            StaggeredEntry(
              index: 2,
              child: _buildStreakCalendarCard(context, summary),
            ),
            const SizedBox(height: AppSpacing.lg),

            // Weekly Chart Card
            StaggeredEntry(
              index: 3,
              child: _WeeklyActivityCard(summary: summary),
            ),
            const SizedBox(height: AppSpacing.lg),

            // Level Ladder (5 nodes)
            StaggeredEntry(
              index: 4,
              child: _buildLevelLadderCard(context, summary),
            ),
            const SizedBox(height: AppSpacing.lg),

            // Achievements Horizontal Carousel
            if (summary.achievements.isNotEmpty) ...[
              const SectionHeader(
                icon: Icons.emoji_events_rounded,
                premiumIcon: true,
                title: 'Achievements',
                subtitle: 'Illustrative milestones to aim for',
              ),
              const SizedBox(height: AppSpacing.xs),
              StaggeredEntry(
                index: 5,
                child: _buildAchievementsCarousel(context, summary.achievements),
              ),
              const SizedBox(height: AppSpacing.lg),
            ],

            if (summary.topRescuedIngredients.isNotEmpty) ...[
              const SectionHeader(
                icon: Icons.eco_rounded,
                premiumIcon: true,
                title: 'Top Rescued Foods',
                subtitle: 'Ingredients you saved most often from going to waste',
              ),
              const SizedBox(height: AppSpacing.xs),
              StaggeredEntry(
                index: 6,
                child: _buildTopRescuedCard(context, summary),
              ),
              const SizedBox(height: AppSpacing.lg),
            ],

            if (summary.wasteWatchList.isNotEmpty) ...[
              const SectionHeader(
                icon: Icons.warning_amber_rounded,
                premiumIcon: true,
                title: 'Waste Watch',
                subtitle: 'Items discarded most often with preservation tips',
              ),
              const SizedBox(height: AppSpacing.xs),
              StaggeredEntry(
                index: 7,
                child: _buildWasteWatchCard(context, summary),
              ),
              const SizedBox(height: AppSpacing.lg),
            ],

            StaggeredEntry(
              index: 8,
              child: _buildMoneySavedAndShareCard(context, summary, currency),
            ),
            if (summary.unpricedRescuedCount > 0) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                '* ${summary.unpricedRescuedCount} rescued item(s) had no price estimate and were excluded from the money total.',
                style: text.labelSmall?.copyWith(
                  fontStyle: FontStyle.italic,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.lg),

            const ExpiryDisclaimer(),
            const SizedBox(height: AppSpacing.xl),
          ],
        ),
      ),
    );
  }

  Widget _buildHeroSummaryCard(
    BuildContext context,
    InsightsSummary summary,
    String currency,
  ) {
    final text = Theme.of(context).textTheme;
    final diff = summary.weekOverWeekDiff;
    final n = summary.rescuedThisWeek;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.forest, AppColors.forestMid],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Weekly Overview',
                  style: text.labelMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: AppColors.white.withValues(alpha: 0.85),
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.share_outlined, color: AppColors.white),
                tooltip: 'Share Impact',
                constraints: const BoxConstraints.tightFor(width: 40, height: 40),
                padding: EdgeInsets.zero,
                onPressed: () => _showShareModal(context, summary, currency),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          LayoutBuilder(
            builder: (context, constraints) {
              final narrow = constraints.maxWidth < 270;
              final ring = SizedBox(
                width: 92,
                height: 92,
                child: TweenAnimationBuilder<double>(
                  tween: Tween<double>(
                    begin: disableAnimations ? summary.levelProgress : 0,
                    end: summary.levelProgress,
                  ),
                  duration: disableAnimations ? Duration.zero : AppDurations.slow,
                  curve: Curves.easeOutCubic,
                  builder: (context, value, _) {
                    return Stack(
                      alignment: Alignment.center,
                      children: [
                        SizedBox(
                          width: 92,
                          height: 92,
                          child: CircularProgressIndicator(
                            value: value.clamp(0.04, 1.0),
                            strokeWidth: 7,
                            strokeCap: StrokeCap.round,
                            backgroundColor: AppColors.white.withValues(alpha: 0.18),
                            valueColor: const AlwaysStoppedAnimation<Color>(AppColors.orange),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(10),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              summary.levelName,
                              maxLines: 1,
                              textAlign: TextAlign.center,
                              style: text.labelMedium?.copyWith(
                                color: AppColors.white,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              );

              final info = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      _AnimatedIntCount(
                        target: n,
                        style: AppTypography.bigNumber,
                        color: AppColors.white,
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Expanded(
                        child: Text(
                          'rescued this week',
                          style: text.titleSmall?.copyWith(
                            color: AppColors.white.withValues(alpha: 0.9),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'This week you rescued $n ${n == 1 ? 'item' : 'items'}',
                    style: AppTypography.insightsBody.copyWith(
                      color: AppColors.white.withValues(alpha: 0.85),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.white.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          diff >= 0 ? Icons.trending_up_rounded : Icons.trending_down_rounded,
                          size: 14,
                          color: AppColors.white,
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              diff >= 0 ? '+$diff vs last week' : '$diff vs last week',
                              maxLines: 1,
                              style: AppTypography.insightsStepCaption.copyWith(
                                fontWeight: FontWeight.w600,
                                color: AppColors.white,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              );

              if (narrow) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(child: ring),
                    const SizedBox(height: AppSpacing.md),
                    info,
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  ring,
                  const SizedBox(width: AppSpacing.md),
                  Expanded(child: info),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildStreakCalendarCard(BuildContext context, InsightsSummary summary) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final days = summary.streakCalendar28Days;
    const dayLabels = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: [
              Text(
                'Streak',
                style: text.titleMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.local_fire_department_rounded, color: AppColors.critical, size: 20),
                  const SizedBox(width: 4),
                  Text(
                    _daysLabel(summary.currentStreak),
                    style: text.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: AppColors.critical,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Best streak: ${_daysLabel(summary.bestStreak)} (Illustrative)',
            style: text.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: AppSpacing.sm),

          Row(
            children: [
              for (final d in dayLabels)
                Expanded(
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(d, maxLines: 1, style: AppTypography.badgeTiny),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          LayoutBuilder(
            builder: (context, constraints) {
              final cell = constraints.maxWidth / 7;
              final size = (cell - 10).clamp(12.0, 20.0);

              return Column(
                children: [
                  for (var row = 0; row < 4; row++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        children: [
                          for (var col = 0; col < 7; col++)
                            Expanded(
                              child: Center(
                                child: Builder(
                                  builder: (context) {
                                    final index = row * 7 + col;
                                    final isActive =
                                        index < days.length && days[index];
                                    return Container(
                                      width: size,
                                      height: size,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: isActive
                                            ? AppColors.low
                                            : theme.colorScheme.outlineVariant
                                                .withValues(alpha: 0.35),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildLevelLadderCard(BuildContext context, InsightsSummary summary) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;
    final currentIndex = _levels.indexOf(summary.levelName).clamp(0, _levels.length - 1);
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpacing.sm,
            children: [
              Text(
                'Level ladder',
                style: AppTypography.sectionTitle.copyWith(color: scheme.onSurface),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 2),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  border: Border.all(color: context.tokens.hairline),
                ),
                child: Text(
                  'Illustrative',
                  style: text.labelSmall?.copyWith(color: scheme.onSurfaceVariant),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (int i = 0; i < _levels.length; i++) ...[
                Expanded(
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Container(
                              height: 2,
                              color: i == 0
                                  ? Colors.transparent
                                  : (i <= currentIndex
                                      ? AppColors.orange
                                      : scheme.outlineVariant.withValues(alpha: 0.45)),
                            ),
                          ),
                          AnimatedContainer(
                            duration: disableAnimations ? Duration.zero : AppDurations.fast,
                            width: i == currentIndex ? 22 : 14,
                            height: i == currentIndex ? 22 : 14,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: i <= currentIndex
                                  ? AppColors.orange
                                  : scheme.surfaceContainerHighest,
                              border: Border.all(
                                color: i <= currentIndex
                                    ? AppColors.orangeDark
                                    : scheme.outlineVariant,
                                width: i == currentIndex ? 2 : 1,
                              ),
                              boxShadow: i == currentIndex && !disableAnimations
                                  ? [
                                      BoxShadow(
                                        color: AppColors.orange.withValues(alpha: 0.45),
                                        blurRadius: 10,
                                        spreadRadius: 2,
                                      ),
                                    ]
                                  : null,
                            ),
                          ),
                          Expanded(
                            child: Container(
                              height: 2,
                              color: i == _levels.length - 1
                                  ? Colors.transparent
                                  : (i < currentIndex
                                      ? AppColors.orange
                                      : scheme.outlineVariant.withValues(alpha: 0.45)),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        _levels[i],
                        textAlign: TextAlign.center,
                        style: AppTypography.cardMicro.copyWith(
                          color: i == currentIndex
                              ? AppColors.orangeDark
                              : scheme.onSurfaceVariant,
                          fontWeight: i == currentIndex ? FontWeight.w700 : FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAchievementsCarousel(
    BuildContext context,
    List<Achievement> achievements,
  ) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (int i = 0; i < achievements.length; i++) ...[
              SizedBox(
                width: 172,
                child: _buildAchievementCarouselCard(context, achievements[i]),
              ),
              if (i < achievements.length - 1) const SizedBox(width: AppSpacing.md),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildAchievementCarouselCard(BuildContext context, Achievement a) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;
    final hint = _hintOf(a);
    final ratio = _progressRatio(a);

    return Semantics(
      button: true,
      label: '${a.title}. ${a.isUnlocked ? 'Unlocked' : hint}',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _showAchievementDetails(context, a),
        child: AppCard(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          IconBadge(
                            icon: _achievementIcon(a.id),
                            size: 36,
                            iconSize: 18,
                            color: a.isUnlocked
                                ? AppColors.orange
                                : scheme.onSurfaceVariant,
                          ),
                          if (!a.isUnlocked)
                            Positioned(
                              right: -3,
                              bottom: -3,
                              child: Container(
                                padding: const EdgeInsets.all(2),
                                decoration: BoxDecoration(
                                  color: scheme.surface,
                                  shape: BoxShape.circle,
                                  border: Border.all(color: context.tokens.hairline),
                                ),
                                child: Icon(
                                  Icons.lock_outline_rounded,
                                  size: 11,
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                        ],
                      ),
                      if (a.isUnlocked)
                        const Icon(Icons.check_circle_rounded, color: AppColors.low, size: 18),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    a.title,
                    maxLines: 2,
                    style: text.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: a.isUnlocked ? scheme.onSurface : scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: AppSpacing.md),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                    child: LinearProgressIndicator(
                      value: ratio,
                      minHeight: 5,
                      backgroundColor: scheme.outlineVariant.withValues(alpha: 0.3),
                      valueColor: AlwaysStoppedAnimation<Color>(
                        a.isUnlocked ? AppColors.low : scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    a.isUnlocked ? 'Unlocked' : (hint.isEmpty ? 'Locked' : hint),
                    style: AppTypography.cardMicro.copyWith(
                      color: a.isUnlocked ? AppColors.low : scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopRescuedCard(BuildContext context, InsightsSummary summary) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final maxCount = summary.topRescuedIngredients.first.count;

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.cardPadding),
      child: Column(
        children: summary.topRescuedIngredients.map((item) {
          final ratio = maxCount > 0 ? (item.count / maxCount).clamp(0.1, 1.0) : 1.0;
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
            child: Row(
              children: [
                IngredientVisual(name: item.name, size: 36),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  flex: 3,
                  child: Text(
                    item.name,
                    style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  flex: 3,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                    child: LinearProgressIndicator(
                      value: ratio,
                      minHeight: 8,
                      backgroundColor: theme.colorScheme.outlineVariant.withValues(alpha: 0.3),
                      valueColor: const AlwaysStoppedAnimation<Color>(AppColors.lime),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  '${item.count}',
                  style: text.labelMedium?.copyWith(fontWeight: FontWeight.bold),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildWasteWatchCard(BuildContext context, InsightsSummary summary) {
    final theme = Theme.of(context);
    final text = theme.textTheme;

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.cardPadding),
      child: Column(
        children: summary.wasteWatchList.map((item) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                IngredientVisual(name: item.name, size: 36),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        spacing: AppSpacing.sm,
                        children: [
                          Text(
                            item.name,
                            style: text.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                          ),
                          Text(
                            '${item.count} discarded',
                            style: text.labelSmall?.copyWith(color: AppColors.critical),
                          ),
                        ],
                      ),
                      if (item.tip != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          item.tip!,
                          style: text.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  /// progressHint looks like "2 of 5". Returns 0..1 (1 when unlocked).
  double _progressRatio(Achievement a) {
    if (a.isUnlocked) return 1;
    final match = RegExp(r'(\d+)\s*of\s*(\d+)').firstMatch(_hintOf(a));
    if (match == null) return 0;
    final done = int.parse(match.group(1)!);
    final total = int.parse(match.group(2)!);
    return total == 0 ? 0 : (done / total).clamp(0.0, 1.0);
  }

  String _hintOf(Achievement a) {
    final raw = a.progressHint.toString();
    return raw == 'null' ? '' : raw;
  }

  Widget _buildMoneySavedAndShareCard(
    BuildContext context,
    InsightsSummary summary,
    String currency,
  ) {
    final theme = Theme.of(context);
    final text = theme.textTheme;

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.cardPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const IconBadge(
                icon: Icons.info_outline_rounded,
                size: 32,
                iconSize: 16,
                radius: 10,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  'Savings are estimates',
                  style: text.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
              TextButton(
                onPressed: () {
                  context.read<NavigationCubit>().select(NavTab.profile);
                },
                child: const FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text('Adjust', maxLines: 1),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Based on typical ingredient prices or your own value per item. Change currency and values in Profile.',
            style: AppTypography.insightsBody.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          AppButton(
            label: 'Share impact card',
            icon: Icons.share_rounded,
            variant: AppButtonVariant.tonal,
            expand: true,
            onPressed: () => _showShareModal(context, summary, currency),
          ),
        ],
      ),
    );
  }

  IconData _achievementIcon(String id) {
    return switch (id) {
      'first_rescue' => Icons.eco_rounded,
      'rescue_rookie' => Icons.workspace_premium_rounded,
      '3_day_streak' => Icons.local_fire_department_rounded,
      '7_day_streak' => Icons.whatshot_rounded,
      'zero_waste_week' => Icons.verified_rounded,
      'voice_chef' => Icons.record_voice_over_rounded,
      'pantry_hero' => Icons.shield_rounded,
      _ => Icons.emoji_events_rounded,
    };
  }
}

class _AnimatedIntCount extends StatelessWidget {
  const _AnimatedIntCount({
    required this.target,
    required this.style,
    required this.color,
    this.prefix = '',
    this.suffix = '',
  });

  final int target;
  final TextStyle style;
  final Color color;
  final String prefix;
  final String suffix;

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    if (disableAnimations) {
      return Text('$prefix$target$suffix', style: style.copyWith(color: color), maxLines: 1);
    }

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0.0, end: target.toDouble()),
      duration: AppDurations.slow,
      curve: Curves.easeOutCubic,
      builder: (context, value, _) {
        return Text(
          '$prefix${value.round()}$suffix',
          maxLines: 1,
          style: style.copyWith(color: color),
        );
      },
    );
  }
}

class _BentoStatData {
  const _BentoStatData({
    required this.icon,
    required this.tint,
    required this.intValue,
    required this.label,
    this.prefix = '',
  });

  final IconData icon;
  final Color tint;
  final int intValue;
  final String label;
  final String prefix;
}

class _BentoStatsGrid extends StatelessWidget {
  const _BentoStatsGrid({required this.items});

  final List<_BentoStatData> items;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(child: _BentoStatTile(data: items[0])),
            const SizedBox(width: AppSpacing.md),
            Expanded(child: _BentoStatTile(data: items[1])),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: [
            Expanded(child: _BentoStatTile(data: items[2])),
            const SizedBox(width: AppSpacing.md),
            Expanded(child: _BentoStatTile(data: items[3])),
          ],
        ),
      ],
    );
  }
}

class _BentoStatTile extends StatelessWidget {
  const _BentoStatTile({required this.data});

  final _BentoStatData data;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;

    return Semantics(
      container: true,
      label: '${data.label}: ${data.prefix}${data.intValue}',
      excludeSemantics: true,
      child: AppCard(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: data.tint.withValues(alpha: 0.14),
              ),
              child: Icon(data.icon, size: 18, color: data.tint),
            ),
            const SizedBox(height: AppSpacing.sm),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: _AnimatedIntCount(
                target: data.intValue,
                prefix: data.prefix,
                style: AppTypography.bigNumber,
                color: scheme.onSurface,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              data.label,
              maxLines: 1,
              style: text.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WeeklyActivityCard extends StatefulWidget {
  const _WeeklyActivityCard({
    required this.summary,
  });

  final InsightsSummary summary;

  @override
  State<_WeeklyActivityCard> createState() => _WeeklyActivityCardState();
}

class _WeeklyActivityCardState extends State<_WeeklyActivityCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final rescued = widget.summary.rescuedThisWeek;

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: true,
            label: _expanded ? 'Hide weekly chart' : 'Show weekly chart',
            child: InkWell(
              borderRadius: BorderRadius.circular(AppRadius.md),
              onTap: () => setState(() => _expanded = !_expanded),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            'Weekly activity',
                            style: text.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                          ),
                          Text(
                            '$rescued rescued this week · ${_expanded ? 'hide' : 'view'} chart',
                            style: text.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    AnimatedRotation(
                      turns: _expanded ? 0.5 : 0,
                      duration: const Duration(milliseconds: 200),
                      child: Icon(
                        Icons.expand_more_rounded,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOut,
            alignment: Alignment.topCenter,
            child: _expanded
                ? Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.sm),
                    child: WeeklyBarChart(items: widget.summary.weeklyActivity),
                  )
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }
}
