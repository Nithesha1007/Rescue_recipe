import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/theme/app_theme.dart';
import '../../domain/entities/ranked_recipe.dart';
import 'recipe_image.dart';

enum RescueButtonStyle 

 { 
 outlined, filled 

 }

/// Pill action button used for "View recipe" and "Start cooking".

class RescueActionButton extends StatefulWidget

 {
  const RescueActionButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
    this.style = RescueButtonStyle.outlined,
  });

  final String label;
  final IconData icon;
  final VoidCallback onPressed;
  final RescueButtonStyle style;

  @override
  State<RescueActionButton> createState() => _RescueActionButtonState();
}

class _RescueActionButtonState extends State<RescueActionButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final filled = widget.style == RescueButtonStyle.filled;
    final scheme = Theme.of(context).colorScheme;
    final fg = filled ? AppColors.white : AppColors.orangeDark;

    return AnimatedScale(
      scale: _down ? 0.97 : 1.0,
      duration: const Duration(milliseconds: 90),
      child: Material(
        color: Colors.transparent,
        child: Ink(
          height: 48,
          decoration: BoxDecoration(
            gradient: filled
                ? const LinearGradient(colors: [AppColors.orange, AppColors.orangeDark])
                : null,
            color: filled ? null : scheme.surface,
            borderRadius: BorderRadius.circular(AppRadius.pill),
            border: filled
                ? null
                : Border.all(color: AppColors.orange.withValues(alpha: 0.5), width: 1.2),
            boxShadow: filled
                ? [
                    BoxShadow(
                      color: AppColors.orange.withValues(alpha: 0.3),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : null,
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadius.pill),
            onHighlightChanged: (v) => setState(() => _down = v),
            onTap: () {
              HapticFeedback.lightImpact();
              widget.onPressed();
            },
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(widget.icon, size: 20, color: fg),
                      const SizedBox(width: 8),
                      Text(
                        widget.label,
                        maxLines: 1,
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: fg,
                          fontWeight: FontWeight.w700,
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
    );
  }
}

class _MetaChip extends StatelessWidget {
  const _MetaChip({required this.icon, required this.label, this.color});

  final IconData icon;
  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final c = color ?? scheme.onSurfaceVariant;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: (color ?? scheme.onSurfaceVariant).withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: c),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: c,
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Today's rescue mission: photo with title over a scrim, then reason, chips, meter and two buttons.
class RescueHeroCardV2 extends StatelessWidget {
  const RescueHeroCardV2({
    super.key,
    required this.rankedRecipe,
    required this.photoUrl,
    required this.onViewRecipe,
    required this.onStartCooking,
  });

  final RankedRecipe rankedRecipe;
  final String? photoUrl;
  final VoidCallback onViewRecipe;
  final VoidCallback onStartCooking;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final recipe = rankedRecipe.recipe;
    final hasExpiring = rankedRecipe.totalExpiringCount > 0;
    final missing = rankedRecipe.missingIngredients.length;

    return Container(
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.5)),
        boxShadow: [
          BoxShadow(
            color: AppColors.ink.withValues(alpha: 0.08),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.xl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AspectRatio(
              aspectRatio: 16 / 9,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  RecipeImage(
                    recipe: recipe,
                    photoUrl: photoUrl,
                    borderRadius: BorderRadius.zero,
                    showCreditBadge: false,
                    fillParent: true,
                  ),
                  if (photoUrl != null && photoUrl!.isNotEmpty)
                    IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            stops: const [0.35, 1.0],
                            colors: [
                              Colors.transparent,
                              AppColors.ink.withValues(alpha: 0.72),
                            ],
                          ),
                        ),
                      ),
                    ),
                  Positioned(
                    top: 12,
                    left: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: AppColors.orange,
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.bolt_rounded, size: 14, color: AppColors.white),
                          const SizedBox(width: 4),
                          Text(
                            "Today's rescue mission",
                            style: AppTypography.chipLabel.copyWith(
                              color: AppColors.white,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (photoUrl != null && photoUrl!.isNotEmpty)
                    Positioned(
                      left: 16,
                      right: 16,
                      bottom: 12,
                      child: Text(
                        recipe.title,
                        maxLines: 2,
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontFamily: AppTypography.headingFont,
                          color: AppColors.white,
                          fontWeight: FontWeight.w700,
                          height: 1.15,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    rankedRecipe.reason,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      _MetaChip(
                        icon: Icons.timer_outlined,
                        label: '${recipe.minutes} min',
                        color: AppColors.orangeDark,
                      ),
                      _MetaChip(icon: Icons.speed_rounded, label: recipe.difficulty),
                      _MetaChip(
                        icon: missing == 0
                            ? Icons.check_circle_outline_rounded
                            : Icons.shopping_basket_outlined,
                        label: missing == 0 ? 'All on hand' : 'Missing $missing',
                        color: missing == 0 ? AppColors.low : AppColors.orangeDark,
                      ),
                    ],
                  ),
                  if (hasExpiring) ...[
                    const SizedBox(height: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      child: LinearProgressIndicator(
                        value: rankedRecipe.coverageScore.clamp(0.0, 1.0),
                        minHeight: 6,
                        backgroundColor: scheme.surfaceContainerHighest,
                        valueColor: const AlwaysStoppedAnimation<Color>(AppColors.orange),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Uses ${rankedRecipe.coveredExpiringCount} of ${rankedRecipe.totalExpiringCount} expiring items',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: RescueActionButton(
                          label: 'View recipe',
                          icon: Icons.menu_book_rounded,
                          onPressed: onViewRecipe,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: RescueActionButton(
                          label: 'Start cooking',
                          icon: Icons.play_arrow_rounded,
                          style: RescueButtonStyle.filled,
                          onPressed: onStartCooking,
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
    );
  }
}

/// Compact recipe card: full-width photo, bookmark chip, title, reason, chips.
class RecipePhotoCard extends StatelessWidget {
  const RecipePhotoCard({
    super.key,
    required this.item,
    required this.photoUrl,
    required this.isSaved,
    required this.onTap,
    required this.onBookmarkTap,
  });

  final RankedRecipe item;
  final String? photoUrl;
  final bool isSaved;
  final VoidCallback onTap;
  final VoidCallback onBookmarkTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final recipe = item.recipe;
    final missing = item.missingIngredients.length;
    final badgeLabels = item.badges.map((b) => b.label).take(2).toList();

    return Container(
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.5)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AspectRatio(
                  aspectRatio: 16 / 9,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      RecipeImage(
                        recipe: recipe,
                        photoUrl: photoUrl,
                        borderRadius: BorderRadius.zero,
                        showCreditBadge: false,
                        fillParent: true,
                      ),
                      if (photoUrl != null && photoUrl!.isNotEmpty) ...[
                        Positioned.fill(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                stops: const [0.35, 1.0],
                                colors: [
                                  Colors.transparent,
                                  AppColors.ink.withValues(alpha: 0.78),
                                ],
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          left: 12,
                          right: 12,
                          bottom: 10,
                          child: Text(
                            recipe.title,
                            maxLines: 2,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontFamily: AppTypography.headingFont,
                              color: AppColors.white,
                              fontWeight: FontWeight.w700,
                              height: 1.2,
                            ),
                          ),
                        ),
                      ],
                      Positioned(
                        top: 8,
                        right: 8,
                        child: Material(
                          color: AppColors.white.withValues(alpha: 0.9),
                          shape: const CircleBorder(),
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: () {
                              HapticFeedback.lightImpact();
                              onBookmarkTap();
                            },
                            child: SizedBox(
                              width: 40,
                              height: 40,
                              child: Icon(
                                isSaved
                                    ? Icons.bookmark_rounded
                                    : Icons.bookmark_border_rounded,
                                size: 22,
                                color: isSaved ? AppColors.orange : AppColors.ink,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.reason,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          _MetaChip(
                            icon: Icons.timer_outlined,
                            label: '${recipe.minutes} min',
                            color: AppColors.orangeDark,
                          ),
                          for (final b in badgeLabels)
                            _MetaChip(icon: Icons.label_outline_rounded, label: b),
                          if (missing > 0)
                            _MetaChip(
                              icon: Icons.shopping_basket_outlined,
                              label: 'Missing $missing',
                              color: AppColors.orangeDark,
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
      ),
    );
  }
}