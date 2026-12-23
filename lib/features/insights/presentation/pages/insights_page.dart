import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/error_state.dart';
import '../../../../core/widgets/expiry_disclaimer.dart';
import '../../../../core/widgets/icon_badge.dart';
import '../../../../core/widgets/loading_skeleton.dart';
import '../../../../core/widgets/responsive_builder.dart';
import '../../../../core/widgets/section_header.dart';
import '../../../../core/widgets/weekly_bar_chart.dart';
import '../../../settings/presentation/cubit/settings_cubit.dart';
import '../../../shell/presentation/cubit/navigation_cubit.dart';
import '../cubit/insights_cubit.dart';
import '../cubit/insights_state.dart';
import '../../domain/entities/achievement.dart';
import '../../domain/entities/insights_summary.dart';

/// How many achievements are shown on the Insights page.
const int _maxAchievements = 2;

String _daysLabel(int n) => '$n ${n == 1 ? 'day' : 'days'}';

class InsightsPage extends StatefulWidget {
  const InsightsPage({super.key});

  @override
  State<InsightsPage> createState() => _InsightsPageState();
}

class _InsightsPageState extends State<InsightsPage> {
  final GlobalKey _shareCardKey = GlobalKey();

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
                        '🌱 I just rescued ${summary.rescuedCount} food items and saved an estimated $currency${summary.estimatedMoneySaved.toStringAsFixed(0)} with RescueRecipe! Let\'s reduce food waste together.';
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
                        achievement.isUnlocked ? 'Unlocked 🎉' : 'In Progress (${achievement.progressHint})',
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
    return Scaffold(
      appBar: AppBar(
        title: const Text('Impact & Insights'),
      ),
      body: SafeArea(
        child: BlocBuilder<InsightsCubit, InsightsState>(
          builder: (context, state) {
            return switch (state.status) {
              InsightsStatus.initial || InsightsStatus.loading =>
                const ContentContainer(
                  child: Padding(
                    padding: EdgeInsets.all(AppSpacing.md),
                    child: LoadingSkeletonList(count: 4),
                  ),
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
      ),
    );
  }

  // ───────────────────────── EMPTY STATE ─────────────────────────

  Widget _buildEmptyState(BuildContext context) {
    return ContentContainer(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.sm,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildEmptyHero(context),
            const SizedBox(height: AppSpacing.md),
            _buildHowItWorksCard(context),
            const SizedBox(height: AppSpacing.md),
            _buildGhostChartCard(context),
            const SizedBox(height: AppSpacing.md),
            _buildLockedBadgesPreview(context),
            const SizedBox(height: AppSpacing.md),
            const ExpiryDisclaimer(),
            const SizedBox(height: AppSpacing.xl),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyHero(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const IconBadge(icon: Icons.insights_rounded, isPremium: true),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  'Your impact starts here',
                  maxLines: 2,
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
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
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
                            maxLines: 2,
                            style: AppTypography.insightsStepTitle.copyWith(
                              color: scheme.onSurface,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            steps[i].subtitle,
                            textAlign: TextAlign.center,
                            maxLines: 3,
                            style: AppTypography.insightsStepCaption.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (i < steps.length - 1)
                      const SizedBox(width: AppSpacing.sm),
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

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Column(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    colors: [
                      AppColors.orange.withValues(alpha: 0.22),
                      AppColors.amber.withValues(alpha: 0.14),
                    ],
                  ),
                  border: Border.all(
                    color: AppColors.orange.withValues(alpha: 0.35),
                  ),
                ),
                child: Center(
                  child: Text(
                    '$stepNumber',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          color: AppColors.orangeDark,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ),
              ),
              if (showLineBelow)
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: List.generate(
                      3,
                      (_) => Container(
                        width: 2,
                        height: 3,
                        color: AppColors.orange.withValues(alpha: 0.4),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: showLineBelow ? AppSpacing.md : 0),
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
                    maxLines: 3,
                    style: AppTypography.insightsStepCaption.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGhostChartCard(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    const heights = <double>[24, 48, 18, 60, 38, 52, 30];
    const days = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const IconBadge(
                icon: Icons.bar_chart_rounded,
                isPremium: true,
                size: 36,
                iconSize: 18,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  'Weekly rescue activity',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.sectionTitle.copyWith(
                    color: theme.colorScheme.onSurface,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: AppSpacing.xs,
                ),
                decoration: BoxDecoration(
                  color: theme.colorScheme.outlineVariant.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Text(
                  'Preview',
                  style: text.labelSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          ExcludeSemantics(
            child: Opacity(
              opacity: 0.55,
              child: Column(
                children: [
                  SizedBox(
                    height: AppSizes.insightsGhostBarHeight,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        for (final h in heights)
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 6),
                              child: Container(
                                height: h,
                                decoration: BoxDecoration(
                                  color: theme.colorScheme.outlineVariant,
                                  borderRadius: const BorderRadius.vertical(
                                    top: Radius.circular(6),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Row(
                    children: [
                      for (final d in days)
                        Expanded(
                          child: Center(
                            child: Text(d, style: text.labelSmall),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Your real activity appears here after your first rescue.',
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
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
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
                      IconBadge(
                        icon: _achievementIcon(b.$1),
                        isCircle: true,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        b.$2,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        style: text.labelSmall?.copyWith(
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
    final achievements = _pickAchievements(summary.achievements);

    return ContentContainer(
      child: RefreshIndicator(
        onRefresh: () => context.read<InsightsCubit>().loadInsights(),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.sm,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildHeroSummaryCard(context, summary, currency),
              const SizedBox(height: AppSpacing.md),

              // Rescued / Used / Discarded / Saved in ONE row.
              _StatsStrip(
                items: [
                  _StatData(
                    icon: Icons.eco_rounded,
                    value: '${summary.rescuedCount}',
                    label: 'Rescued',
                  ),
                  _StatData(
                    icon: Icons.check_circle_outline_rounded,
                    value: '${summary.usedCount}',
                    label: 'Used',
                  ),
                  _StatData(
                    icon: Icons.delete_outline_rounded,
                    value: '${summary.discardedCount}',
                    label: 'Discarded',
                  ),
                  _StatData(
                    icon: Icons.savings_outlined,
                    value: '$currency${summary.estimatedMoneySaved.toStringAsFixed(0)}',
                    label: 'Saved (est.)',
                  ),
                ],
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
              const SizedBox(height: AppSpacing.md),

              _buildStreakCalendarCard(context, summary),
              const SizedBox(height: AppSpacing.md),

              // Compact, collapsible weekly chart.
              _WeeklyActivityCard(summary: summary),
              const SizedBox(height: AppSpacing.md),

              if (summary.topRescuedIngredients.isNotEmpty) ...[
                const SectionHeader(
                  icon: Icons.eco_rounded,
                  premiumIcon: true,
                  title: 'Top Rescued Foods',
                  subtitle: 'Ingredients you saved most often from going to waste',
                ),
                const SizedBox(height: AppSpacing.xs),
                _buildTopRescuedCard(context, summary),
                const SizedBox(height: AppSpacing.md),
              ],

              if (summary.wasteWatchList.isNotEmpty) ...[
                const SectionHeader(
                  icon: Icons.warning_amber_rounded,
                  premiumIcon: true,
                  title: 'Waste Watch',
                  subtitle: 'Items discarded most often with preservation tips',
                ),
                const SizedBox(height: AppSpacing.xs),
                _buildWasteWatchCard(context, summary),
                const SizedBox(height: AppSpacing.md),
              ],

              if (achievements.isNotEmpty) ...[
                const SectionHeader(
                  icon: Icons.emoji_events_rounded,
                  premiumIcon: true,
                  title: 'Next Achievements',
                  subtitle: 'Illustrative milestones to aim for',
                ),
                const SizedBox(height: AppSpacing.xs),
                for (var i = 0; i < achievements.length; i++) ...[
                  _buildAchievementTile(context, achievements[i]),
                  if (i != achievements.length - 1)
                    const SizedBox(height: AppSpacing.sm),
                ],
                const SizedBox(height: AppSpacing.md),
              ],

              _buildSavingsEstimateCard(context),
              const SizedBox(height: AppSpacing.lg),

              const ExpiryDisclaimer(),
              const SizedBox(height: AppSpacing.xl),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeroSummaryCard(BuildContext context, InsightsSummary summary, String currency) {
    final text = Theme.of(context).textTheme;
    final diff = summary.weekOverWeekDiff;
    final n = summary.rescuedThisWeek;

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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Weekly Overview',
                  style: text.labelMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: AppColors.white.withValues(alpha: 0.8),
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
          Text(
            'This week you rescued $n ${n == 1 ? 'item' : 'items'}!',
            style: AppTypography.insightsHeroTitle.copyWith(
              color: AppColors.white,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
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
              Text(
                'Keep cooking to use up your ingredients.',
                style: AppTypography.insightsBody.copyWith(
                  color: AppColors.white.withValues(alpha: 0.85),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStreakCalendarCard(BuildContext context, InsightsSummary summary) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final days = summary.streakCalendar28Days;
    const dayLabels = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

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
                '28-Day Rescue Streak',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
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

          // Day labels: 7 equal columns, aligned with the dots below.
          Row(
            children: [
              for (final d in dayLabels)
                Expanded(
                  child: Center(child: Text(d, style: AppTypography.badgeTiny)),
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
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.xs,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: const BoxDecoration(shape: BoxShape.circle, color: AppColors.low),
                  ),
                  const SizedBox(width: 4),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text('Active Rescue Day', maxLines: 1, style: text.labelSmall),
                    ),
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: theme.colorScheme.outlineVariant.withValues(alpha: 0.35),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text('No Activity', maxLines: 1, style: text.labelSmall),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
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
                Text(item.emoji, style: AppTypography.mediumEmoji),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  flex: 3,
                  child: Text(
                    item.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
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
                Text(item.emoji, style: AppTypography.watchEmoji),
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
                          '💡 ${item.tip}',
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

  // ───────────────────────── ACHIEVEMENTS (2 only) ─────────────────────────

  /// progressHint looks like "2 of 5". Returns 0..1 (1 when unlocked).
  double _progressRatio(Achievement a) {
    if (a.isUnlocked) return 1;
    final match = RegExp(r'(\d+)\s*of\s*(\d+)').firstMatch(_hintOf(a));
    if (match == null) return 0;
    final done = int.parse(match.group(1)!);
    final total = int.parse(match.group(2)!);
    return total == 0 ? 0 : (done / total).clamp(0.0, 1.0);
  }

  // toString() works whether progressHint is nullable or not.
  String _hintOf(Achievement a) {
    final raw = a.progressHint.toString();
    return raw == 'null' ? '' : raw;
  }

  /// Shows the in-progress goals closest to completion first, then unlocked ones.
  List<Achievement> _pickAchievements(List<Achievement> all) {
    final inProgress = all.where((a) => !a.isUnlocked).toList()
      ..sort((a, b) => _progressRatio(b).compareTo(_progressRatio(a)));
    final unlocked = all.where((a) => a.isUnlocked).toList();
    return [...inProgress, ...unlocked].take(_maxAchievements).toList();
  }

  Widget _buildAchievementTile(BuildContext context, Achievement a) {
    final theme = Theme.of(context);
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
          padding: const EdgeInsets.all(AppSpacing.cardPadding),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              IconBadge(
                icon: _achievementIcon(a.id),
                color: a.isUnlocked
                    ? AppColors.orange
                    : theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      a.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: text.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      a.description,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    if (!a.isUnlocked && hint.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.sm),
                      Row(
                        children: [
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(AppRadius.pill),
                              child: LinearProgressIndicator(
                                value: ratio,
                                minHeight: 6,
                                backgroundColor: theme.colorScheme.outlineVariant
                                    .withValues(alpha: 0.3),
                                valueColor: const AlwaysStoppedAnimation<Color>(
                                  AppColors.orange,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Text(
                            hint,
                            style: text.labelSmall?.copyWith(
                              fontWeight: FontWeight.w600,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              if (a.isUnlocked) ...[
                const SizedBox(width: AppSpacing.sm),
                const Icon(Icons.check_circle_rounded, color: AppColors.low, size: 22),
              ],
            ],
          ),
        ),
      ),
    );
  }

  // ───────────────────────── SAVINGS NOTE (compact) ─────────────────────────

  Widget _buildSavingsEstimateCard(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.cardPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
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
                child: const Text('Adjust', maxLines: 1),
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

// ───────────────────────── STATS STRIP (one row, no overflow) ─────────────────────────

class _StatData {
  const _StatData({
    required this.icon,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final String value;
  final String label;
}

/// Four stats in a single row. Falls back to a 2x2 layout when the screen is
/// very narrow or the system text size is large, so nothing ever overflows.
class _StatsStrip extends StatelessWidget {
  const _StatsStrip({required this.items});

  final List<_StatData> items;

  @override
  Widget build(BuildContext context) {
    final textScale = MediaQuery.textScalerOf(context).scale(10) / 10;
    final divider =
        Theme.of(context).colorScheme.outlineVariant.withValues(alpha: 0.5);

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.cardPadding),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final stacked =
              textScale > 1.15 || constraints.maxWidth / items.length < 72;

          if (!stacked) {
            return _line(items, divider);
          }

          final half = (items.length / 2).ceil();
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _line(items.sublist(0, half), divider),
              Divider(height: AppSpacing.md, color: divider),
              _line(items.sublist(half), divider),
            ],
          );
        },
      ),
    );
  }

  Widget _line(List<_StatData> row, Color divider) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < row.length; i++) ...[
            if (i > 0) VerticalDivider(width: 1, thickness: 1, color: divider),
            Expanded(child: _StatCell(data: row[i])),
          ],
        ],
      ),
    );
  }
}

class _StatCell extends StatelessWidget {
  const _StatCell({required this.data});

  final _StatData data;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;

    return Semantics(
      container: true,
      label: '${data.label}: ${data.value}',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xs,
          vertical: AppSpacing.xs,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconBadge(
              icon: data.icon,
              isPremium: true,
              size: 36,
              iconSize: 18,
            ),
            const SizedBox(height: AppSpacing.xs),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                data.value,
                maxLines: 1,
                style: AppTypography.bigNumber.copyWith(
                  color: theme.colorScheme.onSurface,
                ),
              ),
            ),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                data.label,
                maxLines: 1,
                textAlign: TextAlign.center,
                style: text.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ───────────────────────── WEEKLY ACTIVITY (collapsible) ─────────────────────────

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
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: text.titleMedium
                                ?.copyWith(fontWeight: FontWeight.bold),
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