// ignore_for_file: unused_element, unused_field, unused_element_parameter
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/domain/expiry_priority.dart';
import '../../../../core/domain/ingredient_vocabulary.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/icon_badge.dart';
import '../../../../core/widgets/priority_chip.dart';
import '../../../../core/widgets/staggered_entry.dart';
import '../../../recipes/domain/entities/ranked_recipe.dart';
import '../../../recipes/domain/services/media_resolver.dart';
import '../../../recipes/presentation/cubit/rescue_suggestions_cubit.dart';
import '../../../recipes/presentation/pages/recipe_detail_page.dart';
import '../../../recipes/presentation/widgets/recipe_image.dart';
import '../../domain/entities/ingredient.dart';
import '../../domain/utils/ingredient_catalog.dart';
import '../../domain/utils/ingredient_media_resolver.dart';
import '../cubit/inventory_cubit.dart';
import 'ingredient_form_sheet.dart';
import 'ingredient_visual.dart';

class IngredientDetailsSheet extends StatefulWidget {
  const IngredientDetailsSheet({
    super.key,
    required this.ingredient,
    required this.onFindRecipes,
    this.initialMedia,
    this.mediaResolver,
  });

  final Ingredient ingredient;
  final VoidCallback onFindRecipes;
  final IngredientMediaResult? initialMedia;
  final MediaResolver? mediaResolver;

  static Future<void> show(
    BuildContext context, {
    required Ingredient ingredient,
    required VoidCallback onFindRecipes,
    IngredientMediaResult? initialMedia,
    MediaResolver? mediaResolver,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => IngredientDetailsSheet(
        ingredient: ingredient,
        onFindRecipes: onFindRecipes,
        initialMedia: initialMedia,
        mediaResolver: mediaResolver,
      ),
    );
  }

  @override
  State<IngredientDetailsSheet> createState() => _IngredientDetailsSheetState();
}

class _IngredientDetailsSheetState extends State<IngredientDetailsSheet> {
  late Ingredient _current;
  IngredientMediaResult _media =
      const IngredientMediaResult(kind: IngredientMediaKind.emoji);
  double _usedAmount = 1.0;
  DateTime? _pendingExpiryDate;
  ImageStream? _imageStream;
  ImageStreamListener? _imageListener;

  @override
  void initState() {
    super.initState();
    _current = widget.ingredient;
    if (widget.initialMedia != null) {
      _media = widget.initialMedia!;
    } else {
      _resolveMedia();
    }
  }

  @override
  void dispose() {
    if (_imageStream != null && _imageListener != null) {
      _imageStream!.removeListener(_imageListener!);
    }
    super.dispose();
  }

  Future<void> _resolveMedia() async {
    final resolved = await IngredientMediaResolver.resolve(
      _current.name,
      mediaResolver: widget.mediaResolver,
    );
    if (!mounted) return;
    setState(() => _media = resolved);

    if (resolved.networkUrl != null && resolved.networkUrl!.isNotEmpty) {
      _detectNetworkCutout(resolved.networkUrl!, resolved.creditText);
    }
  }

  void _detectNetworkCutout(String url, String? creditText) {
    final provider = CachedNetworkImageProvider(url);
    final stream = provider.resolve(ImageConfiguration.empty);
    _imageStream = stream;
    _imageListener = ImageStreamListener(
      (info, _) async {
        final kind = await IngredientMediaResolver.classifyImage(info.image);
        if (!mounted) return;
        setState(() {
          _media = IngredientMediaResult(
            kind: kind,
            networkUrl: url,
            creditText: creditText,
          );
        });
      },
      onError: (_, __) {},
    );
    stream.addListener(_imageListener!);
  }

