import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/domain/ingredient_emoji.dart';
import '../../../../core/theme/app_theme.dart';
import '../../domain/entities/ranked_recipe.dart';
import '../widgets/dish_art.dart';
import '../widgets/recipe_image.dart';

/// Shared RecipeCard used on Rescue, Recipe ideas, Saved, and Generate.
/// Regular cards keep the 16:9 photo (max 170dp) clean with title, reason, meta,
/// Uses chips, and a 44dp play IconButton; only [featured] ("Today's rescue
/// mission") shows the title over the photo scrim and two equal action buttons.
class RescueRecipeCard extends StatefulWidget {
  const RescueRecipeCard({
    super.key,
    required this.ranked,
    required this.onView,
    required this.onStartCooking,
    this.photoUrl,
    this.photoCredit,
    this.badgeLabel,
    this.badgeIcon = Icons.bolt_rounded,
    this.isSaved = false,
    this.onBookmarkTap,
    this.featured = false,
    this.isLoadingPhoto = false,
  });

  final RankedRecipe ranked;
  final String? photoUrl;
  final String? photoCredit;
  final String? badgeLabel;
  final IconData badgeIcon;
  final bool isSaved;
  final bool featured;
  final bool isLoadingPhoto;
  final VoidCallback onView;
  final VoidCallback onStartCooking;
  final VoidCallback? onBookmarkTap;

  @override
  State<RescueRecipeCard> createState() => _RescueRecipeCardState();
}

