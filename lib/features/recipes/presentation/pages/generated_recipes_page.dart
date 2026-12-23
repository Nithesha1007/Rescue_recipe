import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../data/datasources/saved_recipe_repository.dart';
import '../../domain/entities/ranked_recipe.dart';
import '../cubit/rescue_suggestions_cubit.dart';
import '../widgets/recipe_photos.dart';
import 'recipe_detail_page.dart';
import 'rescue_recipe_card.dart';

class GeneratedRecipesPage extends StatefulWidget {

  
  const GeneratedRecipesPage({
    super.key,
    required this.recipes,
    required this.selectedIngredients,
    required this.mealType,
    required this.maxMinutes,
    required this.onChangeFilters,
    this.difficulty = 'Any',
    this.servings = 2,
    this.fallbackReason,
  });

  final List<RankedRecipe> recipes;
  final List<String> selectedIngredients;
  final String mealType;
  final int maxMinutes;
  final String difficulty;
  final int servings;

  /// Developer/diagnostic reason string — NOT shown in the UI.
  final String? fallbackReason;
  final VoidCallback onChangeFilters;

  @override
  State<GeneratedRecipesPage> createState() => _GeneratedRecipesPageState();
}

class _GeneratedRecipesPageState extends State<GeneratedRecipesPage> {
  // id → resolved photo URL & credit
  final Map<String, String> _photoUrls = {};
  final Map<String, String?> _photoCredits = {};

  @override
  void initState() {
    super.initState();
    _resolveAllPhotos();
  }

  Future<void> _resolveAllPhotos() async {
    for (final r in widget.recipes) {
      final photo = await RecipePhotoLoader.load(r.recipe);
      if (mounted && photo != null && photo.url.isNotEmpty) {
        setState(() {
          _photoUrls[r.recipe.id] = photo.url;
          _photoCredits[r.recipe.id] = photo.credit;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Log fallbackReason for debugging only — never show it in the UI.
    if (widget.fallbackReason != null && widget.fallbackReason!.isNotEmpty) {
      debugPrint('[GeneratedRecipesPage] fallback: ${widget.fallbackReason}');
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Recipe ideas', maxLines: 1),
        actions: [
          IconButton(
            icon: const Icon(Icons.tune_rounded),
            tooltip: 'Change filters',
            onPressed: () {
              Navigator.pop(context);
              widget.onChangeFilters();
            },
          ),
        ],
      ),
      body: widget.recipes.isEmpty
          ? Center(
              child: EmptyState(
                icon: Icons.soup_kitchen_outlined,
                title: 'No recipes generated',
                message:
                    'Try broadening your selected ingredients or expanding the time limit.',
                actionLabel: 'Change filters',
                onAction: () {
                  Navigator.pop(context);
                  widget.onChangeFilters();
                },
              ),
            )
          : Column(
              children: [
                // ── Filter chip summary row ──────────────────────
                _FilterChipRow(
                  mealType: widget.mealType,
                  maxMinutes: widget.maxMinutes,
                  ingredientCount: widget.selectedIngredients.length,
                  difficulty: widget.difficulty,
                ),

                // ── Recipe list ─────────────────────────────────
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.lg,
                      AppSpacing.sm,
                      AppSpacing.lg,
                      AppSpacing.lg,
                    ),
                    itemCount: widget.recipes.length + 1, // +1 for bottom pad
                    itemBuilder: (context, index) {
                      if (index == widget.recipes.length) {
                        // Bottom safe-area padding
                        return SizedBox(
                          height: MediaQuery.paddingOf(context).bottom + 24,
                        );
                      }
                      final r = widget.recipes[index];
                      final isSaved =
                          sl.isRegistered<SavedRecipeRepository>()
                              ? sl<SavedRecipeRepository>().isSaved(r.recipe.id)
                              : false;

                      return Padding(
                        padding:
                            const EdgeInsets.only(bottom: AppSpacing.lg),
                        child: RescueRecipeCard(
                          ranked: r,
                          photoUrl: _photoUrls[r.recipe.id],
                          photoCredit: _photoCredits[r.recipe.id],
                          badgeLabel: index == 0 ? 'Best match' : null,
                          badgeIcon: index == 0
                              ? Icons.star_rounded
                              : Icons.bolt_rounded,
                          isSaved: isSaved,
                          onBookmarkTap: () {
                            if (sl.isRegistered<RescueSuggestionsCubit>()) {
                              sl<RescueSuggestionsCubit>()
                                  .toggleSaveRecipe(r.recipe);
                            }
                            setState(() {});
                          },
                          onView: () {
                            HapticFeedback.lightImpact();
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    RecipeDetailPage(rankedRecipe: r),
                              ),
                            );
                          },
                          onStartCooking: () {
                            HapticFeedback.mediumImpact();
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    RecipeDetailPage(rankedRecipe: r),
                              ),
                            );
                          },
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Filter chip summary row (horizontally scrollable, 36px height)
// ─────────────────────────────────────────────────────────────────────────────
class _FilterChipRow extends StatelessWidget {
  const _FilterChipRow({
    required this.mealType,
    required this.maxMinutes,
    required this.ingredientCount,
    required this.difficulty,
  });

  final String mealType;
  final int maxMinutes;
  final int ingredientCount;
  final String difficulty;

  @override
  Widget build(BuildContext context) {
    final itemLabel =
        '$ingredientCount ${ingredientCount == 1 ? 'item' : 'items'}';

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: context.tokens.hairline,
          ),
        ),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            _SummaryChip(icon: Icons.restaurant_rounded, label: mealType),
            const SizedBox(width: AppSpacing.sm),
            _SummaryChip(icon: Icons.timer_outlined, label: '$maxMinutes min'),
            const SizedBox(width: AppSpacing.sm),
            _SummaryChip(
                icon: Icons.kitchen_rounded, label: itemLabel),
            if (difficulty != 'Any') ...[
              const SizedBox(width: AppSpacing.sm),
              _SummaryChip(icon: Icons.speed_rounded, label: difficulty),
            ],
          ],
        ),
      ),
    );
  }
}

class _SummaryChip extends StatelessWidget {
  const _SummaryChip({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 0),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: context.tokens.hairline),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: AppColors.orange),
          const SizedBox(width: 4),
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
            maxLines: 1,
          ),
        ],
      ),
    );
  }
}
