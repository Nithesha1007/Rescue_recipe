import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/domain/expiry_priority.dart';
import '../../../../core/domain/ingredient_emoji.dart';
import '../../../../core/domain/ingredient_vocabulary.dart';
import '../../../../core/l10n/l10n_extensions.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../ingredients/domain/entities/ingredient.dart';
import '../../../ingredients/presentation/cubit/inventory_cubit.dart';
import '../../../ingredients/presentation/cubit/inventory_state.dart';
import '../../../recipes/data/datasources/offline_recipe_source.dart';
import '../../../recipes/domain/entities/diet_tag.dart';
import '../../../recipes/domain/entities/ranked_recipe.dart';
import '../../../recipes/domain/utils/rescue_first_ranker.dart';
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
  String _selectedDifficulty = 'Any';
  int _maxTimeMinutes = 30;
  int _servings = 2;
  bool _isGenerating = false;
  String? _errorText;

  static const List<(String, IconData)> _mealTypes = [
    ('Any', Icons.apps_rounded),
    ('Breakfast', Icons.wb_sunny_outlined),
    ('Lunch', Icons.lunch_dining_rounded),
    ('Dinner', Icons.dinner_dining_rounded),
    ('Snacks', Icons.cookie_outlined),
    ('Quick meals', Icons.bolt_rounded),
  ];

  static const List<String> _difficulties = ['Any', 'Easy', 'Medium'];

  @override
  void initState() {
    super.initState();
    final invState = context.read<InventoryCubit>().state;
    if (invState is InventoryLoaded) {
      final today = DateTime.now();
      for (final item in invState.items) {
        if (!item.status.isActive) continue;
        final p = item.priority(today: today);
        if (p == ExpiryPriority.critical ||
            p == ExpiryPriority.high ||
            p == ExpiryPriority.medium) {
          _selectedIngredientNames.add(IngredientVocabulary.resolve(item.name));
        }
      }
    }
  }

  List<_DedupedIngredient> _deduplicate(List<Ingredient> items) {
    final today = DateTime.now();
    final Map<String, _DedupedIngredient> byKey = {};
    for (final item in items) {
      if (!item.status.isActive) continue;
      final key = IngredientVocabulary.resolve(item.name);
      final isExpired = item.priority(today: today) == ExpiryPriority.expired;
      final existing = byKey[key];
      if (existing == null) {
        byKey[key] = _DedupedIngredient(
          canonicalKey: key,
          rawName: item.name,
          isExpired: isExpired,
        );
      } else if (existing.isExpired && !isExpired) {
        byKey[key] = _DedupedIngredient(
          canonicalKey: key,
          rawName: item.name,
          isExpired: false,
        );
      }
    }
    return byKey.values.toList();
  }

  void _selectAll(List<_DedupedIngredient> items) {
    setState(() {
      _selectedIngredientNames.clear();
      for (final item in items) {
        if (!item.isExpired) {
          _selectedIngredientNames.add(item.canonicalKey);
        }
      }
    });
  }

  void _clearSelection() {
    setState(() {
      _selectedIngredientNames.clear();
    });
  }

  Future<void> _generateRecipes() async {
    if (_isGenerating) return;
    final nav = Navigator.of(context);
    final cubit = context.read<RescueSuggestionsCubit>();
    setState(() {
      _isGenerating = true;
      _errorText = null;
    });

    try {
      final pool = cubit.state.allRankedPool.isNotEmpty
          ? cubit.state.allRankedPool
          : RescueFirstRanker.rank(
              recipes: OfflineRecipeSource.recipes,
              inventory: const [],
              dietPreference: DietTag.none,
            );

      final matches = List<RankedRecipe>.from(pool).where((r) {
        if (_maxTimeMinutes < 60 && r.recipe.minutes > _maxTimeMinutes) {
          return false;
        }
        if (_selectedDifficulty != 'Any' &&
            r.recipe.difficulty.toLowerCase() != _selectedDifficulty.toLowerCase()) {
          return false;
        }
        return true;
      }).toList();

      final effectiveMatches = matches.isNotEmpty ? matches : List<RankedRecipe>.from(pool);

      if (_selectedIngredientNames.isNotEmpty) {
        effectiveMatches.sort((a, b) {
          final aCount = a.recipe.ingredients
              .where((i) => _selectedIngredientNames.contains(IngredientVocabulary.resolve(i.name)))
              .length;
          final bCount = b.recipe.ingredients
              .where((i) => _selectedIngredientNames.contains(IngredientVocabulary.resolve(i.name)))
              .length;
          if (aCount != bCount) return bCount.compareTo(aCount);
          return b.totalScore.compareTo(a.totalScore);
        });
      }

      await Future.delayed(const Duration(milliseconds: 250));
      if (!mounted) return;
      setState(() => _isGenerating = false);

      final fallbackNote = cubit.state.offlineReason != null
          ? 'Bundled recipes ranked (${cubit.state.offlineReason})'
          : (matches.isEmpty ? 'Widened filters to show best matches' : null);

      nav.pop();
      nav.push(
        MaterialPageRoute(
          builder: (routeCtx) => GeneratedRecipesPage(
            recipes: effectiveMatches.take(6).toList(),
            selectedIngredients: _selectedIngredientNames.toList(),
            mealType: _selectedMealType,
            maxMinutes: _maxTimeMinutes,
            difficulty: _selectedDifficulty,
            servings: _servings,
            fallbackReason: fallbackNote,
            onChangeFilters: () => AiGenerateSheet.show(routeCtx),
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isGenerating = false;
        _errorText = 'Could not generate recipes: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final tokens = context.tokens;

    return DraggableScrollableSheet(
      initialChildSize: 0.88,
      minChildSize: 0.55,
      maxChildSize: 0.96,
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
                  margin: const EdgeInsets.only(top: AppSpacing.md, bottom: AppSpacing.xs),
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.outlineVariant,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                ),
              ),
              Expanded(
                child: ListView(
                  controller: scrollController,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                    vertical: AppSpacing.sm,
                  ),
                  children: [
                    // 1. Header row: icon + title + close button, 1-line subtitle
                    Row(
                      children: [
                        const Icon(Icons.auto_awesome_rounded, color: AppColors.orange, size: 26),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            'What can I cook today?',
                            style: text.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded),
                          tooltip: context.l10n.commonClose,
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ],
                    ),
                    Text(
                      'Pick ingredients and meal preferences to rank recipes.',
                      style: text.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: AppSpacing.lg),

                    // 2. Ingredients section with count + Wrap(Select all, Clear)
                    BlocBuilder<InventoryCubit, InventoryState>(
                      builder: (context, invState) {
                        final deduped = invState is InventoryLoaded
                            ? _deduplicate(invState.items)
                            : <_DedupedIngredient>[];

                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              crossAxisAlignment: WrapCrossAlignment.center,
                              alignment: WrapAlignment.spaceBetween,
                              spacing: AppSpacing.sm,
                              runSpacing: AppSpacing.xs,
                              children: [
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      'Ingredients',
                                      style: text.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                                    ),
                                    const SizedBox(width: AppSpacing.xs),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: AppSpacing.sm,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.orange.withValues(alpha: 0.14),
                                        borderRadius: BorderRadius.circular(AppRadius.pill),
                                      ),
                                      child: Text(
                                        '${_selectedIngredientNames.length} selected',
                                        style: text.labelSmall?.copyWith(
                                          color: AppColors.orangeDark,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                Wrap(
                                  spacing: AppSpacing.xs,
                                  children: [
                                    TextButton(
                                      style: TextButton.styleFrom(
                                        visualDensity: VisualDensity.compact,
                                        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                                      ),
                                      onPressed: deduped.isEmpty ? null : () => _selectAll(deduped),
                                      child: const Text('Select all', maxLines: 1),
                                    ),
                                    TextButton(
                                      style: TextButton.styleFrom(
                                        visualDensity: VisualDensity.compact,
                                        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                                      ),
                                      onPressed: _selectedIngredientNames.isEmpty ? null : _clearSelection,
                                      child: const Text('Clear', maxLines: 1),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            if (deduped.isEmpty)
                              Text(
                                'No ingredients in kitchen yet. Bundled recipes will be suggested.',
                                style: text.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                              )
                            else
                              Wrap(
                                spacing: AppSpacing.xs,
                                runSpacing: AppSpacing.xs,
                                children: deduped.map((item) {
                                  final emoji = IngredientEmoji.forIngredient(item.canonicalKey);
                                  final display = L10nFormatters.ingredientName(context, item.canonicalKey);
                                  if (item.isExpired) {
                                    return Chip(
                                      avatar: Text(emoji),
                                      label: Text('$display (Expired)', maxLines: 1, overflow: TextOverflow.ellipsis),
                                      backgroundColor: AppColors.critical.withValues(alpha: 0.08),
                                      side: BorderSide(color: AppColors.critical.withValues(alpha: 0.3)),
                                    );
                                  }
                                  final isSel = _selectedIngredientNames.contains(item.canonicalKey);
                                  return FilterChip(
                                    avatar: Text(emoji),
                                    label: Text(display, maxLines: 1, overflow: TextOverflow.ellipsis),
                                    selected: isSel,
                                    showCheckmark: true,
                                    selectedColor: AppColors.orange.withValues(alpha: 0.2),
                                    onSelected: (sel) {
                                      setState(() {
                                        if (sel) {
                                          _selectedIngredientNames.add(item.canonicalKey);
                                        } else {
                                          _selectedIngredientNames.remove(item.canonicalKey);
                                        }
                                      });
                                    },
                                  );
                                }).toList(),
                              ),
                          ],
                        );
                      },
                    ),

                    const SizedBox(height: AppSpacing.lg),
                    // 3. Meal occasion chips with icons
                    Text('Meal Occasion', style: text.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
                    const SizedBox(height: AppSpacing.xs),
                    Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xs,
                      children: _mealTypes.map((entry) {
                        final (type, icon) = entry;
                        final isSel = _selectedMealType == type;
                        return ChoiceChip(
                          avatar: Icon(icon, size: 16, color: isSel ? AppColors.orangeDark : AppColors.inkSoft),
                          label: Text(type, maxLines: 1, overflow: TextOverflow.ellipsis),
                          selected: isSel,
                          selectedColor: AppColors.orange.withValues(alpha: 0.2),
                          onSelected: (sel) {
                            if (sel) setState(() => _selectedMealType = type);
                          },
                        );
                      }).toList(),
                    ),

                    const SizedBox(height: AppSpacing.lg),
                    // 4. Time slider + pill + tick labels
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            'Max Preparation Time',
                            style: text.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppColors.orange.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                          ),
                          child: Text(
                            '$_maxTimeMinutes min',
                            style: text.labelMedium?.copyWith(
                              color: AppColors.orangeDark,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    Slider(
                      value: _maxTimeMinutes.toDouble(),
                      min: 15,
                      max: 60,
                      divisions: 3,
                      label: '$_maxTimeMinutes min',
                      activeColor: AppColors.orange,
                      onChanged: (val) => setState(() => _maxTimeMinutes = val.toInt()),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          for (final t in [15, 30, 45, 60])
                            Text('$t', style: text.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                        ],
                      ),
                    ),

                    const SizedBox(height: AppSpacing.lg),
                    // Difficulty chips
                    Text('Difficulty', style: text.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
                    const SizedBox(height: AppSpacing.xs),
                    Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xs,
                      children: _difficulties.map((d) {
                        return ChoiceChip(
                          label: Text(d, maxLines: 1, overflow: TextOverflow.ellipsis),
                          selected: _selectedDifficulty == d,
                          selectedColor: AppColors.orange.withValues(alpha: 0.2),
                          onSelected: (sel) {
                            if (sel) setState(() => _selectedDifficulty = d);
                          },
                        );
                      }).toList(),
                    ),

                    const SizedBox(height: AppSpacing.md),
                    // Servings stepper
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Servings',
                            style: text.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.remove_circle_outline_rounded),
                          onPressed: _servings > 1 ? () => setState(() => _servings--) : null,
                        ),
                        Text('$_servings', style: text.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                        IconButton(
                          icon: const Icon(Icons.add_circle_outline_rounded),
                          onPressed: _servings < 12 ? () => setState(() => _servings++) : null,
                        ),
                      ],
                    ),

                    if (_errorText != null) ...[
                      const SizedBox(height: AppSpacing.sm),
                      Container(
                        padding: const EdgeInsets.all(AppSpacing.sm),
                        decoration: BoxDecoration(
                          color: AppColors.critical.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(AppRadius.md),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                _errorText!,
                                style: text.bodySmall?.copyWith(color: AppColors.critical),
                              ),
                            ),
                            TextButton(
                              onPressed: _generateRecipes,
                              child: Text(context.l10n.commonRetry),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.md),
                  ],
                ),
              ),
              // 5. Sticky bottom button
              Container(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.sm,
                  AppSpacing.lg,
                  AppSpacing.lg,
                ),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface,
                  border: Border(top: BorderSide(color: tokens.hairline)),
                ),
                child: SafeArea(
                  top: false,
                  child: AppButton(
                    label: _isGenerating ? 'Generating...' : 'Generate recipes',
                    icon: Icons.soup_kitchen_rounded,
                    loading: _isGenerating,
                    expand: true,
                    variant: AppButtonVariant.filled,
                    onPressed: _isGenerating ? null : _generateRecipes,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _DedupedIngredient {
  const _DedupedIngredient({
    required this.canonicalKey,
    required this.rawName,
    required this.isExpired,
  });

  final String canonicalKey;
  final String rawName;
  final bool isExpired;
}
