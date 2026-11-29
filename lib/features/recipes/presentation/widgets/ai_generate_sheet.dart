import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/domain/expiry_priority.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../ingredients/domain/entities/ingredient.dart';
import '../../../ingredients/presentation/cubit/inventory_cubit.dart';
import '../../../ingredients/presentation/cubit/inventory_state.dart';
import '../../../recipes/domain/entities/ranked_recipe.dart';
import '../../../recipes/presentation/cubit/rescue_suggestions_cubit.dart';
import '../pages/generated_recipes_page.dart';

class AiGenerateSheet extends StatefulWidget {
  const AiGenerateSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const AiGenerateSheet(),
    );
  }

  @override
  State<AiGenerateSheet> createState() => _AiGenerateSheetState();
}

class _AiGenerateSheetState extends State<AiGenerateSheet> {
  final Set<String> _selectedIngredientNames = {};
  String _selectedMealType = 'Any';
  int _maxTimeMinutes = 30;
  bool _isGenerating = false;

  static const List<String> _mealTypes = ['Any', 'Breakfast', 'Lunch', 'Dinner', 'Snacks', 'Quick meals'];

  @override
  void initState() {
    super.initState();
    final invState = context.read<InventoryCubit>().state;
    if (invState is InventoryLoaded) {
      final today = DateTime.now();
      for (final item in invState.items) {
        if (!item.status.isActive) continue;
        final p = item.priority(today: today);
        // Pre-select ONLY non-expired items that need attention soon
        if (p == ExpiryPriority.critical || p == ExpiryPriority.high || p == ExpiryPriority.medium) {
          _selectedIngredientNames.add(item.name.toLowerCase());
        }
      }
    }
  }

  void _selectAll(List<Ingredient> activeNonExpired) {
    setState(() {
      _selectedIngredientNames.clear();
      for (final item in activeNonExpired) {
        _selectedIngredientNames.add(item.name.toLowerCase());
      }
    });
  }

  void _clearSelection() {
    setState(() {
      _selectedIngredientNames.clear();
    });
  }

  void _generateRecipes(BuildContext context) {
    setState(() => _isGenerating = true);
    final cubit = context.read<RescueSuggestionsCubit>();
    final pool = cubit.state.allRankedPool;

    // Filter by max time and sort by match of selected ingredients
    final matches = List<RankedRecipe>.from(pool).where((r) {
      if (_maxTimeMinutes < r.recipe.minutes && _maxTimeMinutes < 45) {
        return false;
      }
      return true;
    }).toList();

    if (_selectedIngredientNames.isNotEmpty) {
      matches.sort((a, b) {
        final aCount = a.recipe.ingredients.where((i) => _selectedIngredientNames.contains(i.name.toLowerCase())).length;
        final bCount = b.recipe.ingredients.where((i) => _selectedIngredientNames.contains(i.name.toLowerCase())).length;
        if (aCount != bCount) return bCount.compareTo(aCount);
        return b.totalScore.compareTo(a.totalScore);
      });
    }

    Future.delayed(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      setState(() => _isGenerating = false);
      final nav = Navigator.of(context);
      nav.pop(); // Close sheet

      nav.push(
        MaterialPageRoute(
          builder: (_) => GeneratedRecipesPage(
            recipes: matches.take(6).toList(),
            selectedIngredients: _selectedIngredientNames.toList(),
            mealType: _selectedMealType,
            maxMinutes: _maxTimeMinutes,
            onChangeFilters: () {
              AiGenerateSheet.show(context);
            },
          ),
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;

    return DraggableScrollableSheet(
      initialChildSize: 0.85,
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
                    Row(
                      children: [
                        const Icon(Icons.auto_awesome_rounded, color: AppColors.orange, size: 28),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            'What can I cook today?',
                            style: text.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'AI Recipe Generator tailored to your inventory and constraints.',
                      style: text.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                    ),
                    const SizedBox(height: AppSpacing.lg),

                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Select Ingredients to Use', style: text.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
                        BlocBuilder<InventoryCubit, InventoryState>(
                          builder: (context, invState) {
                            if (invState is! InventoryLoaded) return const SizedBox.shrink();
                            final today = DateTime.now();
                            final nonExpired = invState.items.where((i) => i.status.isActive && i.priority(today: today) != ExpiryPriority.expired).toList();

                            return Row(
                              children: [
                                TextButton(
                                  style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                                  onPressed: () => _selectAll(nonExpired),
                                  child: const Text('Select all'),
                                ),
                                TextButton(
                                  style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                                  onPressed: _clearSelection,
                                  child: const Text('Clear'),
                                ),
                              ],
                            );
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),

                    BlocBuilder<InventoryCubit, InventoryState>(
                      builder: (context, invState) {
                        if (invState is! InventoryLoaded || invState.items.isEmpty) {
                          return const Text('No ingredients in kitchen yet.');
                        }

                        final today = DateTime.now();
                        return Wrap(
                          spacing: AppSpacing.xs,
                          runSpacing: AppSpacing.xs,
                          children: invState.items.map((item) {
                            final nameKey = item.name.toLowerCase();
                            final p = item.priority(today: today);
                            final isExpired = p == ExpiryPriority.expired;

                            if (isExpired) {
                              return Tooltip(
                                message: 'Expired item excluded from cooking generation',
                                child: Chip(
                                  label: Text('${item.displayName} (Expired)'),
                                  backgroundColor: AppColors.critical.withValues(alpha: 0.08),
                                  side: BorderSide(color: AppColors.critical.withValues(alpha: 0.3)),
                                  avatar: const Icon(Icons.block, size: 14, color: AppColors.critical),
                                ),
                              );
                            }

                            final isSel = _selectedIngredientNames.contains(nameKey);
                            return FilterChip(
                              label: Text(item.displayName),
                              selected: isSel,
                              selectedColor: AppColors.orange.withValues(alpha: 0.2),
                              onSelected: (sel) {
                                setState(() {
                                  if (sel) {
                                    _selectedIngredientNames.add(nameKey);
                                  } else {
                                    _selectedIngredientNames.remove(nameKey);
                                  }
                                });
                              },
                            );
                          }).toList(),
                        );
                      },
                    ),

                    const SizedBox(height: AppSpacing.lg),
                    Text('Meal Occasion', style: text.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
                    const SizedBox(height: AppSpacing.xs),
                    Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xs,
                      children: _mealTypes.map((type) {
                        return ChoiceChip(
                          label: Text(type),
                          selected: _selectedMealType == type,
                          selectedColor: AppColors.orange.withValues(alpha: 0.2),
                          onSelected: (sel) {
                            if (sel) setState(() => _selectedMealType = type);
                          },
                        );
                      }).toList(),
                    ),

                    const SizedBox(height: AppSpacing.lg),
                    Text('Max Preparation Time: $_maxTimeMinutes mins', style: text.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
                    Slider(
                      value: _maxTimeMinutes.toDouble(),
                      min: 15,
                      max: 60,
                      divisions: 3,
                      label: '$_maxTimeMinutes mins',
                      activeColor: AppColors.orange,
                      onChanged: (val) => setState(() => _maxTimeMinutes = val.toInt()),
                    ),

                    const SizedBox(height: AppSpacing.lg),
                    AppButton(
                      label: _isGenerating ? 'Generating Recipes...' : 'Generate Recipes',
                      icon: Icons.soup_kitchen_rounded,
                      variant: AppButtonVariant.filled,
                      onPressed: _isGenerating ? null : () => _generateRecipes(context),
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
