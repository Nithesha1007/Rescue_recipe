import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/domain/expiry_priority.dart';
import '../../../../core/domain/ingredient_emoji.dart';
import '../../../../core/domain/ingredient_vocabulary.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/priority_chip.dart';
import '../../../recipes/domain/entities/ranked_recipe.dart';
import '../../../recipes/domain/services/media_resolver.dart';
import '../../../recipes/presentation/cubit/rescue_suggestions_cubit.dart';
import '../../../recipes/presentation/pages/recipe_detail_page.dart';
import '../../../recipes/presentation/widgets/recipe_image.dart';
import '../../domain/entities/ingredient.dart';
import '../../domain/utils/ingredient_catalog.dart';
import '../cubit/inventory_cubit.dart';
import 'ingredient_form_sheet.dart';

class IngredientDetailsSheet extends StatefulWidget {
  const IngredientDetailsSheet({
    super.key,
    required this.ingredient,
    required this.onFindRecipes,
  });

  final Ingredient ingredient;
  final VoidCallback onFindRecipes;

  static Future<void> show(
    BuildContext context, {
    required Ingredient ingredient,
    required VoidCallback onFindRecipes,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => IngredientDetailsSheet(
        ingredient: ingredient,
        onFindRecipes: onFindRecipes,
      ),
    );
  }

  @override
  State<IngredientDetailsSheet> createState() => _IngredientDetailsSheetState();
}

class _IngredientDetailsSheetState extends State<IngredientDetailsSheet> {
  late Ingredient _current;
  String? _photoUrl;
  double _usedAmount = 1.0;

  @override
  void initState() {
    super.initState();
    _current = widget.ingredient;
    _resolvePhoto();
  }

  bool get _shouldShowPhoto {
    final cat = IngredientCatalog.getCategory(_current.name);
    return cat == IngredientCategory.vegetables ||
        cat == IngredientCategory.fruits ||
        _current.name.toLowerCase().contains('herb');
  }

  Future<void> _resolvePhoto() async {
    if (!_shouldShowPhoto) return;
    if (sl.isRegistered<MediaResolver>()) {
      try {
        final res = await sl<MediaResolver>().resolveIngredientMedia(
          ingredientName: _current.name,
        );
        if (mounted && res?.url != null) {
          setState(() {
            _photoUrl = res!.url;
          });
        }
      } catch (_) {}
    }
  }

