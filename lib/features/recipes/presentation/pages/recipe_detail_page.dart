import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:rescue_recipe/features/recipes/presentation/widgets/recipe_photos.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/l10n/l10n_extensions.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/expiry_disclaimer.dart';
import '../../../cooking/presentation/pages/cooking_page.dart';
import '../../../cooking/presentation/widgets/language_chip_switcher.dart';
import '../../../ingredients/presentation/widgets/ingredient_visual.dart';
import '../../../settings/domain/entities/user_preferences.dart';
import '../../../settings/presentation/cubit/settings_cubit.dart';
import '../../../shopping/presentation/cubit/shopping_cubit.dart';
import '../../data/datasources/saved_recipe_repository.dart';
import '../../domain/entities/ranked_recipe.dart';
import '../../domain/entities/recipe.dart';
import '../../domain/entities/recipe_ingredient.dart';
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
  String? _photoCredit;
  String? _photographerUrl;
  bool _isSaved = false;
  GuideLanguage _selectedLanguage = GuideLanguage.english;
  bool _isTranslating = false;
  late final TabController _tabController;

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
    final allowAi = sl.isRegistered<SettingsCubit>()
        ? sl<SettingsCubit>().state.preferences.allowAiIllustration
        : true;
    final photo = await RecipePhotoLoader.load(
      widget.rankedRecipe.recipe,
      allowAiIllustration: allowAi,
    );
    if (!mounted || photo == null) return;
    setState(() {
      _photoUrl = photo.url;
      _photoCredit = photo.credit;
      _photographerUrl = photo.photographerUrl;
    });
  }

  Future<void> _changePhoto() async {
    final allowAi = sl.isRegistered<SettingsCubit>()
        ? sl<SettingsCubit>().state.preferences.allowAiIllustration
        : true;
    final next = await RecipePhotoLoader.cyclePhoto(
      _currentRecipe,
      allowAiIllustration: allowAi,
    );
    if (!mounted) return;
    setState(() {
      _photoUrl = next?.url;
      _photoCredit = next?.credit;
      _photographerUrl = next?.photographerUrl;
    });
  }

  Future<void> _reportWrongPhoto() async {
    final badUrl = _photoUrl;
    if (badUrl == null || badUrl.isEmpty) return;
    final allowAi = sl.isRegistered<SettingsCubit>()
        ? sl<SettingsCubit>().state.preferences.allowAiIllustration
        : true;
    final next = await RecipePhotoLoader.reportWrongPhoto(
      _currentRecipe,
      badUrl,
      allowAiIllustration: allowAi,
    );
    if (!mounted) return;
    setState(() {
      _photoUrl = next?.url;
      _photoCredit = next?.credit;
      _photographerUrl = next?.photographerUrl;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Updated recipe photo.')),
    );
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
              expandedHeight: 220,
              pinned: true,
              backgroundColor: theme.scaffoldBackgroundColor,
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
                PopupMenuButton<String>(
                  icon: const CircleAvatar(
                    backgroundColor: AppColors.black45,
                    child: Icon(Icons.more_vert_rounded, color: AppColors.white, size: 20),
                  ),
                  onSelected: (value) {
                    if (value == 'change_photo') {
                      _changePhoto();
                    } else if (value == 'report_photo') {
                      _reportWrongPhoto();
                    }
                  },
                  itemBuilder: (context) => [
                    const PopupMenuItem(
                      value: 'change_photo',
                      child: Text('Change photo'),
                    ),
                    if (_photoUrl != null && _photoUrl!.isNotEmpty)
                      const PopupMenuItem(
                        value: 'report_photo',
                        child: Text('Report wrong photo'),
                      ),
                  ],
                ),
              ],
              flexibleSpace: FlexibleSpaceBar(
                titlePadding: const EdgeInsetsDirectional.only(start: 64, end: 64, bottom: 14),
                title: innerBoxIsScrolled
                    ? FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          _currentRecipe.title,
                          maxLines: 1,
                          style: text.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: scheme.onSurface,
                          ),
                        ),
                      )
                    : null,
                background: Stack(
                  fit: StackFit.expand,
                  children: [
                    RecipeImage(
                      recipe: _currentRecipe,
                      photoUrl: _photoUrl,
                      borderRadius: BorderRadius.zero,
                      showCreditBadge: false,
                      showIllustrationTag: true,
                      fillParent: true,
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
                  ],
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.md, AppSpacing.lg, AppSpacing.sm),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_photoCredit != null) ...[
                      GestureDetector(
                        onTap: _photographerUrl != null &&
                                _photographerUrl!.isNotEmpty
                            ? () => launchUrl(
                                  Uri.parse(_photographerUrl!),
                                  mode: LaunchMode.externalApplication,
                                )
                            : null,
                        child: Text(
                          _photoCredit!,
                          style: AppTypography.cardFine.copyWith(
                            color: scheme.onSurfaceVariant,
                            decoration: _photographerUrl != null &&
                                    _photographerUrl!.isNotEmpty
                                ? TextDecoration.underline
                                : null,
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                    ],
                    Text(
                      _currentRecipe.title,
                      style: text.headlineSmall?.copyWith(
                        fontFamily: AppTypography.headingFont,
                        fontWeight: FontWeight.w700,
                        color: scheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    _buildReasonChip(context),
                    const SizedBox(height: AppSpacing.md),
                    _buildFactsStrip(context),
                  ],
                ),
              ),
            ),
            SliverPersistentHeader(
              pinned: true,
              delegate: _StickyTabBarDelegate(
                TabBar(
                  controller: _tabController,
                  dividerColor: Colors.transparent,
                  indicatorSize: TabBarIndicatorSize.tab,
                  indicator: BoxDecoration(
                    color: AppColors.orange,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                  labelColor: AppColors.white,
                  unselectedLabelColor: AppColors.inkSoft,
                  labelStyle: const TextStyle(fontWeight: FontWeight.bold),
                  tabs: [
                    Tab(child: FittedBox(fit: BoxFit.scaleDown, child: Text(context.l10n.detailTabOverview, maxLines: 1))),
                    Tab(child: FittedBox(fit: BoxFit.scaleDown, child: Text(context.l10n.detailTabIngredients, maxLines: 1))),
                    Tab(child: FittedBox(fit: BoxFit.scaleDown, child: Text(context.l10n.detailTabSteps, maxLines: 1))),
                  ],
                ),
                backgroundColor: theme.scaffoldBackgroundColor,
                trackColor: scheme.surfaceContainerHighest.withValues(alpha: 0.6),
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
          border: Border(top: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.5))),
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

  // ───────────────────────── HEADER PIECES ─────────────────────────

  Widget _buildReasonChip(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final covered = widget.rankedRecipe.matchedExpiringIngredients.map((m) => m.name).toList();
    final reasonText = covered.isNotEmpty
        ? 'Rescues your ${covered.join(', ')}'
        : widget.rankedRecipe.reason;

    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: AppColors.orange.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(AppRadius.pill),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.only(top: 1),
              child: Icon(Icons.bolt_rounded, size: 16, color: AppColors.orange),
            ),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                reasonText,
                style: text.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: AppColors.orangeDark,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFactsStrip(BuildContext context) {
    final theme = Theme.of(context);
    final facts = <(IconData, String)>[
      (Icons.timer_outlined, '${_currentRecipe.minutes} min'),
      (Icons.people_outline_rounded, '$_targetServings serves'),
      (Icons.speed_rounded, _currentRecipe.difficulty),
      (Icons.restaurant_menu_rounded, _currentRecipe.cuisine ?? 'Everyday'),
    ];

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Row(
        children: [
          for (final f in facts)
            Expanded(
              child: Column(
                children: [
                  Icon(f.$1, size: 20, color: AppColors.orange),
                  const SizedBox(height: 4),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        f.$2,
                        maxLines: 1,
                        style: theme.textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  // ───────────────────────── OVERVIEW ─────────────────────────

  Widget _buildOverviewTab(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;
    final hasExpiring = widget.rankedRecipe.totalExpiringCount > 0;

    return ListView(
      padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.md, AppSpacing.lg, AppSpacing.lg),
      children: [
        _buildServingsScaler(context),
        const SizedBox(height: AppSpacing.md),

        AppCard(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [
              const Icon(Icons.translate_rounded, size: 20, color: AppColors.orange),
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
        ),
        const SizedBox(height: AppSpacing.md),

        if (hasExpiring)
          ExpansionTile(
            shape: Border.all(color: Colors.transparent),
            collapsedShape: Border.all(color: Colors.transparent),
            tilePadding: EdgeInsets.zero,
            title: Text(
              'Why this recipe',
              style: text.titleSmall?.copyWith(fontWeight: FontWeight.bold),
            ),
            children: [_buildRescueBreakdown(context)],
          )
        else
          AppCard(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Row(
              children: [
                const Icon(Icons.inventory_2_outlined, color: AppColors.orange),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    'Uses ingredients you already have',
                    style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: AppSpacing.md),

        if (_currentRecipe.tips.isNotEmpty) ...[
          _buildTipsCard(context),
          const SizedBox(height: AppSpacing.md),
        ],

        OutlinedButton.icon(
          icon: const Icon(Icons.play_circle_outline_rounded, color: AppColors.critical),
          label: const FittedBox(
            fit: BoxFit.scaleDown,
            child: Text('Watch video (opens YouTube)', maxLines: 1),
          ),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(48),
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
        const ExpiryDisclaimer(),
        const SizedBox(height: AppSpacing.xxl),
      ],
    );
  }

  // ───────────────────────── INGREDIENTS ─────────────────────────

  Widget _buildIngredientsTab(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final ingredients = _currentRecipe.ingredients;
    final missing = widget.rankedRecipe.missingIngredients;
    final missingNames = missing.map((i) => i.name.toLowerCase()).toSet();
    final needMoreNames = widget.rankedRecipe.needMoreIngredients.map((i) => i.name.toLowerCase()).toSet();

    return ListView(
      padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.md, AppSpacing.lg, AppSpacing.lg),
      children: [
        if (missing.isNotEmpty) ...[
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.add_shopping_cart_rounded, size: 18),
                  label: const FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text('Add missing', maxLines: 1),
                  ),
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
                  icon: const Icon(Icons.copy_rounded, size: 18),
                  label: const FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text('Copy missing', maxLines: 1),
                  ),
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
        const SizedBox(height: AppSpacing.sm),
        for (final ing in ingredients) ...[
          _IngredientRow(
            ingredient: ing,
            isMissing: missingNames.contains(ing.name.toLowerCase()),
            isNeedMore: needMoreNames.contains(ing.name.toLowerCase()),
          ),
          if (missingNames.contains(ing.name.toLowerCase()))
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
                    crossAxisAlignment: CrossAxisAlignment.start,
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
          const SizedBox(height: AppSpacing.xs),
        ],
        const SizedBox(height: AppSpacing.xxl),
      ],
    );
  }

  // ───────────────────────── STEPS (timeline) ─────────────────────────

  Widget _buildStepsTab(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final count = _currentRecipe.steps.length;

    return ListView(
      padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.md, AppSpacing.lg, AppSpacing.lg),
      children: [
        Text(
          'Steps ($count)',
          style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: AppSpacing.md),
        for (int i = 0; i < count; i++) _buildStepTile(context, i, isLast: i == count - 1),
        const SizedBox(height: AppSpacing.xxl),
      ],
    );
  }

  Widget _buildStepTile(BuildContext context, int i, {required bool isLast}) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final step = _currentRecipe.steps[i];
    final hasTime = step.minutes != null;

    final stepIngredients = StepIngredientLinker.linkIngredientsForStep(
      step: step,
      recipeIngredients: _currentRecipe.ingredients,
    );
    final techniques = VideoCookingHelper.findTechniquesInStep(step.text);

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 36,
            child: Column(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppColors.orange,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.orange.withValues(alpha: 0.3),
                        blurRadius: 8,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Text(
                    '${i + 1}',
                    style: const TextStyle(
                      color: AppColors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      color: AppColors.orange.withValues(alpha: 0.25),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (hasTime)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.timer_outlined,
                              size: 14, color: theme.colorScheme.onSurfaceVariant),
                          const SizedBox(width: 4),
                          Text(
                            '${step.minutes} min',
                            style: text.labelSmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      step.text,
                      style: text.bodyLarge?.copyWith(height: 1.4),
                    ),
                  ),
                  if (stepIngredients.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xs,
                      children: stepIngredients.map((ing) {
                        return Container(
                          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 3),
                          decoration: BoxDecoration(
                            color: AppColors.orange.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                          ),
                          child: Text(
                            StepIngredientLinker.formatChipLabel(ing),
                            style: text.labelSmall?.copyWith(
                              color: AppColors.orangeDark,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                  if (techniques.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xs,
                      children: techniques.map((tech) {
                        return ActionChip(
                          avatar: const Icon(Icons.ondemand_video_rounded,
                              size: 14, color: AppColors.critical),
                          label: Text('How to ${tech.verb}'),
                          labelStyle: text.labelSmall,
                          onPressed: () {
                            VideoCookingHelper.launchYouTubeSearch(tech.query);
                          },
                        );
                      }).toList(),
                    ),
                  ],
                  if (step.tip != null && step.tip!.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                        vertical: AppSpacing.xs,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.limeSoft,
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Padding(
                            padding: EdgeInsets.only(top: 1),
                            child: Icon(Icons.lightbulb_outline_rounded,
                                size: 16, color: AppColors.orangeDark),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              step.tip!,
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
          ),
        ],
      ),
    );
  }

  // ───────────────────────── SHARED CARDS ─────────────────────────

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
                ),
                Text(
                  context.l10n.detailScalesQuantities,
                  style: text.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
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
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          for (final tip in _currentRecipe.tips) ...[
            Text('• $tip', style: text.bodyMedium?.copyWith(height: 1.35)),
            const SizedBox(height: 4),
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
}

// ───────────────────────── HELPERS ─────────────────────────

String _qtyText(RecipeIngredient ing) {
  final Object? q = ing.quantity;
  final Object? u = ing.unit;
  if (q == null) return '';
  String n;
  if (q is num) {
    if (q == 0) return '';
    n = q.toStringAsFixed(2).replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
  } else {
    n = q.toString();
  }
  final unitText = u == null ? '' : u.toString();
  return unitText.isEmpty ? n : '$n $unitText';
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

    final (Color color, String statusLabel) = () {
      if (isMissing) {
        return (AppColors.critical, 'Missing');
      }
      if (isNeedMore) {
        return (AppColors.orange, 'Need more');
      }
      if (ingredient.isPantryStaple) {
        return (scheme.onSurfaceVariant, 'Pantry');
      }
      return (AppColors.low, 'In stock');
    }();

    final qty = _qtyText(ingredient);

    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
      child: Row(
        children: [
          IngredientVisual(name: ingredient.name, size: 36),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  ingredient.displayName,
                  style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
                ),
                Text(
                  statusLabel,
                  style: text.labelSmall?.copyWith(
                    color: color,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          if (qty.isNotEmpty) ...[
            const SizedBox(width: AppSpacing.sm),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
              child: Text(
                qty,
                style: text.labelMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
          ],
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
  _StickyTabBarDelegate(
    this.tabBar, {
    required this.backgroundColor,
    required this.trackColor,
  });

  final TabBar tabBar;
  final Color backgroundColor;
  final Color trackColor;

  @override
  double get minExtent => tabBar.preferredSize.height + 20;

  @override
  double get maxExtent => tabBar.preferredSize.height + 20;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    return Container(
      color: backgroundColor,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: 10),
      child: Container(
        decoration: BoxDecoration(
          color: trackColor,
          borderRadius: BorderRadius.circular(AppRadius.pill),
        ),
        child: tabBar,
      ),
    );
  }

  @override
  bool shouldRebuild(_StickyTabBarDelegate oldDelegate) {
    return tabBar != oldDelegate.tabBar ||
        backgroundColor != oldDelegate.backgroundColor ||
        trackColor != oldDelegate.trackColor;
  }
}