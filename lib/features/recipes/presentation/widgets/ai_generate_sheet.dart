import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/domain/expiry_priority.dart';
import '../../../../core/domain/ingredient_vocabulary.dart';
import '../../../../core/l10n/l10n_extensions.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../ingredients/domain/entities/ingredient.dart';
import '../../../ingredients/presentation/cubit/inventory_cubit.dart';
import '../../../ingredients/presentation/cubit/inventory_state.dart';
import '../../../ingredients/presentation/widgets/ingredient_visual.dart';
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
  bool _showAllIngredients = false;
  bool _isGenerating = false;
  String? _errorText;

  static const List<(String, IconData)> _mealTypes = [
    ('Any', Icons.restaurant_menu_rounded),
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
    if (_isGenerating || _selectedIngredientNames.isEmpty) return;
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
            r.recipe.difficulty.toLowerCase() !=
                _selectedDifficulty.toLowerCase()) {
          return false;
        }
        return true;
      }).toList();

      final effectiveMatches =
          matches.isNotEmpty ? matches : List<RankedRecipe>.from(pool);

      if (_selectedIngredientNames.isNotEmpty) {
        effectiveMatches.sort((a, b) {
          final aCount = a.recipe.ingredients
              .where((i) => _selectedIngredientNames
                  .contains(IngredientVocabulary.resolve(i.name)))
              .length;
          final bCount = b.recipe.ingredients
              .where((i) => _selectedIngredientNames
                  .contains(IngredientVocabulary.resolve(i.name)))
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
          : (matches.isEmpty
              ? 'Widened filters to show best matches'
              : null);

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
    final scheme = theme.colorScheme;
    final text = theme.textTheme;
    final tokens = context.tokens;

    return DraggableScrollableSheet(
      initialChildSize: 0.88,
      minChildSize: 0.55,
      maxChildSize: 0.96,
      builder: (ctx, scrollController) {
        return Container(
          decoration: BoxDecoration(
            color: scheme.surface,
            borderRadius:
                const BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
          ),
          child: Column(
            children: [
              Center(
                child: Container(
                  margin: const EdgeInsets.only(
                    top: AppSpacing.md,
                    bottom: AppSpacing.xs,
                  ),
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: scheme.outlineVariant,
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
                    // Header
                    Row(
                      children: [
                        const Icon(
                          Icons.auto_awesome_rounded,
                          color: AppColors.orange,
                          size: 26,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            'What can I cook today?',
                            style: text.titleMedium?.copyWith(
                              fontFamily: AppTypography.headingFont,
                              fontWeight: FontWeight.bold,
                            ),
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
                      style: text.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),

                    // 1. Ingredients Card (2 rows + Show all, no tile background container)
                    AppCard(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: BlocBuilder<InventoryCubit, InventoryState>(
                        builder: (context, invState) {
                          final deduped = invState is InventoryLoaded
                              ? _deduplicate(invState.items)
                              : <_DedupedIngredient>[];

                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Wrap(
                                crossAxisAlignment: WrapCrossAlignment.center,
                                alignment: WrapAlignment.spaceBetween,
                                spacing: AppSpacing.sm,
                                runSpacing: AppSpacing.xs,
                                children: [
                                  Wrap(
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    spacing: AppSpacing.xs,
                                    runSpacing: AppSpacing.xs,
                                    children: [
                                      Text(
                                        'Ingredients',
                                        style: text.titleSmall?.copyWith(
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: AppSpacing.sm,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: AppColors.orange
                                              .withValues(alpha: 0.14),
                                          borderRadius: BorderRadius.circular(
                                            AppRadius.pill,
                                          ),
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
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: AppSpacing.sm,
                                          ),
                                        ),
                                        onPressed: deduped.isEmpty
                                            ? null
                                            : () => _selectAll(deduped),
                                        child: const FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Text('Select all', maxLines: 1),
                                        ),
                                      ),
                                      TextButton(
                                        style: TextButton.styleFrom(
                                          visualDensity: VisualDensity.compact,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: AppSpacing.sm,
                                          ),
                                        ),
                                        onPressed:
                                            _selectedIngredientNames.isEmpty
                                                ? null
                                                : _clearSelection,
                                        child: const FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Text('Clear', maxLines: 1),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              if (deduped.isEmpty)
                                Text(
                                  'No ingredients in kitchen yet. Add items to generate recipes.',
                                  style: text.bodySmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                )
                              else
                                LayoutBuilder(
                                  builder: (context, constraints) {
                                    final scale = MediaQuery.textScalerOf(context)
                                        .scale(1.0);
                                    final columns =
                                        (constraints.maxWidth < 280 ||
                                                scale >= 1.6)
                                            ? 2
                                            : 3;
                                    final collapsedCount = columns * 2;
                                    final canExpand =
                                        deduped.length > collapsedCount;
                                    final visibleItems =
                                        (_showAllIngredients || !canExpand)
                                            ? deduped
                                            : deduped
                                                .take(collapsedCount)
                                                .toList();
                                    final tileExtent =
                                        76 + (28 * scale.clamp(1.0, 2.0));

                                    return Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        GridView.builder(
                                          shrinkWrap: true,
                                          physics:
                                              const NeverScrollableScrollPhysics(),
                                          padding: EdgeInsets.zero,
                                          itemCount: visibleItems.length,
                                          gridDelegate:
                                              SliverGridDelegateWithFixedCrossAxisCount(
                                            crossAxisCount: columns,
                                            mainAxisSpacing: AppSpacing.sm,
                                            crossAxisSpacing: AppSpacing.sm,
                                            mainAxisExtent: tileExtent,
                                          ),
                                          itemBuilder: (context, index) {
                                            final item = visibleItems[index];
                                            final display =
                                                L10nFormatters.ingredientName(
                                              context,
                                              item.canonicalKey,
                                            );
                                            final isSel = !item.isExpired &&
                                                _selectedIngredientNames
                                                    .contains(item.canonicalKey);

                                            return InkWell(
                                              onTap: item.isExpired
                                                  ? null
                                                  : () {
                                                      setState(() {
                                                        if (isSel) {
                                                          _selectedIngredientNames
                                                              .remove(item
                                                                  .canonicalKey);
                                                        } else {
                                                          _selectedIngredientNames
                                                              .add(item
                                                                  .canonicalKey);
                                                        }
                                                      });
                                                    },
                                              borderRadius:
                                                  BorderRadius.circular(
                                                AppRadius.md,
                                              ),
                                              child: Container(
                                                padding: const EdgeInsets.all(
                                                  AppSpacing.xs,
                                                ),
                                                decoration: BoxDecoration(
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                    AppRadius.md,
                                                  ),
                                                  border: isSel
                                                      ? Border.all(
                                                          color: AppColors.orange,
                                                          width: 1.5,
                                                        )
                                                      : null,
                                                ),
                                                child: Stack(
                                                  children: [
                                                    Center(
                                                      child: Column(
                                                        mainAxisAlignment:
                                                            MainAxisAlignment
                                                                .center,
                                                        children: [
                                                          IngredientVisual(
                                                            name:
                                                                item.canonicalKey,
                                                            size: 40,
                                                          ),
                                                          const SizedBox(
                                                            height: 4,
                                                          ),
                                                          Expanded(
                                                            child: Align(
                                                              alignment:
                                                                  Alignment
                                                                      .topCenter,
                                                              child: Text(
                                                                item.isExpired
                                                                    ? '$display (Expired)'
                                                                    : display,
                                                                style: text
                                                                    .labelSmall
                                                                    ?.copyWith(
                                                                  color: item
                                                                          .isExpired
                                                                      ? AppColors
                                                                          .critical
                                                                      : (isSel
                                                                          ? AppColors.orangeDark
                                                                          : scheme.onSurface),
                                                                  fontWeight: isSel
                                                                      ? FontWeight
                                                                          .w700
                                                                      : FontWeight
                                                                          .w600,
                                                                ),
                                                                textAlign:
                                                                    TextAlign
                                                                        .center,
                                                                maxLines: 2,
                                                              ),
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                    ),
                                                    if (isSel)
                                                      const Positioned(
                                                        top: 0,
                                                        right: 0,
                                                        child: Icon(
                                                          Icons
                                                              .check_circle_rounded,
                                                          size: 16,
                                                          color:
                                                              AppColors.orange,
                                                        ),
                                                      ),
                                                  ],
                                                ),
                                              ),
                                            );
                                          },
                                        ),
                                        if (canExpand) ...[
                                          const SizedBox(height: AppSpacing.xs),
                                          Align(
                                            alignment: Alignment.center,
                                            child: TextButton.icon(
                                              onPressed: () => setState(() {
                                                _showAllIngredients =
                                                    !_showAllIngredients;
                                              }),
                                              icon: Icon(
                                                _showAllIngredients
                                                    ? Icons.expand_less_rounded
                                                    : Icons.expand_more_rounded,
                                                size: 18,
                                              ),
                                              label: Text(
                                                _showAllIngredients
                                                    ? 'Show less'
                                                    : 'Show all (${deduped.length})',
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    );
                                  },
                                ),
                            ],
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),

                    // 2. Meal Occasion Card (single horizontal row of chips with icons)
                    AppCard(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Meal Occasion',
                            style: text.titleSmall?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: _mealTypes.map((entry) {
                                final (type, icon) = entry;
                                final isSel = _selectedMealType == type;
                                return Padding(
                                  padding: const EdgeInsets.only(
                                    right: AppSpacing.xs,
                                  ),
                                  child: ChoiceChip(
                                    avatar: Icon(
                                      icon,
                                      size: 16,
                                      color: isSel
                                          ? AppColors.orangeDark
                                          : AppColors.inkSoft,
                                    ),
                                    label: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(type, maxLines: 1),
                                    ),
                                    selected: isSel,
                                    showCheckmark: false,
                                    selectedColor: AppColors.orange
                                        .withValues(alpha: 0.2),
                                    onSelected: (sel) {
                                      if (sel) {
                                        setState(
                                            () => _selectedMealType = type);
                                      }
                                    },
                                  ),
                                );
                              }).toList(),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),

                    // 3. Max Time Card (gradient slider + live value bubble)
                    AppCard(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  'Max Preparation Time',
                                  style: text.titleSmall?.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.md,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: [
                                      AppColors.orange,
                                      AppColors.orangeDark,
                                    ],
                                  ),
                                  borderRadius: BorderRadius.circular(
                                    AppRadius.pill,
                                  ),
                                ),
                                child: Text(
                                  '$_maxTimeMinutes min',
                                  style: text.labelMedium?.copyWith(
                                    color: AppColors.white,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          SliderTheme(
                            data: SliderTheme.of(context).copyWith(
                              trackHeight: 6,
                              trackShape: const _GradientSliderTrackShape(
                                gradient: LinearGradient(
                                  colors: [
                                    AppColors.lime,
                                    AppColors.orange,
                                    AppColors.orangeDark,
                                  ],
                                ),
                              ),
                              thumbColor: AppColors.orangeDark,
                              overlayColor:
                                  AppColors.orange.withValues(alpha: 0.2),
                              valueIndicatorColor: AppColors.orangeDark,
                              valueIndicatorTextStyle: text.labelSmall?.copyWith(
                                color: AppColors.white,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            child: Slider(
                              value: _maxTimeMinutes.toDouble(),
                              min: 15,
                              max: 60,
                              divisions: 3,
                              label: '$_maxTimeMinutes min',
                              onChanged: (val) =>
                                  setState(() => _maxTimeMinutes = val.toInt()),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.md,
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                for (final t in [15, 30, 45, 60])
                                  Flexible(
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        '$t min',
                                        maxLines: 1,
                                        style: text.labelSmall?.copyWith(
                                          color: scheme.onSurfaceVariant,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),

                    // 4. Difficulty (segmented control) + Servings (rounded stepper)
                    AppCard(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Difficulty',
                            style: text.titleSmall?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: scheme.surfaceContainerHighest
                                  .withValues(alpha: 0.45),
                              borderRadius: BorderRadius.circular(AppRadius.md),
                              border: Border.all(color: tokens.hairline),
                            ),
                            child: Row(
                              children: _difficulties.map((d) {
                                final isSel = _selectedDifficulty == d;
                                return Expanded(
                                  child: InkWell(
                                    onTap: () => setState(
                                      () => _selectedDifficulty = d,
                                    ),
                                    borderRadius:
                                        BorderRadius.circular(AppRadius.sm),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: AppSpacing.sm,
                                        horizontal: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: isSel
                                            ? AppColors.orange
                                            : Colors.transparent,
                                        borderRadius: BorderRadius.circular(
                                          AppRadius.sm,
                                        ),
                                      ),
                                      child: Center(
                                        child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Text(
                                            d,
                                            maxLines: 1,
                                            style: text.labelSmall?.copyWith(
                                              color: isSel
                                                  ? AppColors.white
                                                  : scheme.onSurface,
                                              fontWeight: isSel
                                                  ? FontWeight.w700
                                                  : FontWeight.w500,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Servings',
                                  style: text.titleSmall?.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: scheme.surfaceContainerLow,
                                  borderRadius: BorderRadius.circular(
                                    AppRadius.pill,
                                  ),
                                  border: Border.all(color: tokens.hairline),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      icon: const Icon(Icons.remove_rounded,
                                          size: 18),
                                      constraints: const BoxConstraints.tightFor(
                                        width: 34,
                                        height: 34,
                                      ),
                                      padding: EdgeInsets.zero,
                                      onPressed: _servings > 1
                                          ? () => setState(() => _servings--)
                                          : null,
                                    ),
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: AppSpacing.sm,
                                      ),
                                      child: Text(
                                        '$_servings',
                                        style: text.titleMedium?.copyWith(
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                    IconButton(
                                      icon: const Icon(Icons.add_rounded,
                                          size: 18),
                                      constraints: const BoxConstraints.tightFor(
                                        width: 34,
                                        height: 34,
                                      ),
                                      padding: EdgeInsets.zero,
                                      onPressed: _servings < 12
                                          ? () => setState(() => _servings++)
                                          : null,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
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
                                style: text.bodySmall?.copyWith(
                                  color: AppColors.critical,
                                ),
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

              // 5. Sticky bottom Generate recipes (N) button
              Container(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.sm,
                  AppSpacing.lg,
                  AppSpacing.lg,
                ),
                decoration: BoxDecoration(
                  color: scheme.surface,
                  border: Border(top: BorderSide(color: tokens.hairline)),
                ),
                child: SafeArea(
                  top: false,
                  child: AppButton(
                    label: _isGenerating
                        ? 'Generating...'
                        : 'Generate recipes (${_selectedIngredientNames.length})',
                    icon: Icons.soup_kitchen_rounded,
                    loading: _isGenerating,
                    expand: true,
                    variant: AppButtonVariant.filled,
                    onPressed: (_isGenerating || _selectedIngredientNames.isEmpty)
                        ? null
                        : _generateRecipes,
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

class _GradientSliderTrackShape extends RoundedRectSliderTrackShape {
  const _GradientSliderTrackShape({required this.gradient});

  final Gradient gradient;

  @override
  void paint(
    PaintingContext context,
    Offset offset, {
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required Animation<double> enableAnimation,
    required TextDirection textDirection,
    required Offset thumbCenter,
    Offset? secondaryOffset,
    bool isDiscrete = false,
    bool isEnabled = false,
    double additionalActiveTrackHeight = 2,
  }) {
    final trackRect = getPreferredRect(
      parentBox: parentBox,
      offset: offset,
      sliderTheme: sliderTheme,
      isEnabled: isEnabled,
      isDiscrete: isDiscrete,
    );

    final activeRect = Rect.fromLTRB(
      trackRect.left,
      trackRect.top,
      thumbCenter.dx,
      trackRect.bottom,
    );
    final inactiveRect = Rect.fromLTRB(
      thumbCenter.dx,
      trackRect.top,
      trackRect.right,
      trackRect.bottom,
    );

    final radius = Radius.circular(trackRect.height / 2);

    if (activeRect.width > 0) {
      final activePaint = Paint()
        ..shader = gradient.createShader(trackRect);
      context.canvas.drawRRect(
        RRect.fromRectAndRadius(activeRect, radius),
        activePaint,
      );
    }
    if (inactiveRect.width > 0) {
      final inactivePaint = Paint()
        ..color = sliderTheme.inactiveTrackColor ??
            AppColors.mist.withValues(alpha: 0.45);
      context.canvas.drawRRect(
        RRect.fromRectAndRadius(inactiveRect, radius),
        inactivePaint,
      );
    }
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
