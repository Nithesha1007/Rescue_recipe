import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/domain/ingredient_emoji.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/priority_chip.dart';
import '../../../recipes/domain/services/media_resolver.dart';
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

  Future<void> _resolvePhoto() async {
    if (sl.isRegistered<MediaResolver>()) {
      try {
        final res = await sl<MediaResolver>().resolveIngredientMedia(
          ingredientName: _current.name,
        );
        if (mounted && res?.url != null) {
          setState(() {
            _photoUrl = res!.url;
          });
          return;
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
        SnackBar(content: Text('Updated ${_current.displayName}: ${remaining.toStringAsFixed(1)} ${_current.unit ?? ""} left')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final emoji = IngredientEmoji.forIngredient(_current.name);
    final qtyStr = _current.quantityLabel;
    final daysLeft = _current.daysLeft();
    final category = IngredientCatalog.getCategory(_current.name);

    return DraggableScrollableSheet(
      initialChildSize: 0.82,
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
              Center(
                child: Container(
                  margin: const EdgeInsets.only(top: 12, bottom: 8),
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.outlineVariant,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),

              Expanded(
                child: ListView(
                  controller: scrollController,
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadius.lg),
                      child: Container(
                        height: 180,
                        width: double.infinity,
                        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            if (_photoUrl != null)
                              CachedNetworkImage(
                                imageUrl: _photoUrl!,
                                fit: BoxFit.cover,
                                width: double.infinity,
                                height: 180,
                                placeholder: (_, __) => Text(emoji, style: AppTypography.giantEmoji),
                                errorWidget: (_, __, ___) => Text(emoji, style: AppTypography.giantEmoji),
                              )
                            else
                              Text(emoji, style: AppTypography.giantEmoji),
                            Positioned(
                              top: AppSpacing.sm,
                              right: AppSpacing.sm,
                              child: PriorityChip(priority: _current.priority()),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),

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
                                style: text.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${category.displayName} • ${_current.storage.displayName}',
                                style: text.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(_current.storage.icon, size: 16, color: theme.colorScheme.primary),
                              const SizedBox(width: 4),
                              Text(_current.storage.displayName, style: text.labelSmall),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.lg),

                    AppCard(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  Icon(Icons.event_outlined, size: 20, color: theme.colorScheme.onSurfaceVariant),
                                  const SizedBox(width: 8),
                                  Text('Expiry Status', style: text.bodyMedium),
                                ],
                              ),
                              Text(
                                daysLeft == null
                                    ? 'No date set'
                                    : daysLeft < 0
                                        ? 'Expired ${-daysLeft}d ago'
                                        : daysLeft == 0
                                            ? 'Expires today!'
                                            : '$daysLeft days left',
                                style: text.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: daysLeft != null && daysLeft <= 2 ? AppColors.critical : null,
                                ),
                              ),
                            ],
                          ),
                          const Divider(height: AppSpacing.lg),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  Icon(Icons.inventory_2_outlined, size: 20, color: theme.colorScheme.onSurfaceVariant),
                                  const SizedBox(width: 8),
                                  Text('Current Stock', style: text.bodyMedium),
                                ],
                              ),
                              Text(
                                qtyStr,
                                style: text.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),

                    if (_current.quantity != null && _current.quantity! > 1) ...[
                      Text('Quick Stock Use', style: text.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
                      const SizedBox(height: AppSpacing.xs),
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
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                IconButton(
                                  icon: const Icon(Icons.remove_circle_outline),
                                  onPressed: _usedAmount > 0.5 ? () => setState(() => _usedAmount -= 0.5) : null,
                                ),
                                Text(
                                  'Use ${_usedAmount.toStringAsFixed(1)} of ${_current.quantity!.toStringAsFixed(1)}',
                                  style: text.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.add_circle_outline),
                                  onPressed: _usedAmount < _current.quantity! ? () => setState(() => _usedAmount += 0.5) : null,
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
                      const SizedBox(height: AppSpacing.lg),
                    ],

                    AppButton(
                      label: 'Find Recipes with this item',
                      icon: Icons.soup_kitchen_rounded,
                      variant: AppButtonVariant.filled,
                      onPressed: () {
                        Navigator.pop(context);
                        widget.onFindRecipes();
                      },
                    ),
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
