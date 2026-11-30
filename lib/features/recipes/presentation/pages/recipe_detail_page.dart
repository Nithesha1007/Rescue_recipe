import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/l10n/l10n_extensions.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/expiry_disclaimer.dart';
import '../../../cooking/presentation/pages/cooking_page.dart';
import '../../../cooking/presentation/widgets/language_chip_switcher.dart';
import '../../../settings/domain/entities/user_preferences.dart';
import '../../../settings/presentation/cubit/settings_cubit.dart';
import '../../../shopping/presentation/cubit/shopping_cubit.dart';
import '../../data/datasources/saved_recipe_repository.dart';
import '../../domain/entities/ranked_recipe.dart';
import '../../domain/entities/recipe.dart';
import '../../domain/entities/recipe_ingredient.dart';
import '../../domain/services/dish_image_resolver.dart';
import '../../domain/services/media_resolver.dart';
import '../../domain/services/step_ingredient_linker.dart';
import '../../domain/services/video_cooking_helper.dart';
import '../../domain/usecases/translate_recipe_content.dart';
import '../../domain/utils/servings_scaler.dart';
import '../widgets/recipe_image.dart';

class RecipeDetailPage extends StatefulWidget {
  const RecipeDetailPage({
    super.key,
    required this.rankedRecipe,
  });

  final RankedRecipe rankedRecipe;

  @override
  State<RecipeDetailPage> createState() => _RecipeDetailPageState();
}

class _RecipeDetailPageState extends State<RecipeDetailPage> with SingleTickerProviderStateMixin {
  late int _targetServings;
  late Recipe _currentRecipe;
  String? _photoUrl;
  bool _isSaved = false;
  GuideLanguage _selectedLanguage = GuideLanguage.english;
  bool _isTranslating = false;
  late final TabController _tabController;

  String? _photoCredit;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _targetServings = widget.rankedRecipe.recipe.servings > 0
        ? widget.rankedRecipe.recipe.servings
        : 2;
    _currentRecipe = widget.rankedRecipe.recipe;

    if (sl.isRegistered<SettingsCubit>()) {
      _selectedLanguage = sl<SettingsCubit>().state.preferences.guideLanguage;
    }

    if (_selectedLanguage != GuideLanguage.english && sl.isRegistered<TranslateRecipeContent>()) {
      _isTranslating = true;
      sl<TranslateRecipeContent>().execute(
        recipe: widget.rankedRecipe.recipe,
        targetLanguage: _selectedLanguage,
      ).then((translated) {
        if (mounted) {
          setState(() {
            _currentRecipe = ServingsScaler.scaleRecipe(translated, _targetServings);
            _isTranslating = false;
          });
        }
      });
    }

    _checkSavedStatus();
    _resolveImage();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _checkSavedStatus() {
    if (sl.isRegistered<SavedRecipeRepository>()) {
      setState(() {
        _isSaved = sl<SavedRecipeRepository>().isSaved(_currentRecipe.id);
      });
    }
  }

  Future<void> _resolveImage() async {
    if (sl.isRegistered<MediaResolver>()) {
      final res = await sl<MediaResolver>().resolveRecipeMedia(
        recipeTitle: _currentRecipe.title,
        imageQuery: _currentRecipe.imageQuery,
        cuisine: _currentRecipe.cuisine,
      );
      if (mounted && res != null) {
        setState(() {
          _photoUrl = res.url;
          _photoCredit = res.creditText;
        });
        return;
      }
    }

    if (sl.isRegistered<DishImageResolver>()) {
      final url = await sl<DishImageResolver>().resolvePhotoUrl(
        imageQuery: _currentRecipe.imageQuery,
        title: _currentRecipe.title,
        cuisine: _currentRecipe.cuisine,
      );
      if (mounted && url != null) {
        setState(() => _photoUrl = url);
      }
    }
  }

  void _onServingsChanged(int newServings) {
    if (newServings < 1 || newServings > 12) return;
    setState(() {
      _targetServings = newServings;
      _currentRecipe = ServingsScaler.scaleRecipe(
        widget.rankedRecipe.recipe,
        newServings,
      );
    });
  }