class _RescueRecipeCardState extends State<RescueRecipeCard>
    with TickerProviderStateMixin {
  late final AnimationController _tapCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 90),
    reverseDuration: const Duration(milliseconds: 160),
    lowerBound: 0.98,
    upperBound: 1.0,
    value: 1.0,
  );

  late final AnimationController _bookmarkCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 180),
    reverseDuration: const Duration(milliseconds: 180),
    lowerBound: 0.82,
    upperBound: 1.0,
    value: 1.0,
  );

  @override
  void dispose() {
    _tapCtrl.dispose();
    _bookmarkCtrl.dispose();
    super.dispose();
  }

  void _onTapDown(TapDownDetails _) => _tapCtrl.reverse();
  void _onTapUp(TapUpDetails _) => _tapCtrl.forward();
  void _onTapCancel() => _tapCtrl.forward();

  Future<void> _handleBookmark() async {
    HapticFeedback.lightImpact();
    await _bookmarkCtrl.reverse();
    widget.onBookmarkTap?.call();
    if (mounted) await _bookmarkCtrl.forward();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;
    final recipe = widget.ranked.recipe;

    final totalCount = recipe.ingredients.length;
    final missing = widget.ranked.missingIngredients.length;
    final needMore = widget.ranked.needMoreIngredients.length;
    final haveCount = (totalCount - missing).clamp(0, totalCount);
    final allOnHand = missing == 0 && needMore == 0;
    final activePhoto = (widget.photoUrl != null && widget.photoUrl!.isNotEmpty)
        ? widget.photoUrl
        : (recipe.imageUrl != null && recipe.imageUrl!.isNotEmpty
            ? recipe.imageUrl
            : null);

    final allUses = widget.ranked.matchedExpiringIngredients.isNotEmpty
        ? widget.ranked.matchedExpiringIngredients.map((e) => e.name).toList()
        : recipe.ingredients
            .where((i) => !i.isPantryStaple)
            .map((i) => i.name)
            .toList();
    final usesItems = allUses.take(3).toList();
    final extraUsesCount = (allUses.length - usesItems.length).clamp(0, 99);

    return ScaleTransition(
      scale: _tapCtrl,
      child: GestureDetector(
        onTapDown: _onTapDown,
        onTapUp: _onTapUp,
        onTapCancel: _onTapCancel,
        onTap: () {
          HapticFeedback.lightImpact();
          widget.onView();
        },
        child: Container(
          decoration: BoxDecoration(
            color: scheme.surface,
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(color: context.tokens.hairline),
            boxShadow: [
              BoxShadow(
                color: AppColors.ink.withValues(alpha: 0.06),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ───────── 16:9 PHOTO ─────────
              AspectRatio(
                aspectRatio: 16 / 9,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (activePhoto != null)
                      RecipeImage(
                        recipe: recipe,
                        photoUrl: activePhoto,
                        enableHero: false,
                        fillParent: true,
                        borderRadius: BorderRadius.zero,
                        showIllustrationTag: false,
                      )
                    else if (widget.isLoadingPhoto)
                      const RecipeImageShimmer(borderRadius: BorderRadius.zero)
                    else
                      DishArt(
                        recipe: recipe,
                        borderRadius: BorderRadius.zero,
                        showIllustrationTag: false,
                      ),

                    // Bottom gradient + white title on the photo
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          stops: const [0.42, 1.0],
                          colors: [
                            Colors.transparent,
                            AppColors.ink.withValues(alpha: 0.65),
                          ],
                        ),
                      ),
                    ),
                    Positioned(
                      left: AppSpacing.md,
                      right: AppSpacing.md,
                      bottom: AppSpacing.md,
                      child: Text(
                        recipe.title,
                        maxLines: 2,
                        style: text.titleLarge?.copyWith(
                          fontFamily: AppTypography.headingFont,
                          color: AppColors.white,
                          fontWeight: FontWeight.w700,
                          shadows: const [
                            Shadow(
                              offset: Offset(0, 1),
                              blurRadius: 4,
                              color: AppColors.black45,
                            ),
                          ],
                        ),
                      ),
                    ),

                      if (widget.badgeLabel != null)
                        Positioned(
                          top: AppSpacing.md,
                          left: AppSpacing.md,
                          child: _Pill(
                            icon: widget.badgeIcon,
                            label: widget.badgeLabel!,
                            background: AppColors.orange,
                            foreground: AppColors.white,
                          ),
                        ),

                      if (widget.onBookmarkTap != null)
                        Positioned(
                          top: AppSpacing.md,
                          right: AppSpacing.md,
                          child: ScaleTransition(
                            scale: _bookmarkCtrl,
                            child: GestureDetector(
                              onTap: _handleBookmark,
                              behavior: HitTestBehavior.opaque,
                              child: Container(
                                width: 36,
                                height: 36,
                                decoration: BoxDecoration(
                                  color: AppColors.white.withValues(alpha: 0.92),
                                  shape: BoxShape.circle,
                                  border: Border.all(color: context.tokens.hairline),
                                ),
                                child: Icon(
                                  widget.isSaved
                                      ? Icons.bookmark_rounded
                                      : Icons.bookmark_border_rounded,
                                  color: widget.isSaved
                                      ? AppColors.orange
                                      : AppColors.ink,
                                  size: 20,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),

              // ───────── CARD BODY (12DP INNER PADDING) ─────────
              Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Full reason text (wraps to 2 lines, no ellipsis)
                    Text(
                      widget.ranked.reason,
                      maxLines: 2,
                      style: AppTypography.insightsBody.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),

                    // ONE meta row (Wrap): timer, level, status
                    Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xs,
                      children: [
                        _Pill(
                          icon: Icons.timer_outlined,
                          label: '${recipe.minutes} min',
                          background: AppColors.orange
                              .withValues(alpha: AppSizes.iconBadgeBgAlpha),
                          foreground: AppColors.orangeDark,
                        ),
                        _Pill(
                          icon: Icons.speed_rounded,
                          label: recipe.difficulty,
                          background: scheme.surfaceContainerHigh,
                          foreground: scheme.onSurface,
                        ),
                        _Pill(
                          icon: allOnHand
                              ? Icons.check_circle_outline_rounded
                              : Icons.shopping_basket_outlined,
                          label: allOnHand
                              ? 'Have $haveCount of $totalCount'
                              : 'Missing $missing',
                          background: (allOnHand
                                  ? AppColors.low
                                  : AppColors.orange)
                              .withValues(alpha: AppSizes.iconBadgeBgAlpha),
                          foreground: allOnHand
                              ? AppColors.low
                              : AppColors.orangeDark,
                        ),
                      ],
                    ),

                    // "Uses" row: up to 3 ingredient chips + "+N" if more
                    if (usesItems.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.sm),
                      Wrap(
                        spacing: AppSpacing.xs,
                        runSpacing: AppSpacing.xs,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            'Uses:',
                            style: text.labelSmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          for (final item in usesItems)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.sm,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: scheme.surfaceContainerHigh,
                                borderRadius:
                                    BorderRadius.circular(AppRadius.pill),
                                border:
                                    Border.all(color: context.tokens.hairline),
                              ),
                              child: Text(
                                '${IngredientEmoji.forIngredient(item)} ${item[0].toUpperCase()}${item.substring(1)}',
                                maxLines: 1,
                                style: text.labelSmall?.copyWith(
                                  color: scheme.onSurface,
                                ),
                              ),
                            ),
                          if (extraUsesCount > 0)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.sm,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.orange
                                    .withValues(alpha: AppSizes.iconBadgeBgAlpha),
                                borderRadius:
                                    BorderRadius.circular(AppRadius.pill),
                              ),
                              child: Text(
                                '+$extraUsesCount',
                                maxLines: 1,
                                style: text.labelSmall?.copyWith(
                                  color: AppColors.orangeDark,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],

                    // Substitution line ONLY when something is missing
                    if (!allOnHand && recipe.substitutions.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.sm),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Padding(
                            padding: EdgeInsets.only(top: 2),
                            child: Icon(
                              Icons.swap_horiz_rounded,
                              size: 16,
                              color: AppColors.orange,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'Substitute with ${recipe.substitutions.first.substitute}',
                              style: text.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],

                    // Two equal buttons: View recipe + Start cooking
                    const SizedBox(height: AppSpacing.md),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final textScale =
                            MediaQuery.textScalerOf(context).scale(1.0);
                        final stackButtons = constraints.maxWidth <
                                AppSizes.recipeActionStackBreakpoint ||
                            textScale > AppSizes.recipeActionStackScale;

                        final viewBtn = OutlinedButton.icon(
                          onPressed: () {
                            HapticFeedback.lightImpact();
                            widget.onView();
                          },
                          icon: const Icon(Icons.menu_book_rounded, size: 18),
                          label: const FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text('View recipe', maxLines: 1),
                          ),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size.fromHeight(AppSizes.minTap),
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            foregroundColor: AppColors.orangeDark,
                            side: BorderSide(
                              color: AppColors.orange.withValues(alpha: 0.5),
                            ),
                            shape: const StadiumBorder(),
                          ),
                        );

                        final cookBtn = FilledButton.icon(
                          onPressed: () {
                            HapticFeedback.mediumImpact();
                            widget.onStartCooking();
                          },
                          icon: const Icon(Icons.play_arrow_rounded, size: 20),
                          label: const FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text('Start cooking', maxLines: 1),
                          ),
                          style: FilledButton.styleFrom(
                            minimumSize: const Size.fromHeight(AppSizes.minTap),
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            backgroundColor: AppColors.orange,
                            foregroundColor: AppColors.white,
                            shape: const StadiumBorder(),
                          ),
                        );

                        if (stackButtons) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              viewBtn,
                              const SizedBox(height: AppSpacing.sm),
                              cookBtn,
                            ],
                          );
                        }

                        return Row(
                          children: [
                            Expanded(child: viewBtn),
                            const SizedBox(width: AppSpacing.md),
                            Expanded(child: cookBtn),
                          ],
                        );
                      },
                    ),
                    if (widget.photoCredit != null &&
                        widget.photoCredit!.contains('Pixabay')) ...[
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        'Images from Pixabay',
                        style: text.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.icon,
    required this.label,
    required this.background,
    required this.foreground,
  });

  final IconData icon;
  final String label;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: foreground),
          const SizedBox(width: 4),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: foreground,
                      fontWeight: FontWeight.w700,
                    ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