  void _updateQuantityRemaining() {
    final curQty = _current.quantity ?? 1.0;
    if (_usedAmount >= curQty) {
      context.read<InventoryCubit>().markUsed(_current.id);
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Used all ${_current.displayName}!')),
      );
    } else {
      final remaining = curQty - _usedAmount;
      final updated = _current.copyWith(quantity: () => remaining);
      context.read<InventoryCubit>().update(updated);
      setState(() {
        _current = updated;
        _usedAmount = 1.0;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Updated ${_current.displayName}: ${remaining % 1 == 0 ? remaining.toInt() : remaining.toStringAsFixed(1)} ${_current.unit ?? ""} left',
          ),
        ),
      );
    }
  }

  Future<void> _pickExpiryDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _current.expiryDate ?? DateTime.now(),
      firstDate: DateTime.now().subtract(const Duration(days: 7)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) {
      final updated = _current.copyWith(expiryDate: () => picked);
      if (mounted) {
        context.read<InventoryCubit>().update(updated);
        setState(() => _current = updated);
      }
    }
  }

  List<RankedRecipe> _getMatchingRecipes() {
    RescueSuggestionsCubit? cubit;
    try {
      cubit = context.read<RescueSuggestionsCubit>();
    } catch (_) {
      if (sl.isRegistered<RescueSuggestionsCubit>()) {
        cubit = sl<RescueSuggestionsCubit>();
      }
    }
    if (cubit == null) return const [];

    final canonical = IngredientVocabulary.resolve(_current.name).toLowerCase();
    return cubit.state.allRankedPool.where((r) {
      return r.recipe.ingredients.any((ri) {
        final riName = IngredientVocabulary.resolve(ri.name).toLowerCase();
        return riName == canonical ||
            riName.contains(canonical) ||
            canonical.contains(riName);
      });
    }).take(3).toList();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final tokens = context.tokens;
    final emoji = IngredientEmoji.forIngredient(_current.name);
    final qtyStr = _current.quantityLabel;
    final daysLeft = _current.daysLeft();
    final priority = _current.priority();
    final category = IngredientCatalog.getCategory(_current.name);
    final matchingRecipes = _getMatchingRecipes();

    final Color priorityColor = switch (priority) {
      ExpiryPriority.expired => AppColors.expired,
      ExpiryPriority.critical => AppColors.critical,
      ExpiryPriority.high => AppColors.high,
      ExpiryPriority.medium => AppColors.medium,
      ExpiryPriority.low => AppColors.low,
      ExpiryPriority.unknown => AppColors.unknown,
    };

    return DraggableScrollableSheet(
      initialChildSize: 0.88,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (ctx, scrollController) {
        return Container(
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
          ),
          child: Column(
            children: [
              // Sheet Handle
              Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.outlineVariant,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                ),
              ),

              // Scrollable Details
              Expanded(
                child: ListView(
                  key: const Key('ingredient_details_scroll'),
                  controller: scrollController,
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.xs),
                  children: [
                    // Priority-Tinted Header with Photo / Emoji
                    Container(
                      height: 180,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            priorityColor.withValues(alpha: 0.18),
                            theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(AppRadius.lg),
                        border: Border.all(color: tokens.hairline),
                      ),
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          if (_photoUrl != null)
                            ClipRRect(
                              borderRadius: BorderRadius.circular(AppRadius.lg),
                              child: CachedNetworkImage(
                                imageUrl: _photoUrl!,
                                fit: BoxFit.cover,
                                width: double.infinity,
                                height: 180,
                                placeholder: (_, __) => Center(child: Text(emoji, style: AppTypography.giantEmoji)),
                                errorWidget: (_, __, ___) => Center(child: Text(emoji, style: AppTypography.giantEmoji)),
                              ),
                            )
                          else
                            Center(child: Text(emoji, style: AppTypography.giantEmoji)),
                          Positioned(
                            top: AppSpacing.sm,
                            right: AppSpacing.sm,
                            child: PriorityChip(priority: priority),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: AppSpacing.md),

                    // Title, Category, Storage and Status Badge
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _current.displayName,
                                style: text.headlineSmall?.copyWith(
                                  fontWeight: FontWeight.bold,
                                  fontFamily: AppTypography.headingFont,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${category.emoji} ${category.displayName} • ${_current.storage.displayName}',
                                style: text.bodyMedium?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: priorityColor.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                            border: Border.all(color: priorityColor.withValues(alpha: 0.3)),
                          ),
                          child: Text(
                            daysLeft == null
                                ? 'No date'
                                : daysLeft < 0
                                    ? 'Expired ${-daysLeft}d ago'
                                    : daysLeft == 0
                                        ? 'Expires today'
                                        : '$daysLeft days left',
                            style: text.labelSmall?.copyWith(
                              color: priorityColor,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: AppSpacing.md),

                    // Context Banner per Priority State
                    if (priority == ExpiryPriority.expired) ...[
                      Container(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        decoration: BoxDecoration(
                          color: AppColors.critical.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(AppRadius.md),
                          border: Border.all(color: AppColors.critical.withValues(alpha: 0.3)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.warning_amber_rounded, color: AppColors.critical, size: 24),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: Text(
                                'Past its date. Check before use or discard.',
                                style: text.bodySmall?.copyWith(
                                  color: AppColors.critical,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                    ] else if (priority == ExpiryPriority.critical || priority == ExpiryPriority.high) ...[
                      Container(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        decoration: BoxDecoration(
                          color: AppColors.orange.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(AppRadius.md),
                          border: Border.all(color: AppColors.orange.withValues(alpha: 0.3)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.priority_high_rounded, color: AppColors.orangeDark, size: 22),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Use today',
                                    style: text.bodyMedium?.copyWith(
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.orangeDark,
                                    ),
                                  ),
                                  if (matchingRecipes.isNotEmpty) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      'Top rescue: ${matchingRecipes.first.recipe.title}',
                                      style: text.bodySmall?.copyWith(color: theme.colorScheme.onSurface),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            if (matchingRecipes.isNotEmpty)
                              TextButton(
                                onPressed: () {
                                  Navigator.pop(context);
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => RecipeDetailPage(rankedRecipe: matchingRecipes.first),
                                    ),
                                  );
                                },
                                child: const Text('Cook', style: TextStyle(fontWeight: FontWeight.bold)),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                    ] else if (priority == ExpiryPriority.medium || priority == ExpiryPriority.low) ...[
                      Container(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
                          borderRadius: BorderRadius.circular(AppRadius.md),
                          border: Border.all(color: tokens.hairline),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.calendar_today_outlined, color: theme.colorScheme.primary, size: 20),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Plan it',
                                    style: text.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                                  ),
                                  if (matchingRecipes.isNotEmpty) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      '${matchingRecipes.length} recipes ready with this item',
                                      style: text.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                    ] else if (daysLeft == null) ...[
                      Container(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
                          borderRadius: BorderRadius.circular(AppRadius.md),
                          border: Border.all(color: tokens.hairline),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.help_outline_rounded, color: theme.colorScheme.onSurfaceVariant, size: 20),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: Text(
                                'No expiry date set. Add expiry to track freshness.',
                                style: text.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                              ),
                            ),
                            TextButton.icon(
                              icon: const Icon(Icons.add, size: 16),
                              label: const Text('Add expiry'),
                              onPressed: _pickExpiryDate,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                    ],

                    // Facts Card
                    AppCard(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: Column(
                        children: [
                          _buildFactRow(
                            context: context,
                            icon: Icons.event_outlined,
                            label: 'Expiry Status',
                            value: daysLeft == null
                                ? 'No date set'
                                : daysLeft < 0
                                    ? 'Expired ${-daysLeft}d ago'
                                    : daysLeft == 0
                                        ? 'Expires today!'
                                        : '$daysLeft days left',
                            valueColor: daysLeft != null && daysLeft <= 2 ? AppColors.critical : null,
                          ),
                          const Divider(height: AppSpacing.md),
                          _buildFactRow(
                            context: context,
                            icon: Icons.inventory_2_outlined,
                            label: 'Current Quantity',
                            value: qtyStr,
                          ),
                          const Divider(height: AppSpacing.md),
                          _buildFactRow(
                            context: context,
                            icon: _current.storage.icon,
                            label: 'Storage Location',
                            value: _current.storage.displayName,
                          ),
                          const Divider(height: AppSpacing.md),
                          _buildFactRow(
                            context: context,
                            icon: Icons.history_rounded,
                            label: 'Added On',
                            value: '${_current.addedAt.day}/${_current.addedAt.month}/${_current.addedAt.year}',
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: AppSpacing.md),

                    // Quick Stock Use Stepper
                    if (_current.quantity != null && _current.quantity! > 1) ...[
                      Text('Quick Stock Use', style: text.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 4),
                      Text(
                        'Using part of this item? Deduct quantity here:',
                        style: text.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Container(
                        padding: const EdgeInsets.all(AppSpacing.sm),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
                          borderRadius: BorderRadius.circular(AppRadius.md),
                          border: Border.all(color: tokens.hairline),
                        ),
                        child: Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: AppSpacing.sm,
                          runSpacing: AppSpacing.xs,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  icon: const Icon(Icons.remove_circle_outline),
                                  onPressed: _usedAmount > 0.5 ? () => setState(() => _usedAmount -= 0.5) : null,
                                ),
                                Text(
                                  'Use ${_usedAmount % 1 == 0 ? _usedAmount.toInt() : _usedAmount.toStringAsFixed(1)} of ${_current.quantity! % 1 == 0 ? _current.quantity!.toInt() : _current.quantity!.toStringAsFixed(1)}',
                                  style: text.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.add_circle_outline),
                                  onPressed: _usedAmount < _current.quantity!
                                      ? () => setState(() => _usedAmount += 0.5)
                                      : null,
                                ),
                              ],
                            ),
                            TextButton.icon(
                              icon: const Icon(Icons.check, size: 18),
                              label: const Text('Update'),
                              onPressed: _updateQuantityRemaining,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                    ],

                    // "Recipes with this item" horizontal carousel
                    if (matchingRecipes.isNotEmpty) ...[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Recipes with ${_current.displayName}',
                            style: text.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                          ),
                          Text(
                            '${matchingRecipes.length} ready',
                            style: text.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      SizedBox(
                        height: 140,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: matchingRecipes.length,
                          separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.sm),
                          itemBuilder: (context, index) {
                            final ranked = matchingRecipes[index];
                            return GestureDetector(
                              onTap: () {
                                Navigator.pop(context);
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => RecipeDetailPage(rankedRecipe: ranked),
                                  ),
                                );
                              },
                              child: Container(
                                width: 180,
                                decoration: BoxDecoration(
                                  color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
                                  borderRadius: BorderRadius.circular(AppRadius.md),
                                  border: Border.all(color: tokens.hairline),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    ClipRRect(
                                      borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.md)),
                                      child: SizedBox(
                                        height: 80,
                                        width: double.infinity,
                                        child: RecipeImage(
                                          recipe: ranked.recipe,
                                          height: 80,
                                          enableHero: false,
                                        ),
                                      ),
                                    ),
                                    Padding(
                                      padding: const EdgeInsets.all(AppSpacing.xs),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            ranked.recipe.title,
                                            style: text.labelMedium?.copyWith(fontWeight: FontWeight.bold),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          Text(
                                            '${ranked.recipe.minutes}m • ${(ranked.totalScore * 100).toInt()}% match',
                                            style: text.bodySmall?.copyWith(
                                              color: theme.colorScheme.onSurfaceVariant,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                    ],

                    // Prioritized Actions by State
                    if (priority == ExpiryPriority.expired) ...[
                      AppButton(
                        label: 'Mark Discarded',
                        icon: Icons.delete_outline_rounded,
                        variant: AppButtonVariant.filled,
                        onPressed: () {
                          context.read<InventoryCubit>().markDiscarded(_current.id);
                          Navigator.pop(context);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Marked ${_current.displayName} as discarded.')),
                          );
                        },
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      AppButton(
                        label: 'Find Recipes with this item',
                        icon: Icons.soup_kitchen_rounded,
                        variant: AppButtonVariant.outlined,
                        onPressed: () {
                          Navigator.pop(context);
                          widget.onFindRecipes();
                        },
                      ),
                    ] else ...[
                      AppButton(
                        label: 'Find Recipes with this item',
                        icon: Icons.soup_kitchen_rounded,
                        variant: AppButtonVariant.filled,
                        onPressed: () {
                          Navigator.pop(context);
                          widget.onFindRecipes();
                        },
                      ),
                    ],

                    const SizedBox(height: AppSpacing.sm),

                    Row(
                      children: [
                        Expanded(
                          child: AppButton(
                            label: 'Mark Used',
                            icon: Icons.check_circle_outline_rounded,
                            variant: AppButtonVariant.tonal,
                            onPressed: () {
                              context.read<InventoryCubit>().markUsed(_current.id);
                              Navigator.pop(context);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('Marked ${_current.displayName} as used!')),
                              );
                            },
                          ),
                        ),
                        if (priority != ExpiryPriority.expired) ...[
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: AppButton(
                              label: 'Discarded',
                              icon: Icons.delete_outline_rounded,
                              variant: AppButtonVariant.tonal,
                              onPressed: () {
                                context.read<InventoryCubit>().markDiscarded(_current.id);
                                Navigator.pop(context);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text('Marked ${_current.displayName} as discarded.')),
                                );
                              },
                            ),
                          ),
                        ],
                      ],
                    ),

                    const SizedBox(height: AppSpacing.sm),

                    Row(
                      children: [
                        Expanded(
                          child: TextButton.icon(
                            icon: const Icon(Icons.edit_outlined),
                            label: const Text('Edit Ingredient'),
                            onPressed: () {
                              final cubit = context.read<InventoryCubit>();
                              Navigator.pop(context);
                              IngredientFormSheet.show(context, initial: _current).then((updated) {
                                if (updated != null) {
                                  cubit.update(updated);
                                }
                              });
                            },
                          ),
                        ),
                        Expanded(
                          child: TextButton.icon(
                            icon: const Icon(Icons.delete_forever, color: AppColors.critical),
                            label: const Text('Delete', style: TextStyle(color: AppColors.critical)),
                            onPressed: () {
                              context.read<InventoryCubit>().delete(_current.id);
                              Navigator.pop(context);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('Deleted ${_current.displayName}')),
                              );
                            },
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: AppSpacing.lg),

                    // Disclaimer Note
                    Center(
                      child: Text(
                        'Food safety reminder: Dates are estimates. Inspect smell, appearance, and texture before use.',
                        style: text.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.8),
                          fontStyle: FontStyle.italic,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildFactRow({
    required BuildContext context,
    required IconData icon,
    required String label,
    required String value,
    Color? valueColor,
  }) {
    final theme = Theme.of(context);
    final text = theme.textTheme;

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Row(
            children: [
              Icon(icon, size: 18, color: theme.colorScheme.onSurfaceVariant),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  label,
                  style: text.bodyMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Flexible(
          child: Text(
            value,
            style: text.bodyMedium?.copyWith(
              fontWeight: FontWeight.bold,
              color: valueColor,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.end,
          ),
        ),
      ],
    );
  }
}
