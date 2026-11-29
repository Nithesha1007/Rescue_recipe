import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../settings/domain/entities/cuisine_tag.dart';
import '../../domain/entities/diet_tag.dart';

class RecipeFilterBottomSheet extends StatefulWidget {
  const RecipeFilterBottomSheet({
    super.key,
    required this.initialTime,
    required this.initialDiet,
    required this.initialCuisine,
    required this.initialExclude,
    required this.onApply,
  });

  final int? initialTime;
  final DietTag initialDiet;
  final CuisineTag initialCuisine;
  final String? initialExclude;
  final void Function({
    int? maxMinutes,
    DietTag? diet,
    CuisineTag? cuisine,
    String? excludeIngredient,
    bool reset,
  }) onApply;

  @override
  State<RecipeFilterBottomSheet> createState() => _RecipeFilterBottomSheetState();
}

class _RecipeFilterBottomSheetState extends State<RecipeFilterBottomSheet> {
  late int? _time;
  late DietTag _diet;
  late CuisineTag _cuisine;
  late final TextEditingController _excludeController;

  @override
  void initState() {
    super.initState();
    _time = widget.initialTime;
    _diet = widget.initialDiet;
    _cuisine = widget.initialCuisine;
    _excludeController = TextEditingController(text: widget.initialExclude ?? '');
  }

  @override
  void dispose() {
    _excludeController.dispose();
    super.dispose();
  }

  int get _filterCount {
    int count = 0;
    if (_time != null) count++;
    if (_diet != DietTag.none) count++;
    if (_cuisine != CuisineTag.any) count++;
    if (_excludeController.text.trim().isNotEmpty) count++;
    return count;
  }

  IconData _dietIcon(DietTag tag) {
    switch (tag) {
      case DietTag.vegetarian:
        return Icons.eco_rounded;
      case DietTag.vegan:
        return Icons.spa_rounded;
      case DietTag.eggFree:
        return Icons.egg_outlined;
      case DietTag.dairyFree:
        return Icons.water_drop_outlined;
      case DietTag.glutenFree:
        return Icons.grain_rounded;
      case DietTag.nonVegetarian:
        return Icons.restaurant_rounded;
      case DietTag.none:
        return Icons.all_inclusive_rounded;
    }
  }

