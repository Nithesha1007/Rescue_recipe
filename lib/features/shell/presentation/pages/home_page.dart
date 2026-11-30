import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/domain/expiry_priority.dart';
import '../../../../core/l10n/l10n_extensions.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/expiry_disclaimer.dart';
import '../../../../core/widgets/freshness_ring.dart';
import '../../../../core/widgets/responsive_builder.dart';
import '../../../../core/widgets/voice_orb.dart';
import '../../../../core/widgets/wave_clipper.dart';
import '../../../cooking/data/services/tts_service.dart';
import '../../../ingredients/presentation/cubit/inventory_cubit.dart';
import '../../../ingredients/presentation/cubit/inventory_state.dart';
import '../../../ingredients/presentation/widgets/add_ingredient_sheet.dart';
import '../../../recipes/domain/services/media_resolver.dart';
import '../../../recipes/presentation/cubit/rescue_suggestions_cubit.dart';
import '../../../recipes/presentation/cubit/rescue_suggestions_state.dart';
import '../../../recipes/presentation/pages/recipe_detail_page.dart';
import '../../../recipes/presentation/widgets/ai_generate_sheet.dart';
import '../../../recipes/presentation/widgets/recipe_image.dart';
import '../../../settings/presentation/cubit/settings_cubit.dart';
import '../../../shopping/presentation/pages/shopping_list_page.dart';
import '../../domain/entities/kitchen_tip.dart';
import '../../../voice/presentation/bloc/voice_input_bloc.dart';
import '../../../voice/presentation/bloc/voice_input_event.dart';
import '../../../voice/presentation/pages/voice_input_page.dart';
import '../cubit/navigation_cubit.dart';
import '../widgets/kitchen_tip_card.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _tipIndex = 0;
  bool _isSpeakingTip = false;
  int _tipSpeechGeneration = 0;

  @override
  void initState() {
    super.initState();
    _tipIndex = Random().nextInt(KitchenTip.bundled.length);
  }

  Future<void> _nextTip() async {
    if (_isSpeakingTip) {
      await _stopTipSpeech();
    }
    if (!mounted) return;
    setState(() {
      _tipIndex = (_tipIndex + 1) % KitchenTip.bundled.length;
    });
  }

  Future<void> _toggleTipSpeech() async {
    if (!sl.isRegistered<TtsService>()) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.homeSpeechUnavailable)),
      );
      return;
    }

    final service = sl<TtsService>();
    if (_isSpeakingTip) {
      await _stopTipSpeech();
      return;
    }

    final generation = ++_tipSpeechGeneration;
    final tip = KitchenTip.bundled[_tipIndex];
    final preferences = context.read<SettingsCubit>().state.preferences;
    setState(() => _isSpeakingTip = true);

    try {
      await service.setLanguage(preferences.guideLanguage.ttsLocale);
      if (generation != _tipSpeechGeneration) return;
      await service.setSpeechRate(preferences.speechRate);
      if (generation != _tipSpeechGeneration) return;
      await service.speak(tip.explanation);
    } catch (_) {
      if (generation == _tipSpeechGeneration && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.homeSpeechError)),
        );
      }
    } finally {
      if (generation == _tipSpeechGeneration && mounted) {
        setState(() => _isSpeakingTip = false);
      }
    }
  }

  Future<void> _stopTipSpeech() async {
    _tipSpeechGeneration++;
    if (mounted) setState(() => _isSpeakingTip = false);
    if (sl.isRegistered<TtsService>()) {
      try {
        await sl<TtsService>().stop();
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(context.l10n.homeSpeechError)),
          );
        }
      }
    }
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
                  _QuickActionsRow(onAdd: _openAddSheet),
                  const SizedBox(height: 20),
                  const _ExpiringSoonCardsSection(),
                  const SizedBox(height: 20),
                  const _TodayRescueMissionTeaser(),
                  const SizedBox(height: 20),
                  KitchenTipCard(
                    tip: KitchenTip.bundled[_tipIndex],
                    onNext: _nextTip,
                    onSpeak: _toggleTipSpeech,
                    isSpeaking: _isSpeakingTip,
                  ),
                  const SizedBox(height: 20),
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
}

class _HeroHeader extends StatelessWidget {
  const _HeroHeader({required this.onSpeak});