  void _toggleBookmark() async {
    if (!sl.isRegistered<SavedRecipeRepository>()) return;
    final repo = sl<SavedRecipeRepository>();
    if (_isSaved) {
      await repo.removeRecipe(_currentRecipe.id);
    } else {
      await repo.saveRecipe(_currentRecipe);
    }
    if (mounted) {
      setState(() => _isSaved = !_isSaved);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_isSaved ? 'Recipe saved to bookmarks!' : 'Recipe removed from bookmarks.'),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  void _copyMissingItems() {
    final missing = widget.rankedRecipe.missingIngredients;
    if (missing.isEmpty) return;

    final text = missing.map((i) => '• ${i.name}').join('\n');
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Copied missing ingredients to clipboard!')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;

    return Scaffold(
      body: NestedScrollView(
        headerSliverBuilder: (context, innerBoxIsScrolled) {
          return [
            SliverAppBar(
              expandedHeight: 200,
              pinned: true,
              leading: IconButton(
                icon: const CircleAvatar(
                  backgroundColor: AppColors.black45,
                  child: Icon(Icons.arrow_back, color: AppColors.white, size: 20),
                ),
                onPressed: () => Navigator.of(context).pop(),
              ),
              actions: [
                IconButton(
                  icon: CircleAvatar(
                    backgroundColor: AppColors.black45,
                    child: Icon(
                      _isSaved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
                      color: _isSaved ? AppColors.orange : AppColors.white,
                      size: 20,
                    ),
                  ),
                  tooltip: _isSaved ? 'Remove from saved' : 'Save recipe',
                  onPressed: _toggleBookmark,
                ),
              ],
              flexibleSpace: FlexibleSpaceBar(
                title: innerBoxIsScrolled
                    ? Text(
                        _currentRecipe.title,
                        style: text.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: scheme.onSurface,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      )
                    : null,
                background: Stack(
                  fit: StackFit.expand,
                  children: [
                    RecipeImage(
                      recipe: _currentRecipe,
                      photoUrl: _photoUrl,
                      borderRadius: BorderRadius.zero,
                      showCreditBadge: true,
                    ),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            AppColors.ink.withValues(alpha: 0.38),
                            Colors.transparent,
                            AppColors.ink.withValues(alpha: 0.54),
                          ],
                        ),
                      ),
                    ),
                    if (_photoCredit != null)
                      Positioned(
                        bottom: 6,
                        right: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.black45,
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                          ),
                          child: Text(
                            _photoCredit!,
                            style: AppTypography.cardMicro.copyWith(
                              color: AppColors.white.withValues(alpha: 0.85),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(left: AppSpacing.lg, right: AppSpacing.lg, top: AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _currentRecipe.title,
                      style: text.headlineSmall?.copyWith(
                        fontFamily: AppTypography.headingFont,
                        fontWeight: FontWeight.w700,
                        color: scheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      widget.rankedRecipe.reason,
                      style: text.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    // 2. Compact facts strip in ONE row of 4 small items
                    _buildPillFactsRow(context),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                ),
              ),
            ),
            SliverPersistentHeader(
              pinned: true,
              delegate: _StickyTabBarDelegate(
                TabBar(
                  controller: _tabController,
                  indicatorColor: AppColors.orange,
                  labelColor: AppColors.orange,
                  unselectedLabelColor: AppColors.inkSoft,
                  labelStyle: const TextStyle(fontWeight: FontWeight.bold),
                  tabs: [
                    Tab(child: FittedBox(fit: BoxFit.scaleDown, child: Text(context.l10n.detailTabOverview, maxLines: 1))),
                    Tab(child: FittedBox(fit: BoxFit.scaleDown, child: Text(context.l10n.detailTabIngredients, maxLines: 1))),
                    Tab(child: FittedBox(fit: BoxFit.scaleDown, child: Text(context.l10n.detailTabSteps, maxLines: 1))),
                  ],
                ),
                backgroundColor: theme.scaffoldBackgroundColor,
              ),
            ),
          ];
        },
        body: TabBarView(
          controller: _tabController,
          children: [
            _buildOverviewTab(context),
            _buildIngredientsTab(context),
            _buildStepsTab(context),
          ],
        ),
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          border: Border(top: BorderSide(color: context.tokens.hairline)),
        ),
        child: SafeArea(
          child: AppButton(
            label: context.l10n.recipesStartCooking,
            icon: Icons.play_arrow_rounded,
            variant: AppButtonVariant.filled,
            expand: true,
            onPressed: () {
              HapticFeedback.mediumImpact();
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => CookingPage(
                    recipe: _currentRecipe,
                    initialLanguage: _selectedLanguage,
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildOverviewTab(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        // Servings Scaler
        _buildServingsScaler(context),
        const SizedBox(height: AppSpacing.md),

        // Language Switcher Chips
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: AppSpacing.xs,
          runSpacing: AppSpacing.xs,
          children: [
            Text('Language: ', style: text.labelSmall),
            LanguageChipSwitcher(
              selectedLanguage: _selectedLanguage,
              onLanguageSelected: (lang) async {
                if (lang == _selectedLanguage || _isTranslating) return;
                setState(() {
                  _selectedLanguage = lang;
                  _isTranslating = true;
                });

                if (mounted && sl.isRegistered<SettingsCubit>()) {
                  context.read<SettingsCubit>().updateGuideLanguage(lang);
                }

                if (lang == GuideLanguage.english) {
                  setState(() {
                    _currentRecipe = ServingsScaler.scaleRecipe(
                      widget.rankedRecipe.recipe,
                      _targetServings,
                    );
                    _isTranslating = false;
                  });
                } else if (sl.isRegistered<TranslateRecipeContent>()) {
                  final translator = sl<TranslateRecipeContent>();
                  final translated = await translator.execute(
                    recipe: widget.rankedRecipe.recipe,
                    targetLanguage: lang,
                  );
                  if (mounted) {
                    setState(() {
                      _currentRecipe = ServingsScaler.scaleRecipe(
                        translated,
                        _targetServings,
                      );
                      _isTranslating = false;
                    });
                  }
                } else {
                  setState(() => _isTranslating = false);
                }
              },
            ),
            if (_isTranslating)
              const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),

        // Rescue Breakdown (Expand tile collapsed by default)
        ExpansionTile(
          shape: Border.all(color: Colors.transparent),
          collapsedShape: Border.all(color: Colors.transparent),
          tilePadding: EdgeInsets.zero,
          title: Text(
            'Why this recipe (Rescue breakdown)',
            style: text.titleSmall?.copyWith(fontWeight: FontWeight.bold),
          ),
          children: [
            _buildRescueBreakdown(context),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),

        // Chef's Tips
        if (_currentRecipe.tips.isNotEmpty) ...[
          _buildTipsCard(context),
          const SizedBox(height: AppSpacing.md),
        ],

        // Video Help Button
        OutlinedButton.icon(
          icon: const Icon(Icons.play_circle_outline_rounded, color: AppColors.critical),
          label: const Text('Watch video (Opens YouTube)'),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(44),
            side: BorderSide(color: scheme.outlineVariant),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.pill),
            ),
          ),
          onPressed: () {
            final query = VideoCookingHelper.buildDishVideoQuery(
              dishTitle: _currentRecipe.title,
              customQuery: _currentRecipe.videoSearchQuery,
              guideLanguage: _selectedLanguage,
            );
            VideoCookingHelper.launchYouTubeSearch(query);
          },
        ),
        const SizedBox(height: AppSpacing.md),

        // Photo credit
        if (_photoCredit != null || _photoUrl != null)
          Center(
            child: Text(
              _photoCredit ?? 'Photos from Wikipedia under CC-BY-SA',
              style: text.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
        const SizedBox(height: AppSpacing.md),
        const ExpiryDisclaimer(),
        const SizedBox(height: AppSpacing.xxl),
      ],
    );
  }

  Widget _buildIngredientsTab(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final ingredients = _currentRecipe.ingredients;
    final missing = widget.rankedRecipe.missingIngredients;
    final missingNames = missing.map((i) => i.name.toLowerCase()).toSet();
    final needMoreNames = widget.rankedRecipe.needMoreIngredients.map((i) => i.name.toLowerCase()).toSet();

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        if (missing.isNotEmpty) ...[
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.add_shopping_cart_rounded, size: 16),
                  label: const Text('Add missing', maxLines: 1),
                  onPressed: () {
                    final shoppingCubit = context.read<ShoppingCubit>();
                    for (final m in missing) {
                      shoppingCubit.addItem(
                        name: m.name,
                        quantity: m.quantity,
                        unit: m.unit,
                        sourceRecipeTitle: _currentRecipe.title,
                      );
                    }
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Added ${missing.length} missing items to shopping list!')),
                    );
                  },
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.copy_rounded, size: 16),
                  label: const Text('Copy missing', maxLines: 1),
                  onPressed: _copyMissingItems,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        Text(
          'Ingredients (${ingredients.length})',
          style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: AppSpacing.xs),
        for (final ing in ingredients) ...[
          _IngredientRow(
            ingredient: ing,
            isMissing: missingNames.contains(ing.name.toLowerCase()),
            isNeedMore: needMoreNames.contains(ing.name.toLowerCase()),
          ),
          // Substitutions ONLY for missing items right under that item
          if (missingNames.contains(ing.name.toLowerCase())) ...[
            for (final sub in _currentRecipe.substitutions.where(
              (s) => s.missingIngredient.toLowerCase() == ing.name.toLowerCase(),
            ))
              Padding(
                padding: const EdgeInsets.only(left: AppSpacing.md, bottom: AppSpacing.xs),
                child: Container(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  decoration: BoxDecoration(
                    color: AppColors.orange.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    border: Border.all(color: AppColors.orange.withValues(alpha: 0.2)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.swap_horiz_rounded, size: 16, color: AppColors.orange),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Substitute: ${sub.substitute} (${sub.note})',
                          style: text.bodySmall?.copyWith(color: AppColors.orangeDark),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
          const SizedBox(height: AppSpacing.xs),
        ],
        const SizedBox(height: AppSpacing.xxl),
      ],
    );
  }

  Widget _buildStepsTab(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        _buildStepsSection(context),
        const SizedBox(height: AppSpacing.xxl),
      ],
    );
  }

  Widget _buildPillFactsRow(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final coveredItems = widget.rankedRecipe.matchedExpiringIngredients.map((m) => m.name).toList();
    final rescueText = coveredItems.isNotEmpty
        ? 'Rescues your ${coveredItems.join(', ')}'
        : widget.rankedRecipe.reason;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.bolt_rounded, size: 16, color: AppColors.orange),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                rescueText,
                style: text.bodyMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: AppColors.orange,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.md,
          runSpacing: AppSpacing.xs,
          children: [
            _buildFactItem(
              icon: Icons.timer_outlined,
              label: '${_currentRecipe.minutes} min',
              textStyle: text.bodySmall,
            ),
            _buildFactItem(
              icon: Icons.people_outline_rounded,
              label: '$_targetServings serv',
              textStyle: text.bodySmall,
            ),
            _buildFactItem(
              icon: Icons.speed_rounded,
              label: _currentRecipe.difficulty,
              textStyle: text.bodySmall,
            ),
            _buildFactItem(
              icon: Icons.restaurant_menu_rounded,
              label: _currentRecipe.cuisine ?? 'Everyday',
              textStyle: text.bodySmall,
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildFactItem({
    required IconData icon,
    required String label,
    TextStyle? textStyle,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: AppColors.orange),
        const SizedBox(width: 4),
        Text(
          label,
          style: textStyle?.copyWith(fontWeight: FontWeight.w600),
        ),
      ],
    );
  }

  Widget _buildServingsScaler(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;

    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.sm),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.l10n.detailAdjustServings,
                  style: text.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  context.l10n.detailScalesQuantities,
                  style: text.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          Row(
            children: [
              IconButton(
                icon: const Icon(Icons.remove_circle_outline_rounded),
                color: AppColors.orange,
                onPressed: _targetServings > 1 ? () => _onServingsChanged(_targetServings - 1) : null,
              ),
              Text(
                '$_targetServings',
                style: text.titleMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
              IconButton(
                icon: const Icon(Icons.add_circle_outline_rounded),
                color: AppColors.orange,
                onPressed: _targetServings < 12 ? () => _onServingsChanged(_targetServings + 1) : null,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTipsCard(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.tips_and_updates_rounded, color: AppColors.orange, size: AppSizes.iconSm),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  "Chef's Tips",
                  style: text.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          for (final tip in _currentRecipe.tips) ...[
            Text('• $tip', style: text.bodySmall),
            const SizedBox(height: 2),
          ],
        ],
      ),
    );
  }

  Widget _buildRescueBreakdown(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final overallPercent = (widget.rankedRecipe.totalScore * 100).toInt().clamp(0, 100);

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.bolt, color: AppColors.orange, size: AppSizes.icon),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  'Rescue score breakdown',
                  style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.xs),
                decoration: BoxDecoration(
                  color: AppColors.orange,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Text(
                  '$overallPercent%',
                  style: text.labelMedium?.copyWith(
                    color: AppColors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          // All bars in consistent warm orange family with clear text
          _ScoreProgressBar(
            title: 'Expiring items coverage (45%)',
            score: widget.rankedRecipe.coverageScore,
            detail: '${widget.rankedRecipe.coveredExpiringCount} of ${widget.rankedRecipe.totalExpiringCount} expiring items used',
            barColor: AppColors.breakdownOrangeDark,
          ),
          const SizedBox(height: AppSpacing.sm),
          _ScoreProgressBar(
            title: 'Ingredients on hand (30%)',
            score: widget.rankedRecipe.availabilityScore,
            detail: widget.rankedRecipe.missingIngredients.isEmpty && widget.rankedRecipe.needMoreIngredients.isEmpty
                ? 'All required ingredients on hand'
                : '${widget.rankedRecipe.missingIngredients.length} missing, ${widget.rankedRecipe.needMoreIngredients.length} need more',
            barColor: AppColors.orange,
          ),
          const SizedBox(height: AppSpacing.sm),
          _ScoreProgressBar(
            title: 'Cooking speed (15%)',
            score: widget.rankedRecipe.speedScore,
            detail: '${_currentRecipe.minutes} minutes',
            barColor: AppColors.breakdownOrangeMed,
          ),
          const SizedBox(height: AppSpacing.sm),
          _ScoreProgressBar(
            title: 'Preferences match (10%)',
            score: widget.rankedRecipe.preferenceScore,
            detail: 'Matches your diet and cuisine settings',
            barColor: AppColors.breakdownOrangeLight,
          ),
        ],
      ),
    );
  }

  Widget _buildStepsSection(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final steps = _currentRecipe.steps;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Preparation Steps (${steps.length})',
          style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: AppSpacing.sm),
        for (int i = 0; i < steps.length; i++) ...[
          AppCard(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Step ${i + 1}',
                      style: text.labelMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: AppColors.orange,
                      ),
                    ),
                    if (steps[i].minutes != null)
                      Text(
                        '${steps[i].minutes} min',
                        style: text.labelSmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(steps[i].text, style: text.bodyMedium),

                // Ingredients for this step chips
                Builder(
                  builder: (_) {
                    final stepIngredients = StepIngredientLinker.linkIngredientsForStep(
                      step: steps[i],
                      recipeIngredients: _currentRecipe.ingredients,
                    );
                    if (stepIngredients.isEmpty) return const SizedBox.shrink();
                    return Padding(
                      padding: const EdgeInsets.only(top: AppSpacing.xs),
                      child: Wrap(
                        spacing: AppSpacing.xs,
                        runSpacing: AppSpacing.xs,
                        children: stepIngredients.map((ing) {
                          return Container(
                            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppColors.orange.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(AppRadius.sm),
                              border: Border.all(color: AppColors.orange.withValues(alpha: 0.25)),
                            ),
                            child: Text(
                              StepIngredientLinker.formatChipLabel(ing),
                              style: text.labelSmall?.copyWith(
                                color: AppColors.orangeDark,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    );
                  },
                ),

                // How-to video technique chips
                Builder(
                  builder: (_) {
                    final techniques = VideoCookingHelper.findTechniquesInStep(steps[i].text);
                    if (techniques.isEmpty) return const SizedBox.shrink();
                    return Padding(
                      padding: const EdgeInsets.only(top: AppSpacing.xs),
                      child: Wrap(
                        spacing: AppSpacing.xs,
                        runSpacing: AppSpacing.xs,
                        children: techniques.map((tech) {
                          return ActionChip(
                            avatar: const Icon(Icons.ondemand_video_rounded, size: 14, color: AppColors.critical),
                            label: Text('How to ${tech.verb}'),
                            labelStyle: text.labelSmall,
                            onPressed: () {
                              VideoCookingHelper.launchYouTubeSearch(tech.query);
                            },
                          );
                        }).toList(),
                      ),
                    );
                  },
                ),

                if (steps[i].tip != null && steps[i].tip!.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
                    decoration: BoxDecoration(
                      color: AppColors.limeSoft,
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.lightbulb_outline_rounded, size: 16, color: AppColors.orangeDark),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            steps[i].tip!,
                            style: text.bodySmall?.copyWith(color: AppColors.inkSoft),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
        ],
      ],
    );
  }
}

class _IngredientRow extends StatelessWidget {
  const _IngredientRow({
    required this.ingredient,
    required this.isMissing,
    required this.isNeedMore,
  });

  final RecipeIngredient ingredient;
  final bool isMissing;
  final bool isNeedMore;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;

    final (IconData icon, Color iconColor, String statusLabel) = () {
      if (isMissing) {
        return (Icons.warning_amber_rounded, AppColors.critical, 'Missing');
      }
      if (isNeedMore) {
        return (Icons.add_shopping_cart_rounded, AppColors.orange, 'Need more');
      }
      if (ingredient.isPantryStaple) {
        return (Icons.inventory_2_outlined, scheme.onSurfaceVariant, 'Pantry staple');
      }
      return (Icons.check_circle_outline, AppColors.low, 'In stock');
    }();

    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
      child: Row(
        children: [
          Icon(icon, color: iconColor, size: AppSizes.iconSm),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  ingredient.displayName,
                  style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                ),
                Text(
                  statusLabel,
                  style: text.labelSmall?.copyWith(
                    color: iconColor,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ScoreProgressBar extends StatelessWidget {
  const _ScoreProgressBar({
    required this.title,
    required this.score,
    required this.detail,
    required this.barColor,
  });

  final String title;
  final double score;
  final String detail;
  final Color barColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final percent = (score * 100).toInt().clamp(0, 100);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                title,
                style: theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
            Text(
              '$percent%',
              style: theme.textTheme.labelSmall?.copyWith(fontWeight: FontWeight.bold),
            ),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.pill),
          child: LinearProgressIndicator(
            value: score.clamp(0.0, 1.0),
            backgroundColor: theme.colorScheme.surfaceContainerHighest,
            valueColor: AlwaysStoppedAnimation<Color>(barColor),
            minHeight: 6,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          detail,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _StickyTabBarDelegate extends SliverPersistentHeaderDelegate {
  _StickyTabBarDelegate(this.tabBar, {required this.backgroundColor});

  final TabBar tabBar;
  final Color backgroundColor;

  @override
  double get minExtent => tabBar.preferredSize.height;

  @override
  double get maxExtent => tabBar.preferredSize.height;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    return Container(
      color: backgroundColor,
      child: tabBar,
    );
  }

  @override
  bool shouldRebuild(_StickyTabBarDelegate oldDelegate) {
    return tabBar != oldDelegate.tabBar || backgroundColor != oldDelegate.backgroundColor;
  }
}