  IconData _cuisineIcon(CuisineTag tag) {
    switch (tag) {
      case CuisineTag.southIndian:
        return Icons.rice_bowl_rounded;
      case CuisineTag.northIndian:
        return Icons.dinner_dining_rounded;
      case CuisineTag.chinese:
        return Icons.ramen_dining_rounded;
      case CuisineTag.continental:
        return Icons.local_pizza_rounded;
      case CuisineTag.snacks:
        return Icons.bakery_dining_rounded;
      case CuisineTag.any:
        return Icons.public_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return DraggableScrollableSheet(
      initialChildSize: 0.85,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      expand: false,
      builder: (context, scrollController) {
        return Container(
          decoration: BoxDecoration(
            color: scheme.surface,
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(AppRadius.xl),
            ),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              children: [
                // Drag handle
                Center(
                  child: Container(
                    margin: const EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.xs),
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: scheme.outlineVariant,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                  ),
                ),

                // Header
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                    vertical: AppSpacing.xs,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                'Filter Recipes',
                                style: context.text.titleMedium?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (_filterCount > 0) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: AppColors.orange.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(AppRadius.pill),
                                ),
                                child: Text(
                                  '$_filterCount active',
                                  style: context.text.labelSmall?.copyWith(
                                    color: AppColors.orange,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),

                // Scrollable Body
                Expanded(
                  child: ListView(
                    controller: scrollController,
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    children: [
                      // Time Limit
                      Row(
                        children: [
                          const Icon(Icons.timer_outlined, size: 16, color: AppColors.orange),
                          const SizedBox(width: 6),
                          Text(
                            'Max Cooking Time',
                            style: context.text.labelMedium?.copyWith(fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Wrap(
                        spacing: AppSpacing.xs,
                        runSpacing: AppSpacing.xs,
                        children: [null, 15, 30, 45].map((mins) {
                          final selected = _time == mins;
                          return ChoiceChip(
                            avatar: mins != null ? const Icon(Icons.bolt, size: 14) : null,
                            label: Text(mins == null ? 'Any time' : '≤ $mins min'),
                            selected: selected,
                            selectedColor: AppColors.orange.withValues(alpha: 0.2),
                            onSelected: (val) {
                              if (val) setState(() => _time = mins);
                            },
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: AppSpacing.md),

                      // Diet Preference
                      Row(
                        children: [
                          const Icon(Icons.eco_outlined, size: 16, color: AppColors.low),
                          const SizedBox(width: 6),
                          Text(
                            'Dietary Preference',
                            style: context.text.labelMedium?.copyWith(fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Wrap(
                        spacing: AppSpacing.xs,
                        runSpacing: AppSpacing.xs,
                        children: DietTag.values.map((tag) {
                          final selected = _diet == tag;
                          return ChoiceChip(
                            avatar: Icon(_dietIcon(tag), size: 14),
                            label: Text(tag.displayName),
                            selected: selected,
                            selectedColor: AppColors.orange.withValues(alpha: 0.2),
                            onSelected: (val) {
                              if (val) setState(() => _diet = tag);
                            },
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: AppSpacing.md),

                      // Cuisine Preference
                      Row(
                        children: [
                          const Icon(Icons.public_rounded, size: 16, color: AppColors.orange),
                          const SizedBox(width: 6),
                          Text(
                            'Cuisine Preference',
                            style: context.text.labelMedium?.copyWith(fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Wrap(
                        spacing: AppSpacing.xs,
                        runSpacing: AppSpacing.xs,
                        children: CuisineTag.values.map((c) {
                          final selected = _cuisine == c;
                          return ChoiceChip(
                            avatar: Icon(_cuisineIcon(c), size: 14),
                            label: Text(c.displayName),
                            selected: selected,
                            selectedColor: AppColors.orange.withValues(alpha: 0.2),
                            onSelected: (val) {
                              if (val) setState(() => _cuisine = c);
                            },
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: AppSpacing.md),

                      // Exclude Ingredient
                      Row(
                        children: [
                          const Icon(Icons.block_rounded, size: 16, color: AppColors.critical),
                          const SizedBox(width: 6),
                          Text(
                            'Exclude Ingredient',
                            style: context.text.labelMedium?.copyWith(fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      TextField(
                        controller: _excludeController,
                        decoration: InputDecoration(
                          hintText: 'e.g. peanuts, dairy, mushrooms',
                          prefixIcon: const Icon(Icons.block_rounded),
                          suffixIcon: _excludeController.text.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.clear_rounded),
                                  onPressed: () {
                                    _excludeController.clear();
                                    setState(() {});
                                  },
                                )
                              : null,
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                    ],
                  ),
                ),

                // Sticky Footer with Reset & Apply
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: scheme.surface,
                    border: Border(
                      top: BorderSide(color: scheme.outlineVariant),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: AppButton(
                          label: 'Reset',
                          variant: AppButtonVariant.outlined,
                          onPressed: () {
                            widget.onApply(reset: true);
                            Navigator.of(context).pop();
                          },
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: AppButton(
                          label: 'Apply',
                          variant: AppButtonVariant.filled,
                          onPressed: () {
                            widget.onApply(
                              maxMinutes: _time,
                              diet: _diet,
                              cuisine: _cuisine,
                              excludeIngredient: _excludeController.text.trim().isNotEmpty
                                  ? _excludeController.text.trim().toLowerCase()
                                  : null,
                            );
                            Navigator.of(context).pop();
                          },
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
    );
  }
}