  final VoidCallback onSpeak;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final text = context.text;
    final l10n = context.l10n;
    final prefs = context.watch<SettingsCubit>().state.preferences;
    final greeting = prefs.displayName.isNotEmpty
        ? l10n.homeGreeting(prefs.displayName)
        : l10n.appName;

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
            child: SizedBox(
              height: AppSizes.homeHeroHeight,
              child: Column(
                children: [
                  const SizedBox(height: AppSpacing.xs / 2),
                  Row(
                    children: [
                      Expanded(
                        child: FittedBox(
                          alignment: Alignment.centerLeft,
                          fit: BoxFit.scaleDown,
                          child: Text(
                            greeting,
                            style: text.titleMedium?.copyWith(
                              color: tokens.onHero,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.settings_outlined),
                        color: tokens.onHero,
                        tooltip: 'Settings',
                        constraints: const BoxConstraints.tightFor(
                          width: AppSizes.homeHeroIconButton,
                          height: AppSizes.homeHeroIconButton,
                        ),
                        padding: EdgeInsets.zero,
                        onPressed: () {
                          context
                              .read<NavigationCubit>()
                              .select(NavTab.profile);
                        },
                      ),
                    ],
                  ),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      l10n.homeHeroQuestion,
                      style: AppTypography.homeHeroTitle
                          .copyWith(color: tokens.onHero),
                      textAlign: TextAlign.center,
                      maxLines: 1,
                    ),
                  ),
                  Expanded(
                    child: Center(
                      child: GestureDetector(
                        onTap: onSpeak,
                        child: Semantics(
                          label: 'Tap to speak ingredients',
                          button: true,
                          child: ExcludeSemantics(
                            child: SizedBox.square(
                              dimension: AppSizes.homeHeroRings,
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  const VoiceOrb(
                                    active: true,
                                    level: 0.8,
                                    size: AppSizes.homeHeroRings,
                                    semanticLabel: '',
                                  ),
                                  Container(
                                    width: AppSizes.homeMicButton,
                                    height: AppSizes.homeMicButton,
                                    decoration: const BoxDecoration(
                                      shape: BoxShape.circle,
                                      gradient: LinearGradient(
                                        colors: [
                                          AppColors.orange,
                                          AppColors.orangeDark,
                                        ],
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                      ),
                                    ),
                                    child: const Icon(
                                      Icons.mic_rounded,
                                      color: AppColors.white,
                                      size: AppSizes.homeMicIcon,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      l10n.homeSpeakIngredients,
                      style: text.bodySmall?.copyWith(
                        color: tokens.onHeroMuted,
                        fontWeight: FontWeight.w500,
                      ),
                      maxLines: 1,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Compact quick actions for adding, shopping, and generating recipes.
class _QuickActionsRow extends StatelessWidget {
  const _QuickActionsRow({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Row(
      children: [
        Expanded(
          child: _QuickActionTile(
            icon: Icons.add_circle,
            label: l10n.homeActionAdd,
            gradientStart: AppColors.actionAddStart,
            gradientEnd: AppColors.actionAddEnd,
            onTap: onAdd,
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: _QuickActionTile(
            icon: Icons.shopping_cart_rounded,
            label: l10n.homeActionShoppingList,
            gradientStart: AppColors.actionScanStart,
            gradientEnd: AppColors.actionScanEnd,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const ShoppingListPage()),
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: _QuickActionTile(
            icon: Icons.auto_awesome,
            label: l10n.homeActionGenerate,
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
        duration: AppDurations.fast,
        child: Container(
          constraints: const BoxConstraints(
            minHeight: AppSizes.homeQuickActionHeight,
          ),
          padding: const EdgeInsets.symmetric(
            vertical: AppSpacing.sm,
            horizontal: AppSpacing.xs,
          ),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(color: tokens.hairline),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: AppSizes.homeQuickActionIcon,
                height: AppSizes.homeQuickActionIcon,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  gradient: LinearGradient(
                    colors: [widget.gradientStart, widget.gradientEnd],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: widget.gradientStart.withValues(alpha: 0.25),
                      blurRadius: AppSizes.homeActionShadowBlur,
                      offset: const Offset(0, AppSizes.homeActionShadowOffset),
                    ),
                  ],
                ),
                child: Icon(widget.icon,
                    color: AppColors.white, size: AppSizes.iconLg),
              ),
              const SizedBox(height: AppSpacing.sm),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  widget.label,
                  style:
                      text.labelMedium?.copyWith(fontWeight: FontWeight.bold),
                  maxLines: 1,
                ),
              ),
            ],
          ),
        ),
      ),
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
        final matchedNames = top.matchedExpiringIngredients
            .take(2)
            .map((match) => L10nFormatters.ingredientName(context, match.name))
            .toList();
        final ingredientNames = matchedNames.isNotEmpty
            ? matchedNames
            : top.recipe.ingredients
                .take(2)
                .map((item) => item.displayName)
                .toList();

        return AppCard(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadius.missionThumb),
                    child: SizedBox(
                      width: AppSizes.homeMissionPhoto,
                      height: AppSizes.homeMissionPhoto,
                      child: FutureBuilder<MediaResolutionResult?>(
                        future: sl.isRegistered<MediaResolver>()
                            ? sl<MediaResolver>().resolveRecipeMedia(
                                recipeTitle: top.recipe.title,
                                imageQuery: top.recipe.imageQuery,
                                cuisine: top.recipe.cuisine,
                              )
                            : Future.value(null),
                        builder: (ctx, snap) => RecipeImage(
                          recipe: top.recipe,
                          photoUrl: snap.data?.url,
                          enableHero: false,
                          borderRadius: BorderRadius.circular(AppRadius.missionThumb),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.l10n.homeTodaysMission,
                          style: text.labelMedium?.copyWith(
                            color: AppColors.orange,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          top.recipe.title,
                          style: text.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                          maxLines: 2,
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          context.l10n.homeMissionDetails(
                            ingredientNames.join(', '),
                            top.recipe.minutes,
                          ),
                          style: text.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              _ViewRecipePillButton(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => RecipeDetailPage(rankedRecipe: top),
                    ),
                  );
                },
                label: context.l10n.homeViewRecipe,
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ViewRecipePillButton extends StatefulWidget {
  const _ViewRecipePillButton({
    required this.onPressed,
    required this.label,
  });

  final VoidCallback onPressed;
  final String label;

  @override
  State<_ViewRecipePillButton> createState() => _ViewRecipePillButtonState();
}

class _ViewRecipePillButtonState extends State<_ViewRecipePillButton> {
  double _scale = 1.0;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _scale = 0.96),
      onTapUp: (_) {
        setState(() => _scale = 1.0);
        HapticFeedback.lightImpact();
        widget.onPressed();
      },
      onTapCancel: () => setState(() => _scale = 1.0),
      child: AnimatedScale(
        scale: _scale,
        duration: AppDurations.fast,
        child: Container(
          height: 44,
          width: double.infinity,
          decoration: BoxDecoration(
            color: AppColors.orange.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(AppRadius.pill),
          ),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.menu_book_rounded,
                size: AppSizes.iconSm,
                color: AppColors.orangeDark,
              ),
              const SizedBox(width: AppSpacing.sm),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    widget.label,
                    style: context.text.labelLarge?.copyWith(
                      color: AppColors.orangeDark,
                      fontWeight: FontWeight.bold,
                    ),
                    maxLines: 1,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              const Icon(
                Icons.arrow_forward_rounded,
                size: AppSizes.iconSm,
                color: AppColors.orangeDark,
              ),
            ],
          ),
        ),
      ),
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
                    context.l10n.homeExpiringSoon,
                    style:
                        text.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                  ),
                ),
                TextButton(
                  onPressed: () =>
                      context.read<NavigationCubit>().select(NavTab.kitchen),
                  child: Text(context.l10n.commonSeeAll, maxLines: 1),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            LayoutBuilder(
              builder: (context, constraints) {
                final scale = MediaQuery.textScalerOf(context)
                    .scale(1)
                    .clamp(1.0, AppSizes.homeTextScaleLimit);
                final cardHeight = AppSizes.homeExpiryCardHeight +
                    (scale - 1) * AppSizes.homeExpiryScaleHeight;
                final cardWidth =
                    constraints.maxWidth * AppSizes.homeExpiryCardWidthFactor;
                return SizedBox(
                  height: cardHeight,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: expiringItems.length,
                    separatorBuilder: (_, __) =>
                        const SizedBox(width: AppSpacing.sm),
                    itemBuilder: (ctx, idx) {
                      final item = expiringItems[idx];
                      final days = item.daysLeft(today: today);
                      final quantity = item.quantity == null
                          ? context.l10n.homeQuantityNotSet
                          : item.quantityLabel;
                      final timeText =
                          L10nFormatters.timeText(context.l10n, days);
                      final timeColor = days != null && days <= 0
                          ? AppColors.critical
                          : theme.colorScheme.onSurfaceVariant;

                      return Container(
                        width: cardWidth,
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                          vertical: AppSpacing.sm,
                        ),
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
                              size: AppSizes.homeExpiryRing,
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    L10nFormatters.ingredientName(
                                      context,
                                      item.name,
                                    ),
                                    style: text.titleSmall?.copyWith(
                                      fontWeight: FontWeight.bold,
                                    ),
                                    maxLines: 2,
                                  ),
                                  const SizedBox(height: AppSpacing.xs),
                                  Text(
                                    quantity,
                                    style: text.labelSmall?.copyWith(
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                  Text(
                                    timeText,
                                    style: text.labelSmall?.copyWith(
                                      color: timeColor,
                                      fontWeight: days != null && days <= 0
                                          ? FontWeight.bold
                                          : FontWeight.normal,
                                    ),
                                  ),
                                  const SizedBox(height: AppSpacing.xs),
                                  Align(
                                    alignment: Alignment.centerLeft,
                                    child: FilledButton(
                                      style: FilledButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: AppSpacing.sm,
                                          vertical: AppSpacing.xs,
                                        ),
                                        minimumSize: Size.zero,
                                        tapTargetSize:
                                            MaterialTapTargetSize.shrinkWrap,
                                      ),
                                      onPressed: () {
                                        context
                                            .read<RescueSuggestionsCubit>()
                                            .toggleFocusIngredient(item.name);
                                        context
                                            .read<NavigationCubit>()
                                            .select(NavTab.recipes);
                                      },
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Text(
                                          context.l10n.homeUseNow,
                                          style: AppTypography.chipLabel,
                                          maxLines: 1,
                                        ),
                                      ),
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
