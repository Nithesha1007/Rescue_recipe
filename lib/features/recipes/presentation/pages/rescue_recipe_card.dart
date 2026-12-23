import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/domain/ingredient_emoji.dart';
import '../../../../core/theme/app_theme.dart';
import '../../domain/entities/ranked_recipe.dart';
import '../widgets/dish_art.dart';

/// Shared RecipeCard used on Rescue, Recipe ideas, Saved, and Generate.
/// Supports both Photo and DishArt variants with fixed 16:10 hero aspect ratio.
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
  });

  final RankedRecipe ranked;
  final String? photoUrl;
  final String? photoCredit;
  final String? badgeLabel;
  final IconData badgeIcon;
  final bool isSaved;
  final bool featured;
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

    final usesItems = widget.ranked.matchedExpiringIngredients.isNotEmpty
        ? widget.ranked.matchedExpiringIngredients
            .take(2)
            .map((e) => e.name)
            .toList()
        : recipe.ingredients
            .where((i) => !i.isPantryStaple)
            .take(2)
            .map((i) => i.name)
            .toList();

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
              // ───────── 16:10 HERO (PHOTO OR DISH ART) ─────────
              AspectRatio(
                aspectRatio: 16 / 10,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    DishArt(
                      recipe: recipe,
                      borderRadius: BorderRadius.zero,
                      showIllustrationTag: activePhoto == null,
                    ),
                    if (activePhoto != null)
                      _FadeHeroPhoto(photoUrl: activePhoto),

                    // Bottom gradient scrim for readable title
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          stops: const [0.45, 1.0],
                          colors: [
                            Colors.transparent,
                            AppColors.ink.withValues(alpha: 0.72),
                          ],
                        ),
                      ),
                    ),

                    if (widget.badgeLabel != null)
                      Positioned(
                        top: 12,
                        left: 12,
                        child: _Pill(
                          icon: widget.badgeIcon,
                          label: widget.badgeLabel!,
                          background: AppColors.orange,
                          foreground: AppColors.white,
                        ),
                      ),

                    if (widget.onBookmarkTap != null)
                      Positioned(
                        top: 12,
                        right: 12,
                        child: ScaleTransition(
                          scale: _bookmarkCtrl,
                          child: GestureDetector(
                            onTap: _handleBookmark,
                            behavior: HitTestBehavior.opaque,
                            child: Container(
                              width: 36,
                              height: 36,
                              decoration: const BoxDecoration(
                                color: AppColors.black45,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                widget.isSaved
                                    ? Icons.bookmark_rounded
                                    : Icons.bookmark_border_rounded,
                                color: widget.isSaved
                                    ? AppColors.orange
                                    : AppColors.white,
                                size: 20,
                              ),
                            ),
                          ),
                        ),
                      ),

                    // Title (20 w700 max 2 lines with ellipsis) + tiny credit
                    Positioned(
                      left: AppSpacing.lg,
                      right: AppSpacing.lg,
                      bottom: AppSpacing.md,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            recipe.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: text.titleLarge?.copyWith(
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
                          if (activePhoto != null &&
                              widget.photoCredit != null &&
                              widget.photoCredit!.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              widget.photoCredit!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.cardMicro.copyWith(
                                color: AppColors.white.withValues(alpha: 0.85),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // ───────── CARD BODY ─────────
              Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // One-line reason (13)
                    Text(
                      widget.ranked.reason,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.insightsBody.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),

                    // Chips: time, difficulty, Have X of Y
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
                              ? Icons.check_circle_outline
                              : Icons.add_shopping_cart_rounded,
                          label: 'Have $haveCount of $totalCount',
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

                    // "Uses: Potato, Onion" mini chips with ingredient emoji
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
                        ],
                      ),
                    ],

                    // Optional substitution line
                    if (recipe.substitutions.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.sm),
                      Row(
                        children: [
                          const Icon(
                            Icons.swap_horiz_rounded,
                            size: 16,
                            color: AppColors.orange,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'Substitute with ${recipe.substitutions.first.substitute}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: text.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],

                    const SizedBox(height: AppSpacing.md),

                    // Two 48dp buttons (never wrap)
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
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
                          ),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: FilledButton.icon(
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
                          ),
                        ),
                      ],
                    ),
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

class _FadeHeroPhoto extends StatelessWidget {
  const _FadeHeroPhoto({required this.photoUrl});
  final String photoUrl;

  @override
  Widget build(BuildContext context) {
    if (photoUrl.startsWith('asset:')) {
      return Image.asset(
        photoUrl.substring(6),
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => const SizedBox.shrink(),
      );
    }

    return CachedNetworkImage(
      imageUrl: photoUrl,
      fit: BoxFit.cover,
      fadeInDuration: AppDurations.fast,
      placeholder: (_, __) => const SizedBox.shrink(),
      errorWidget: (_, __, ___) => const SizedBox.shrink(),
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
          Text(
            label,
            maxLines: 1,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: foreground,
                  fontWeight: FontWeight.w700,
                ),
          ),
        ],
      ),
    );
  }
}
