import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/app_theme.dart';
import '../../domain/entities/ranked_recipe.dart';
import '../widgets/recipe_photos.dart';

/// Full-width recipe card used throughout the Rescue tab.
/// Matches Screen A design:
/// - 16:10 hero food photo with subtle bottom gradient (40% transparent -> 60% black)
/// - Top corners rounded to match card (radius 22)
/// - Semi-transparent bookmark button with white icon & scale animation
/// - Reduced title size (22sp, bold, 2 lines max, 16px edge padding)
/// - Chips, substitution hint row, and balanced action buttons (height 46, 12px gap)
/// - Subtle card scale animation (0.98) on tap
class RescueRecipeCard extends StatefulWidget {
  const RescueRecipeCard({
    super.key,
    required this.ranked,
    required this.onView,
    required this.onStartCooking,
    this.photoUrl,
    this.badgeLabel,
    this.badgeIcon = Icons.bolt_rounded,
    this.isSaved = false,
    this.onBookmarkTap,
    this.featured = false,
  });

  final RankedRecipe ranked;
  final String? photoUrl;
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
  // Tap-scale animation (subtle scale to 0.98)
  late final AnimationController _tapCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 90),
    reverseDuration: const Duration(milliseconds: 160),
    lowerBound: 0.98,
    upperBound: 1.0,
    value: 1.0,
  );

  // Bookmark scale bounce animation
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

    final missing = widget.ranked.missingIngredients.length;
    final needMore = widget.ranked.needMoreIngredients.length;
    final allOnHand = missing == 0 && needMore == 0;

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
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: scheme.outlineVariant.withValues(alpha: 0.45),
            ),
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
              // ───────── 16:10 HERO IMAGE + OVERLAYS ─────────
              AspectRatio(
                aspectRatio: 16 / 10,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    // Real food photo with cached network image & shimmer
                    _CardPhoto(
                      photoUrl: widget.photoUrl ?? recipe.imageUrl,
                      recipeName: recipe.title,
                    ),

                    // Subtle bottom gradient only on bottom 40% (0.60 to 1.0)
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          stops: const [0.60, 1.0],
                          colors: [
                            Colors.transparent,
                            Colors.black.withValues(alpha: 0.60),
                          ],
                        ),
                      ),
                    ),

                    // Top-left badge (Today's rescue mission / Cook now)
                    if (widget.badgeLabel != null)
                      Positioned(
                        top: 14,
                        left: 14,
                        child: _Pill(
                          icon: widget.badgeIcon,
                          label: widget.badgeLabel!,
                          background: AppColors.orange,
                          foreground: AppColors.white,
                        ),
                      ),

                    // Semi-transparent bookmark button (30% black with white icon)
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
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.30),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                widget.isSaved
                                    ? Icons.bookmark_rounded
                                    : Icons.bookmark_border_rounded,
                                color: widget.isSaved
                                    ? AppColors.orange
                                    : Colors.white,
                                size: 20,
                              ),
                            ),
                          ),
                        ),
                      ),

                    // Title with 16px edge padding and 22sp size
                    Positioned(
                      left: 16,
                      right: 16,
                      bottom: 16,
                      child: Text(
                        recipe.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          height: 1.2,
                          shadows: [
                            Shadow(
                              offset: Offset(0, 1),
                              blurRadius: 4,
                              color: Color(0x80000000),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // ───────── CARD BODY ─────────
              Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Description
                    Text(
                      widget.ranked.reason,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),

                    // Chips: Time, Difficulty, Inventory Status
                    Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xs,
                      children: [
                        _Pill(
                          icon: Icons.timer_outlined,
                          label: '${recipe.minutes} min',
                          background: AppColors.orange.withValues(alpha: 0.12),
                          foreground: AppColors.orangeDark,
                        ),
                        _Pill(
                          icon: Icons.speed_rounded,
                          label: recipe.difficulty,
                          background: scheme.surfaceContainerHighest
                              .withValues(alpha: 0.7),
                          foreground: scheme.onSurface,
                        ),
                        _Pill(
                          icon: allOnHand
                              ? Icons.check_circle_outline
                              : Icons.add_shopping_cart_rounded,
                          label: allOnHand
                              ? 'All on hand'
                              : '${missing + needMore} to buy',
                          background: (allOnHand ? AppColors.low : AppColors.orange)
                              .withValues(alpha: 0.12),
                          foreground: allOnHand
                              ? AppColors.low
                              : AppColors.orangeDark,
                        ),
                      ],
                    ),

                    // Substitutions hint row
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
                                color: AppColors.inkSoft,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],

                    const SizedBox(height: AppSpacing.md),

                    // Action buttons (equal height 46, 12px gap, no overflow)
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
                              minimumSize: const Size.fromHeight(46),
                              padding: const EdgeInsets.symmetric(horizontal: 8),
                              foregroundColor: AppColors.orangeDark,
                              side: BorderSide(
                                color: AppColors.orange.withValues(alpha: 0.5),
                              ),
                              shape: const StadiumBorder(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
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
                              minimumSize: const Size.fromHeight(46),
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

// ─────────────────────────────────────────────────────────────────────────────
// _CardPhoto: real food photo only (shimmer while loading, no emojis)
// ─────────────────────────────────────────────────────────────────────────────
class _CardPhoto extends StatelessWidget {
  const _CardPhoto({required this.photoUrl, required this.recipeName});

  final String? photoUrl;
  final String recipeName;

  @override
  Widget build(BuildContext context) {
    final url = (photoUrl != null && photoUrl!.isNotEmpty)
        ? photoUrl!
        : RecipePhotoLoader.genericFoodFallback;

    return CachedNetworkImage(
      imageUrl: url,
      fit: BoxFit.cover,
      fadeInDuration: const Duration(milliseconds: 250),
      placeholder: (context, _) => const _ShimmerBox(),
      errorWidget: (context, _, __) => CachedNetworkImage(
        imageUrl: RecipePhotoLoader.genericFoodFallback,
        fit: BoxFit.cover,
        placeholder: (context, _) => const _ShimmerBox(),
        errorWidget: (context, _, __) => const _NeutralFoodFallback(),
      ),
    );
  }
}

// Shimmer skeleton during photo load
class _ShimmerBox extends StatefulWidget {
  const _ShimmerBox();

  @override
  State<_ShimmerBox> createState() => _ShimmerBoxState();
}

class _ShimmerBoxState extends State<_ShimmerBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  )..repeat();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, _) {
        return Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: const Alignment(-1.5, 0),
              end: const Alignment(1.5, 0),
              colors: [
                AppColors.cream,
                AppColors.cream.withValues(alpha: 0.6),
                AppColors.cream,
              ],
              stops: [
                (_ctrl.value - 0.3).clamp(0.0, 1.0),
                _ctrl.value.clamp(0.0, 1.0),
                (_ctrl.value + 0.3).clamp(0.0, 1.0),
              ],
            ),
          ),
        );
      },
    );
  }
}

// Neutral food-themed fallback: warm culinary gradient with subtle cutlery motif (NO emoji)
class _NeutralFoodFallback extends StatelessWidget {
  const _NeutralFoodFallback();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFF3E0), Color(0xFFFFE0B2)],
        ),
      ),
      child: Center(
        child: Icon(
          Icons.restaurant_rounded,
          size: 48,
          color: AppColors.orange.withValues(alpha: 0.4),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// _Pill chip
// ─────────────────────────────────────────────────────────────────────────────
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
