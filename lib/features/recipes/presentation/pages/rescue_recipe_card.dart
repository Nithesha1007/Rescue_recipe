import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:rescue_recipe/features/recipes/presentation/widgets/recipe_image.dart';

import '../../../../core/theme/app_theme.dart';
import '../../domain/entities/ranked_recipe.dart';


/// One card style for the whole Rescue tab (same look as the hero card).
/// Put this file at: features/recipes/presentation/widgets/rescue_recipe_card.dart
class RescueRecipeCard extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;
    final recipe = ranked.recipe;

    final missing = ranked.missingIngredients.length;
    final needMore = ranked.needMoreIngredients.length;
    final allOnHand = missing == 0 && needMore == 0;

    return Container(
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.5)),
        boxShadow: [
          BoxShadow(
            color: AppColors.ink.withValues(alpha: 0.07),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ───────── IMAGE + OVERLAYS ─────────
          InkWell(
            onTap: () {
              HapticFeedback.lightImpact();
              onView();
            },
            child: SizedBox(
              height: featured ? 240 : 200,
              width: double.infinity,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // SizedBox.expand => image always fills full card width
                  SizedBox.expand(
                    child: RecipeImage(
                      recipe: recipe,
                      photoUrl: photoUrl,
                      borderRadius: BorderRadius.zero,
                      showCreditBadge: false,
                    ),
                  ),
                  // bottom gradient so title is always readable
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: const [0.0, 0.45, 1.0],
                        colors: [
                          AppColors.ink.withValues(alpha: 0.25),
                          Colors.transparent,
                          AppColors.ink.withValues(alpha: 0.78),
                        ],
                      ),
                    ),
                  ),
                  if (badgeLabel != null)
                    Positioned(
                      top: 14,
                      left: 14,
                      child: _Pill(
                        icon: badgeIcon,
                        label: badgeLabel!,
                        background: AppColors.orange,
                        foreground: AppColors.white,
                      ),
                    ),
                  if (onBookmarkTap != null)
                    Positioned(
                      top: 8,
                      right: 8,
                      child: IconButton(
                        onPressed: onBookmarkTap,
                        tooltip: isSaved ? 'Remove from saved' : 'Save recipe',
                        icon: CircleAvatar(
                          backgroundColor: AppColors.black45,
                          child: Icon(
                            isSaved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
                            color: isSaved ? AppColors.orange : AppColors.white,
                            size: 20,
                          ),
                        ),
                      ),
                    ),
                  Positioned(
                    left: 16,
                    right: 16,
                    bottom: 14,
                    child: Text(
                      recipe.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: (featured ? text.headlineSmall : text.titleLarge)?.copyWith(
                        color: AppColors.white,
                        fontWeight: FontWeight.w800,
                        height: 1.15,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // ───────── BODY ─────────
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.md, AppSpacing.md, AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  ranked.reason,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
                ),
                const SizedBox(height: AppSpacing.sm),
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
                      background: scheme.surfaceContainerHighest.withValues(alpha: 0.7),
                      foreground: scheme.onSurface,
                    ),
                    _Pill(
                      icon: allOnHand ? Icons.check_circle_outline : Icons.add_shopping_cart_rounded,
                      label: allOnHand ? 'All on hand' : '${missing + needMore} to buy',
                      background: (allOnHand ? AppColors.low : AppColors.orange).withValues(alpha: 0.12),
                      foreground: allOnHand ? AppColors.low : AppColors.orangeDark,
                    ),
                  ],
                ),
                if (recipe.substitutions.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Row(
                    children: [
                      const Icon(Icons.swap_horiz_rounded, size: 16, color: AppColors.orange),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Substitute with ${recipe.substitutions.first.substitute}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.bodySmall?.copyWith(color: AppColors.inkSoft),
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          HapticFeedback.lightImpact();
                          onView();
                        },
                        icon: const Icon(Icons.menu_book_rounded, size: 18),
                        label: const FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text('View recipe', maxLines: 1),
                        ),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(46),
                          foregroundColor: AppColors.orangeDark,
                          side: BorderSide(color: AppColors.orange.withValues(alpha: 0.5)),
                          shape: const StadiumBorder(),
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () {
                          HapticFeedback.mediumImpact();
                          onStartCooking();
                        },
                        icon: const Icon(Icons.play_arrow_rounded, size: 20),
                        label: const FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text('Start cooking', maxLines: 1),
                        ),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(46),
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