  void _applyExpiryDate(DateTime? newDate) {
    final previous = _current;
    final updated = _current.copyWith(expiryDate: () => newDate);
    final cubit = context.read<InventoryCubit>();
    final messenger = ScaffoldMessenger.of(context);
    cubit.update(updated);
    setState(() {
      _current = updated;
      _pendingExpiryDate = null;
    });

    if (newDate != null) {
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'Set expiry for ${_current.displayName} to ${DateFormat('d MMM').format(newDate)}',
          ),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () {
              cubit.update(previous);
              if (mounted) setState(() => _current = previous);
            },
          ),
        ),
      );
    }
  }

  Future<void> _pickAndApplyExpiryDate() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: _current.expiryDate ?? _pendingExpiryDate ?? today,
      firstDate: today.subtract(const Duration(days: 30)),
      lastDate: today.add(const Duration(days: 365)),
    );
    if (picked != null && mounted) {
      _applyExpiryDate(picked);
    }
  }

  void _updateQuantityRemaining() {
    final curQty = _current.quantity ?? 1.0;
    final unit = _resolvedUnit;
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
            'Updated ${_current.displayName}: ${Ingredient.formatQuantity(remaining, unit)} left',
          ),
        ),
      );
    }
  }

  String get _resolvedUnit =>
      (_current.unit != null && _current.unit!.trim().isNotEmpty)
          ? _current.unit!.trim()
          : IngredientCatalog.resolveDefaultUnit(_current.name);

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

  String _statusLabel(int? daysLeft) {
    if (daysLeft == null) return 'No date';
    if (daysLeft < 0) return 'Expired ${-daysLeft}d ago';
    if (daysLeft == 0) return 'Today';
    if (daysLeft == 1) return '1 day left';
    return '$daysLeft days left';
  }

  Color _categoryTint(IngredientCategory category) => switch (category) {
        IngredientCategory.vegetables => AppColors.low,
        IngredientCategory.fruits => AppColors.orange,
        IngredientCategory.dairyEggs => AppColors.amber,
        IngredientCategory.grainsPulses => AppColors.orangeDark,
        IngredientCategory.meatFish => AppColors.critical,
        IngredientCategory.spicesStaples => AppColors.forestMid,
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;
    final tokens = context.tokens;
    final qtyStr = _current.quantityLabel;
    final daysLeft = _current.daysLeft();
    final priority = _current.priority();
    final category = IngredientCatalog.getCategory(_current.name);
    final matchingRecipes = _getMatchingRecipes();
    final priorityColor = tokens.priorityColor(priority);
    final typicalShelfDays = IngredientCatalog.getTypicalShelfLifeDays(_current.name);

    return DraggableScrollableSheet(
      initialChildSize: 0.62,
      minChildSize: 0.45,
      maxChildSize: 0.92,
      expand: false,
      builder: (ctx, scrollController) {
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
                // Drag Handle
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: scheme.outlineVariant,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                  ),
                ),

                // Fixed Compact Header: 72px image, name, "category • storage", status chip, close
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.pageGutter,
                    0,
                    AppSpacing.xs,
                    AppSpacing.sm,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      IngredientVisual(
                        name: _current.name,
                        size: 72,
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _current.displayName,
                              style: text.titleLarge?.copyWith(
                                fontFamily: AppTypography.headingFont,
                                fontWeight: FontWeight.w700,
                                color: scheme.onSurface,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${category.displayName} • ${_current.storage.displayName}',
                              style: text.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            PriorityChip(
                              priority: priority,
                              label: _statusLabel(daysLeft),
                              dense: true,
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close_rounded),
                        tooltip: 'Close',
                        onPressed: () => Navigator.pop(context),
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, color: tokens.hairline),

                // Scrollable Body
                Expanded(
                  child: ListView(
                    key: const Key('ingredient_details_scroll'),
                    controller: scrollController,
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.pageGutter,
                      AppSpacing.md,
                      AppSpacing.pageGutter,
                      AppSpacing.md,
                    ),
                    children: [
                      // 1. Expiry Panel (No date -> Set expiry 2-column grid; Has date -> radial ring)
                      StaggeredEntry(
                        index: 0,
                        child: daysLeft == null
                            ? _StartTrackingPanel(
                                pendingDate: _pendingExpiryDate,
                                typicalShelfDays: typicalShelfDays,
                                onSelectPendingDate: (date) {
                                  setState(() => _pendingExpiryDate = date);
                                },
                                onPickDate: () async {
                                  final now = DateTime.now();
                                  final today =
                                      DateTime(now.year, now.month, now.day);
                                  final picked = await showDatePicker(
                                    context: context,
                                    initialDate: _pendingExpiryDate ?? today,
                                    firstDate:
                                        today.subtract(const Duration(days: 30)),
                                    lastDate: today.add(const Duration(days: 365)),
                                  );
                                  if (picked != null && mounted) {
                                    setState(() => _pendingExpiryDate = picked);
                                  }
                                },
                                onSavePendingDate: () {
                                  if (_pendingExpiryDate != null) {
                                    _applyExpiryDate(_pendingExpiryDate);
                                  }
                                },
                              )
                            : _CountdownExpiryPanel(
                                daysLeft: daysLeft,
                                expiryDate: _current.expiryDate!,
                                priorityColor: priorityColor,
                                onChangeDate: _pickAndApplyExpiryDate,
                              ),
                      ),

                      // Context banner for dated items
                      if (daysLeft != null) ...[
                        const SizedBox(height: AppSpacing.md),
                        StaggeredEntry(
                          index: 1,
                          child: _PriorityContextBanner(
                            priority: priority,
                            matchingRecipes: matchingRecipes,
                            onCookTopRecipe: matchingRecipes.isEmpty
                                ? null
                                : () {
                                    Navigator.pop(context);
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => RecipeDetailPage(
                                          rankedRecipe: matchingRecipes.first,
                                        ),
                                      ),
                                    );
                                  },
                          ),
                        ),
                      ],
                      const SizedBox(height: AppSpacing.md),

                      // 2. Quantity, Storage, Added on as three full-width rows
                      StaggeredEntry(
                        index: 2,
                        child: _FactsGrid(
                          quantity: qtyStr,
                          storage: _current.storage.displayName,
                          storageIcon: _current.storage.icon,
                          addedOn:
                              '${_current.addedAt.day}/${_current.addedAt.month}/${_current.addedAt.year}',
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),

                      // 3. Quick use stepper (numeric quantity > 1)
                      if (_current.quantity != null && _current.quantity! > 1) ...[
                        StaggeredEntry(
                          index: 3,
                          child: _QuickUseStepper(
                            usedAmount: _usedAmount,
                            totalQuantity: _current.quantity!,
                            unit: _resolvedUnit,
                            onDecrement: _usedAmount > 0.5
                                ? () => setState(() => _usedAmount -= 0.5)
                                : null,
                            onIncrement: _usedAmount < _current.quantity!
                                ? () => setState(() => _usedAmount += 0.5)
                                : null,
                            onUpdate: _updateQuantityRemaining,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                      ],

                      // 4. Mark used, Edit, Delete scroll with the content
                      StaggeredEntry(
                        index: 4,
                        child: Row(
                          children: [
                            Expanded(
                              child: _ActionTileButton(
                                icon: Icons.check_circle_outline_rounded,
                                label: 'Mark used',
                                onPressed: () {
                                  context
                                      .read<InventoryCubit>()
                                      .markUsed(_current.id);
                                  Navigator.pop(context);
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        'Marked ${_current.displayName} as used!',
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: _ActionTileButton(
                                icon: Icons.edit_outlined,
                                label: 'Edit',
                                onPressed: () {
                                  final cubit = context.read<InventoryCubit>();
                                  Navigator.pop(context);
                                  IngredientFormSheet.show(
                                    context,
                                    initial: _current,
                                  ).then((updated) {
                                    if (updated != null) {
                                      cubit.update(updated);
                                    }
                                  });
                                },
                              ),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: _ActionTileButton(
                                icon: Icons.delete_outline_rounded,
                                label: 'Delete',
                                isDestructive: true,
                                onPressed: () {
                                  final deleted = _current;
                                  final cubit = context.read<InventoryCubit>();
                                  final messenger =
                                      ScaffoldMessenger.of(context);
                                  cubit.delete(deleted.id);
                                  Navigator.pop(context);
                                  messenger.hideCurrentSnackBar();
                                  messenger.showSnackBar(
                                    SnackBar(
                                      content: Text(
                                          'Deleted ${deleted.displayName}'),
                                      action: SnackBarAction(
                                        label: 'Undo',
                                        onPressed: () => cubit.add(deleted),
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),

                      // 5. "Recipes with this item"
                      if (matchingRecipes.isNotEmpty) ...[
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                'Recipes with ${_current.displayName}',
                                style: AppTypography.sectionTitle.copyWith(
                                  color: scheme.onSurface,
                                ),
                              ),
                            ),
                            Text(
                              '${matchingRecipes.length} ready',
                              style: text.labelSmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Builder(
                          builder: (context) {
                            final scale = MediaQuery.textScalerOf(context)
                                .scale(1.0)
                                .clamp(1.0, 2.0);
                            final listHeight = 104 + 24 + (48 * scale);
                            return SizedBox(
                              height: listHeight,
                              child: ListView.separated(
                                scrollDirection: Axis.horizontal,
                                itemCount: matchingRecipes.length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(width: AppSpacing.sm),
                                itemBuilder: (context, index) {
                                  final ranked = matchingRecipes[index];
                                  return _MiniRecipeCard(
                                    ranked: ranked,
                                    onTap: () {
                                      Navigator.pop(context);
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) => RecipeDetailPage(
                                            rankedRecipe: ranked,
                                          ),
                                        ),
                                      );
                                    },
                                  );
                                },
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: AppSpacing.md),
                      ],

                      // 6. Footer disclaimer
                      Text(
                        'Dates are estimates. Check smell, look, and texture before use.',
                        style: text.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),

                // Sticky bottom: ONLY Find recipes
                Container(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.pageGutter,
                    AppSpacing.sm,
                    AppSpacing.pageGutter,
                    AppSpacing.md,
                  ),
                  decoration: BoxDecoration(
                    color: scheme.surface,
                    border: Border(top: BorderSide(color: tokens.hairline)),
                  ),
                  child: AppButton(
                    label: 'Find recipes',
                    icon: Icons.soup_kitchen_rounded,
                    variant: AppButtonVariant.filled,
                    expand: true,
                    onPressed: () {
                      Navigator.pop(context);
                      widget.onFindRecipes();
                    },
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

// -----------------------------------------------------------------------------
// Hero Media (Photo / Cutout / Emoji)
// -----------------------------------------------------------------------------

class _DetailsHeroMedia extends StatelessWidget {
  const _DetailsHeroMedia({
    required this.media,
    required this.emoji,
    required this.title,
    required this.subtitle,
    required this.categoryTint,
    required this.hairline,
  });

  final IngredientMediaResult media;
  final String emoji;
  final String title;
  final String subtitle;
  final Color categoryTint;
  final Color hairline;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppSizes.detailsHeroRadius);
    final text = Theme.of(context).textTheme;

    Widget wrapWithOverlay(Widget mediaChild, {String? credit}) {
      return ClipRRect(
        borderRadius: radius,
        child: SizedBox(
          height: AppSizes.detailsHeaderHeight,
          width: double.infinity,
          child: Stack(
            fit: StackFit.expand,
            children: [
              mediaChild,
              DecoratedBox(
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
              Positioned(
                left: AppSpacing.md,
                right: AppSpacing.md,
                bottom: AppSpacing.md,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: AppTypography.onboardingTitle.copyWith(
                        color: AppColors.white,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: text.bodySmall?.copyWith(
                        color: AppColors.white.withValues(alpha: 0.9),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              if (credit != null)
                Positioned(
                  right: AppSpacing.md,
                  top: AppSpacing.sm,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.xs,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.black45,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                    child: Text(
                      credit,
                      maxLines: 1,
                      style: AppTypography.cardFine.copyWith(
                        color: AppColors.white,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    }

    // Mode 1: Real landscape photo
    if (media.kind == IngredientMediaKind.photo && media.networkUrl != null) {
      return wrapWithOverlay(
        CachedNetworkImage(
          imageUrl: media.networkUrl!,
          fit: BoxFit.cover,
          placeholder: (_, __) => _RadialPanel(
            tint: categoryTint,
            hairline: hairline,
            child: Center(
              child: Text(emoji, style: AppTypography.displayEmoji),
            ),
          ),
          errorWidget: (_, __, ___) => _RadialPanel(
            tint: categoryTint,
            hairline: hairline,
            child: Center(
              child: Text(emoji, style: AppTypography.displayEmoji),
            ),
          ),
        ),
        credit: media.creditText,
      );
    }

    // Mode 2: Cutout (bundled asset, alpha cutout, or white-bg cutout with multiply)
    if (media.isCutout &&
        (media.assetPath != null || media.networkUrl != null)) {
      final Widget cutoutImg = media.assetPath != null
          ? Image.asset(
              media.assetPath!,
              width: AppSizes.detailsCutoutSize,
              height: AppSizes.detailsCutoutSize,
              fit: BoxFit.contain,
            )
          : CachedNetworkImage(
              imageUrl: media.networkUrl!,
              width: AppSizes.detailsCutoutSize,
              height: AppSizes.detailsCutoutSize,
              fit: BoxFit.contain,
              errorWidget: (_, __, ___) =>
                  Text(emoji, style: AppTypography.displayEmoji),
            );

      final Widget blendedCutout =
          media.kind == IngredientMediaKind.whiteCutout
              ? _MultiplyBlend(key: const Key('cutout_multiply'), child: cutoutImg)
              : cutoutImg;

      return wrapWithOverlay(
        _RadialPanel(
          tint: categoryTint,
          hairline: hairline,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned(
                bottom: 14,
                child: Container(
                  width: 96,
                  height: 14,
                  decoration: BoxDecoration(
                    borderRadius: const BorderRadius.all(Radius.elliptical(48, 7)),
                    gradient: RadialGradient(
                      colors: [
                        AppColors.ink.withValues(alpha: 0.18),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
              blendedCutout,
            ],
          ),
        ),
      );
    }

    // Mode 3: Emoji fallback on radial gradient panel
    return wrapWithOverlay(
      _RadialPanel(
        tint: categoryTint,
        hairline: hairline,
        child: Center(
          child: Text(emoji, style: AppTypography.displayEmoji),
        ),
      ),
    );
  }
}

class _RadialPanel extends StatelessWidget {
  const _RadialPanel({
    required this.tint,
    required this.hairline,
    required this.child,
  });

  final Color tint;
  final Color hairline;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      height: AppSizes.detailsHeaderHeight,
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppSizes.detailsHeroRadius),
        border: Border.all(color: hairline),
        gradient: RadialGradient(
          center: Alignment.center,
          radius: 0.9,
          colors: [
            tint.withValues(alpha: 0.22),
            scheme.surfaceContainerHigh,
          ],
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned(
            top: 18,
            left: 24,
            child: _SoftDot(size: 12, color: tint.withValues(alpha: 0.16)),
          ),
          Positioned(
            top: 32,
            right: 36,
            child: _SoftDot(size: 8, color: tint.withValues(alpha: 0.18)),
          ),
          Positioned(
            bottom: 24,
            left: 48,
            child: _SoftDot(size: 6, color: tint.withValues(alpha: 0.14)),
          ),
          Positioned(
            bottom: 22,
            right: 28,
            child: _SoftDot(size: 14, color: tint.withValues(alpha: 0.14)),
          ),
          child,
        ],
      ),
    );
  }
}

class _SoftDot extends StatelessWidget {
  const _SoftDot({required this.size, required this.color});
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}

/// Applies [BlendMode.multiply] when painting [child] over the panel background
/// so near-white cutout backgrounds become transparent.
class _MultiplyBlend extends SingleChildRenderObjectWidget {
  const _MultiplyBlend({super.key, required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderMultiplyBlend();
}

class _RenderMultiplyBlend extends RenderProxyBox {
  @override
  void paint(PaintingContext context, Offset offset) {
    if (child == null) return;
    context.canvas.saveLayer(
      offset & size,
      Paint()..blendMode = BlendMode.multiply,
    );
    context.paintChild(child!, offset);
    context.canvas.restore();
  }
}

class _StorageChip extends StatelessWidget {
  const _StorageChip({required this.storage});
  final StorageLocation storage;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: context.tokens.hairline),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(storage.icon, size: AppSizes.detailsFactIcon, color: AppColors.orange),
          const SizedBox(width: AppSpacing.xs),
          Text(
            storage.displayName,
            maxLines: 1,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: scheme.onSurface,
                ),
          ),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Expiry Panels
// -----------------------------------------------------------------------------

class _StartTrackingPanel extends StatelessWidget {
  const _StartTrackingPanel({
    required this.pendingDate,
    required this.typicalShelfDays,
    required this.onSelectPendingDate,
    required this.onPickDate,
    required this.onSavePendingDate,
  });

  final DateTime? pendingDate;
  final int? typicalShelfDays;
  final ValueChanged<DateTime> onSelectPendingDate;
  final VoidCallback onPickDate;
  final VoidCallback onSavePendingDate;

  bool _isSameDay(DateTime? a, DateTime b) =>
      a != null && a.year == b.year && a.month == b.month && a.day == b.day;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final dateFmt = DateFormat('EEE d MMM');

    final quickOptions = [
      (label: 'Today', icon: Icons.today_rounded, date: today),
      (label: 'Tomorrow', icon: Icons.wb_sunny_outlined, date: today.add(const Duration(days: 1))),
      (label: '+3 days', icon: Icons.looks_3_outlined, date: today.add(const Duration(days: 3))),
      (label: '+1 week', icon: Icons.date_range_rounded, date: today.add(const Duration(days: 7))),
      (label: '+2 weeks', icon: Icons.event_repeat_rounded, date: today.add(const Duration(days: 14))),
    ];

    final ExpiryPriority? previewPriority =
        pendingDate == null ? null : ExpiryPriority.fromDate(pendingDate, today: today);
    final int? previewDays =
        pendingDate == null ? null : ExpiryPriority.daysLeft(pendingDate, today: today);

    return Container(
      padding: const EdgeInsets.all(1),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.orange.withValues(alpha: 0.45),
            scheme.outlineVariant.withValues(alpha: 0.35),
          ],
        ),
      ),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: scheme.surface.withValues(alpha: 0.94),
          borderRadius: BorderRadius.circular(AppRadius.lg - 1),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const IconBadge(
                  icon: Icons.event_available_rounded,
                  size: 28,
                  iconSize: 15,
                  radius: 8,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    'Set expiry',
                    style: text.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            // 2-column grid of date options
            Row(
              children: [
                Expanded(
                  child: _QuickDateTile(
                    icon: quickOptions[0].icon,
                    label: quickOptions[0].label,
                    dateLabel: dateFmt.format(quickOptions[0].date),
                    selected: _isSameDay(pendingDate, quickOptions[0].date),
                    onTap: () => onSelectPendingDate(quickOptions[0].date),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: _QuickDateTile(
                    icon: quickOptions[1].icon,
                    label: quickOptions[1].label,
                    dateLabel: dateFmt.format(quickOptions[1].date),
                    selected: _isSameDay(pendingDate, quickOptions[1].date),
                    onTap: () => onSelectPendingDate(quickOptions[1].date),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Expanded(
                  child: _QuickDateTile(
                    icon: quickOptions[2].icon,
                    label: quickOptions[2].label,
                    dateLabel: dateFmt.format(quickOptions[2].date),
                    selected: _isSameDay(pendingDate, quickOptions[2].date),
                    onTap: () => onSelectPendingDate(quickOptions[2].date),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: _QuickDateTile(
                    icon: quickOptions[3].icon,
                    label: quickOptions[3].label,
                    dateLabel: dateFmt.format(quickOptions[3].date),
                    selected: _isSameDay(pendingDate, quickOptions[3].date),
                    onTap: () => onSelectPendingDate(quickOptions[3].date),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Expanded(
                  child: _QuickDateTile(
                    icon: quickOptions[4].icon,
                    label: quickOptions[4].label,
                    dateLabel: dateFmt.format(quickOptions[4].date),
                    selected: _isSameDay(pendingDate, quickOptions[4].date),
                    onTap: () => onSelectPendingDate(quickOptions[4].date),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: _QuickDateTile(
                    icon: Icons.calendar_month_rounded,
                    label: 'Pick date',
                    dateLabel: pendingDate != null &&
                            !quickOptions.any((o) => _isSameDay(pendingDate, o.date))
                        ? dateFmt.format(pendingDate!)
                        : 'Calendar',
                    selected: pendingDate != null &&
                        !quickOptions.any((o) => _isSameDay(pendingDate, o.date)),
                    onTap: onPickDate,
                  ),
                ),
              ],
            ),
            if (typicalShelfDays != null) ...[
              const SizedBox(height: AppSpacing.sm),
              InkWell(
                borderRadius: BorderRadius.circular(AppRadius.sm),
                onTap: () => onSelectPendingDate(
                  today.add(Duration(days: typicalShelfDays!)),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.lightbulb_outline_rounded,
                        size: 14,
                        color: AppColors.orange,
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Expanded(
                        child: Text(
                          'Typical shelf life: about $typicalShelfDays days (approximate)',
                          style: text.labelSmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            if (previewPriority != null && previewDays != null) ...[
              const SizedBox(height: AppSpacing.md),
              Container(
                padding: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(color: context.tokens.hairline),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        PriorityChip(priority: previewPriority, dense: true),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            _previewLine(previewPriority, previewDays),
                            style: text.bodySmall?.copyWith(
                              color: scheme.onSurface,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    FilledButton(
                      onPressed: onSavePendingDate,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(42),
                      ),
                      child: const Text('Start tracking', maxLines: 1),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _previewLine(ExpiryPriority p, int days) {
    final daysStr = days < 0
        ? '${-days}d ago'
        : days == 0
            ? 'today'
            : 'within $days ${days == 1 ? 'day' : 'days'}';
    return 'Priority: ${p.label}, use $daysStr';
  }
}

class _QuickDateTile extends StatelessWidget {
  const _QuickDateTile({
    required this.icon,
    required this.label,
    required this.dateLabel,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String dateLabel;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.orange.withValues(alpha: AppSizes.iconBadgeBgAlpha)
              : scheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(
            color: selected ? AppColors.orange : context.tokens.hairline,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    icon,
                    size: 14,
                    color: selected ? AppColors.orangeDark : scheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    label,
                    maxLines: 1,
                    style: text.labelMedium?.copyWith(
                      color: selected ? AppColors.orangeDark : scheme.onSurface,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                dateLabel,
                maxLines: 1,
                style: text.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CountdownExpiryPanel extends StatelessWidget {
  const _CountdownExpiryPanel({
    required this.daysLeft,
    required this.expiryDate,
    required this.priorityColor,
    required this.onChangeDate,
  });

  final int daysLeft;
  final DateTime expiryDate;
  final Color priorityColor;
  final VoidCallback onChangeDate;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final isExpired = daysLeft < 0;
    final progress = isExpired ? 1.0 : (1.0 - (daysLeft / 14.0)).clamp(0.1, 1.0);
    final ringText = isExpired ? '${-daysLeft}d' : '$daysLeft';
    final headline = isExpired
        ? 'Expired ${-daysLeft}d ago'
        : daysLeft == 0
            ? 'Expires today'
            : '$daysLeft ${daysLeft == 1 ? 'day' : 'days'} remaining';

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Row(
        children: [
          SizedBox(
            width: 56,
            height: 56,
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox(
                  width: 56,
                  height: 56,
                  child: CircularProgressIndicator(
                    value: progress,
                    strokeWidth: 5,
                    backgroundColor: priorityColor.withValues(alpha: 0.16),
                    valueColor: AlwaysStoppedAnimation<Color>(priorityColor),
                  ),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    isExpired ? 'Expired\n$ringText ago' : ringText,
                    textAlign: TextAlign.center,
                    style: text.labelMedium?.copyWith(
                      color: priorityColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  headline,
                  style: text.titleSmall?.copyWith(
                    color: isExpired ? AppColors.critical : scheme.onSurface,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  DateFormat('EEE, d MMM y').format(expiryDate),
                  style: text.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          Flexible(
            child: TextButton(
              onPressed: onChangeDate,
              style: TextButton.styleFrom(
                minimumSize: const Size(0, 36),
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
              ),
              child: const FittedBox(
                fit: BoxFit.scaleDown,
                child: Text('Change date', maxLines: 1),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PriorityContextBanner extends StatelessWidget {
  const _PriorityContextBanner({
    required this.priority,
    required this.matchingRecipes,
    required this.onCookTopRecipe,
  });

  final ExpiryPriority priority;
  final List<RankedRecipe> matchingRecipes;
  final VoidCallback? onCookTopRecipe;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;
    final tokens = context.tokens;

    if (priority == ExpiryPriority.expired) {
      return Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.critical.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: AppColors.critical.withValues(alpha: 0.3)),
        ),
        child: Row(
          children: [
            const Icon(Icons.warning_amber_rounded,
                color: AppColors.critical, size: AppSizes.icon),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                'Past its date. Check before use or discard.',
                style: text.bodySmall?.copyWith(
                  color: AppColors.critical,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (priority == ExpiryPriority.critical || priority == ExpiryPriority.high) {
      return Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.orange.withValues(alpha: AppSizes.iconBadgeBgAlpha),
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: AppColors.orange.withValues(alpha: 0.35)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.bolt_rounded,
                    color: AppColors.orangeDark, size: AppSizes.iconSm),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    'Use soon',
                    style: text.titleSmall?.copyWith(
                      color: AppColors.orangeDark,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            if (matchingRecipes.isNotEmpty && onCookTopRecipe != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                        vertical: AppSpacing.xs,
                      ),
                      decoration: BoxDecoration(
                        color: scheme.surface,
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                        border: Border.all(color: tokens.hairline),
                      ),
                      child: Text(
                        matchingRecipes.first.recipe.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.labelMedium,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  FilledButton(
                    onPressed: onCookTopRecipe,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(64, 36),
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                    ),
                    child: const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text('Cook', maxLines: 1),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: tokens.hairline),
      ),
      child: Row(
        children: [
          const Icon(Icons.calendar_today_outlined,
              color: AppColors.orange, size: AppSizes.iconSm),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              matchingRecipes.isNotEmpty
                  ? 'Plan it • ${matchingRecipes.length} matching recipes'
                  : 'Plan it',
              style: text.bodySmall?.copyWith(
                color: scheme.onSurface,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FactsGrid extends StatelessWidget {
  const _FactsGrid({
    required this.quantity,
    required this.storage,
    required this.storageIcon,
    required this.addedOn,
  });

  final String quantity;
  final String storage;
  final IconData storageIcon;
  final String addedOn;

  @override
  Widget build(BuildContext context) {
    final hairline = context.tokens.hairline;
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          _FactRow(
            icon: Icons.inventory_2_outlined,
            label: 'Quantity',
            value: quantity,
          ),
          Divider(height: 1, thickness: 1, color: hairline),
          _FactRow(
            icon: storageIcon,
            label: 'Storage',
            value: storage,
          ),
          Divider(height: 1, thickness: 1, color: hairline),
          _FactRow(
            icon: Icons.history_rounded,
            label: 'Added on',
            value: addedOn,
          ),
        ],
      ),
    );
  }
}

class _FactRow extends StatelessWidget {
  const _FactRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm + 2,
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: AppColors.orangeDark),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              label,
              style: text.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text(
                value,
                maxLines: 1,
                style: text.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: scheme.onSurface,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FactCell extends StatelessWidget {
  const _FactCell({
    required this.icon,
    required this.label,
    required this.value,
    this.valueColor,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Row(
        children: [
          IconBadge(
            icon: icon,
            size: AppSizes.detailsFactIconBadge,
            iconSize: AppSizes.detailsFactIcon,
            radius: AppSizes.detailsFactRadius,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: text.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                Text(
                  value,
                  style: text.labelMedium?.copyWith(
                    color: valueColor ?? scheme.onSurface,
                    fontWeight: FontWeight.w700,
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

class _QuickUseStepper extends StatelessWidget {
  const _QuickUseStepper({
    required this.usedAmount,
    required this.totalQuantity,
    required this.unit,
    required this.onDecrement,
    required this.onIncrement,
    required this.onUpdate,
  });

  final double usedAmount;
  final double totalQuantity;
  final String unit;
  final VoidCallback? onDecrement;
  final VoidCallback? onIncrement;
  final VoidCallback onUpdate;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final usedStr = usedAmount % 1 == 0
        ? usedAmount.toInt().toString()
        : usedAmount.toStringAsFixed(1);
    final totalStr = Ingredient.formatQuantity(totalQuantity, unit);

    return AppCard(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: AppSpacing.xs,
        runSpacing: AppSpacing.xs,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                icon: const Icon(Icons.remove_circle_outline),
                constraints: const BoxConstraints.tightFor(width: 44, height: 44),
                padding: EdgeInsets.zero,
                onPressed: onDecrement,
              ),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    'Use $usedStr of $totalStr',
                    maxLines: 1,
                    style: text.titleSmall?.copyWith(
                      color: scheme.onSurface,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.add_circle_outline),
                constraints: const BoxConstraints.tightFor(width: 44, height: 44),
                padding: EdgeInsets.zero,
                onPressed: onIncrement,
              ),
            ],
          ),
          FilledButton.tonal(
            onPressed: onUpdate,
            style: FilledButton.styleFrom(
              minimumSize: const Size(76, 36),
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            ),
            child: const FittedBox(
              fit: BoxFit.scaleDown,
              child: Text('Update', maxLines: 1),
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionTileButton extends StatelessWidget {
  const _ActionTileButton({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.isDestructive = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;
  final bool isDestructive;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fg = isDestructive ? AppColors.critical : scheme.onSurface;
    final borderColor = isDestructive
        ? AppColors.critical.withValues(alpha: 0.45)
        : context.tokens.hairline;

    return OutlinedButton(
      onPressed: () {
        HapticFeedback.lightImpact();
        onPressed();
      },
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, AppSizes.detailsActionHeight),
        maximumSize: const Size.fromHeight(AppSizes.detailsActionHeight),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.xs,
        ),
        foregroundColor: fg,
        side: BorderSide(color: borderColor),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: AppSizes.iconSm, color: fg),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: fg,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniRecipeCard extends StatelessWidget {
  const _MiniRecipeCard({required this.ranked, required this.onTap});
  final RankedRecipe ranked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 184,
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: context.tokens.hairline),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 16 / 9,
              child: RecipeImage(
                recipe: ranked.recipe,
                enableHero: false,
                fillParent: true,
                borderRadius: BorderRadius.zero,
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.xs + 2),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      ranked.recipe.title,
                      style: text.labelMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                      maxLines: 2,
                    ),
                    Text(
                      '${ranked.recipe.minutes} min',
                      maxLines: 1,
                      style: text.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
