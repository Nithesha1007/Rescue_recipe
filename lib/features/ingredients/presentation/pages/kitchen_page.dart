import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/domain/expiry_priority.dart';
import '../../../../core/domain/ingredient_emoji.dart';
import '../../../../core/domain/ingredient_vocabulary.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/error_state.dart';
import '../../../../core/widgets/expiry_disclaimer.dart';
import '../../../../core/widgets/freshness_ring.dart';
import '../../../../core/widgets/loading_skeleton.dart';
import '../../../../core/widgets/priority_chip.dart';
import '../../../../core/widgets/responsive_builder.dart';
import '../../../recipes/domain/services/media_resolver.dart';
import '../../../recipes/presentation/cubit/rescue_suggestions_cubit.dart';
import '../../../shell/presentation/cubit/navigation_cubit.dart';
import '../../domain/entities/ingredient.dart';
import '../../domain/utils/ingredient_catalog.dart';
import '../cubit/inventory_cubit.dart';
import '../cubit/inventory_state.dart';
import '../../../voice/presentation/bloc/voice_input_bloc.dart';
import '../../../voice/presentation/bloc/voice_input_event.dart';
import '../../../voice/presentation/pages/voice_input_page.dart';
import '../widgets/add_ingredient_sheet.dart';
import '../widgets/ingredient_details_sheet.dart';
import '../widgets/ingredient_form_sheet.dart';

enum KitchenSort { expiringFirst, recentlyAdded, category }
enum KitchenViewMode { inventory, expiry }

class KitchenPage extends StatefulWidget {
  const KitchenPage({super.key});

  @override
  State<KitchenPage> createState() => _KitchenPageState();
}

class _KitchenPageState extends State<KitchenPage> {
  KitchenViewMode _viewMode = KitchenViewMode.inventory;
  String _selectedStorageTab = 'All'; // All, Fridge, Freezer, Pantry
  String? _selectedCategory; // null = all
  KitchenSort _sortOrder = KitchenSort.expiringFirst;
  String _searchQuery = '';
  bool _isGridMode = false;

  final Map<String, String?> _ingredientPhotoCache = {};

  static const List<({String key, String displayName, String emoji})> _categoryTabs = [
    (key: 'All', displayName: 'All', emoji: '🍽️'),
    (key: 'vegetables', displayName: 'Veg', emoji: '🥦'),
    (key: 'fruits', displayName: 'Fruits', emoji: '🍎'),
    (key: 'dairyEggs', displayName: 'Dairy', emoji: '🥛'),
    (key: 'meatFish', displayName: 'Meat', emoji: '🍗'),
    (key: 'grainsPulses', displayName: 'Grains', emoji: '🌾'),
    (key: 'spicesStaples', displayName: 'Spices', emoji: '🧂'),
  ];

  @override
  void initState() {
    super.initState();
    final cubit = context.read<InventoryCubit>();
    if (cubit.state is InventoryInitial) {
      cubit.loadIngredients();
    }
  }

  void _openAddSheet() {
    AddIngredientSheet.show(
      context,
      onAdd: (ingredient, addAnother) async {
        await context.read<InventoryCubit>().add(ingredient);
        if (mounted) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(content: Text('Added ${ingredient.displayName}')),
            );
        }
      },
    );
  }

  void _openDetailsSheet(Ingredient item) {
    IngredientDetailsSheet.show(
      context,
      ingredient: item,
      onFindRecipes: () {
        context.read<RescueSuggestionsCubit>().toggleFocusIngredient(item.name);
        context.read<NavigationCubit>().select(NavTab.recipes);
      },
    );
  }

  void _showInfoSheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.all(AppSpacing.lg),
        decoration: BoxDecoration(
          color: Theme.of(ctx).colorScheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.info_outline_rounded, color: AppColors.orange),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        'About Kitchen Freshness',
                        style: Theme.of(ctx).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                const ExpiryDisclaimer(),
                const SizedBox(height: AppSpacing.lg),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('Got it'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _markUsed(Ingredient item) {
    HapticFeedback.lightImpact();
    context.read<InventoryCubit>().markUsed(item.id);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('Used ${item.displayName}.'),
          action: SnackBarAction(
            label: 'Undo',
            textColor: AppColors.orange,
            onPressed: () => context.read<InventoryCubit>().restore(item),
          ),
        ),
      );
  }

  void _markDiscarded(Ingredient item) {
    HapticFeedback.lightImpact();
    context.read<InventoryCubit>().markDiscarded(item.id);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('Marked ${item.displayName} as discarded.'),
          action: SnackBarAction(
            label: 'Undo',
            textColor: AppColors.orange,
            onPressed: () => context.read<InventoryCubit>().restore(item),
          ),
        ),
      );
  }

  void _delete(Ingredient item) {
    HapticFeedback.heavyImpact();
    context.read<InventoryCubit>().delete(item.id);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('Deleted ${item.displayName}.'),
          action: SnackBarAction(
            label: 'Undo',
            textColor: AppColors.orange,
            onPressed: () => context.read<InventoryCubit>().restore(item),
          ),
        ),
      );
  }

  void _moveStorage(Ingredient item, StorageLocation newStorage) {
    final updated = item.copyWith(storage: newStorage);
    context.read<InventoryCubit>().update(updated);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Moved ${item.displayName} to ${newStorage.displayName}')),
    );
  }

  bool _shouldShowPhoto(Ingredient item) {
    final cat = IngredientCatalog.getCategory(item.name);
    return cat == IngredientCategory.vegetables ||
        cat == IngredientCategory.fruits ||
        item.name.toLowerCase().contains('herb') ||
        item.name.toLowerCase().contains('pepper');
  }

  void _fetchPhotoIfNeeded(String ingredientName) {
    if (_ingredientPhotoCache.containsKey(ingredientName)) return;
    if (sl.isRegistered<MediaResolver>()) {
      sl<MediaResolver>().resolveIngredientMedia(ingredientName: ingredientName).then((res) {
        if (mounted && res != null) {
          setState(() => _ingredientPhotoCache[ingredientName] = res.url);
        }
      });
    }
  }

  void _showItemActionSheet(BuildContext context, Ingredient item) {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.xs),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.displayName,
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                      ),
                    ),
                    PriorityChip(priority: item.priority(), dense: true),
                  ],
                ),
              ),
              const Divider(),
              ListTile(
                leading: const Icon(Icons.check_circle_outline, color: AppColors.low),
                title: const Text('Mark as Used'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _markUsed(item);
                },
              ),
              ListTile(
                leading: const Icon(Icons.edit_outlined),
                title: const Text('Edit ingredient'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  final cubit = context.read<InventoryCubit>();
                  IngredientFormSheet.show(context, initial: item).then((updated) {
                    if (updated != null) {
                      cubit.update(updated);
                    }
                  });
                },
              ),
              ListTile(
                leading: const Icon(Icons.drive_file_move_outlined),
                title: const Text('Move storage location'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _showMoveStorageDialog(context, item);
                },
              ),
              ListTile(
                leading: const Icon(Icons.delete_sweep_outlined, color: AppColors.critical),
                title: const Text('Mark as Discarded'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _markDiscarded(item);
                },
              ),
              ListTile(
                leading: const Icon(Icons.delete_outline, color: AppColors.critical),
                title: const Text('Delete permanently', style: TextStyle(color: AppColors.critical)),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _delete(item);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showMoveStorageDialog(BuildContext context, Ingredient item) {
    showDialog<void>(
      context: context,
      builder: (dlgCtx) => SimpleDialog(
        title: Text('Move ${item.displayName} to:'),
        children: StorageLocation.values.map((loc) {
          return SimpleDialogOption(
            onPressed: () {
              Navigator.of(dlgCtx).pop();
              _moveStorage(item, loc);
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: [
                  Icon(loc.icon, size: 20, color: AppColors.orange),
                  const SizedBox(width: AppSpacing.md),
                  Text(loc.displayName),
                ],
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final text = context.text;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('My Kitchen', style: text.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
            BlocBuilder<InventoryCubit, InventoryState>(
              builder: (context, state) {
                final count = state is InventoryLoaded ? state.items.length : 0;
                return Text(
                  '$count item${count == 1 ? "" : "s"} in stock',
                  style: text.bodySmall?.copyWith(color: AppColors.inkSoft),
                );
              },
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.info_outline_rounded),
            tooltip: 'Freshness info',
            onPressed: _showInfoSheet,
          ),
          PopupMenuButton<KitchenSort>(
            icon: const Icon(Icons.sort_rounded),
            tooltip: 'Sort ingredients',
            onSelected: (sort) => setState(() => _sortOrder = sort),
            itemBuilder: (_) => const [
              PopupMenuItem(value: KitchenSort.expiringFirst, child: Text('Expiring first')),
              PopupMenuItem(value: KitchenSort.recentlyAdded, child: Text('Recently added')),
              PopupMenuItem(value: KitchenSort.category, child: Text('By category')),
            ],
          ),
          IconButton(
            icon: Icon(_isGridMode ? Icons.view_list_rounded : Icons.grid_view_rounded),
            tooltip: _isGridMode ? 'List view' : 'Grid view',
            onPressed: () => setState(() => _isGridMode = !_isGridMode),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openAddSheet,
        icon: const Icon(Icons.add),
        label: const Text('Add ingredient'),
      ),
      body: Column(
        children: [
          // 2. View switch Kitchen | Expiry as a soft pill control with an animated thumb (no outline)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.xs),
            child: Container(
              height: 40,
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(AppRadius.pill),
                border: Border.all(color: tokens.hairline),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() => _viewMode = KitchenViewMode.inventory),
                      behavior: HitTestBehavior.opaque,
                      child: AnimatedContainer(
                        duration: AppDurations.fast,
                        decoration: BoxDecoration(
                          color: _viewMode == KitchenViewMode.inventory
                              ? AppColors.orange
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          'Kitchen',
                          style: text.labelMedium?.copyWith(
                            color: _viewMode == KitchenViewMode.inventory ? AppColors.white : AppColors.inkSoft,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() => _viewMode = KitchenViewMode.expiry),
                      behavior: HitTestBehavior.opaque,
                      child: AnimatedContainer(
                        duration: AppDurations.fast,
                        decoration: BoxDecoration(
                          color: _viewMode == KitchenViewMode.expiry
                              ? AppColors.orange
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          'Expiry',
                          style: text.labelMedium?.copyWith(
                            color: _viewMode == KitchenViewMode.expiry ? AppColors.white : AppColors.inkSoft,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          Expanded(
            child: BlocBuilder<InventoryCubit, InventoryState>(
              builder: (context, state) {
                if (state is InventoryLoading || state is InventoryInitial) {
                  return const ContentContainer(
                    vertical: AppSpacing.xl,
                    child: LoadingSkeletonList(count: 4),
                  );
                }

                if (state is InventoryError) {
                  return ErrorState(
                    message: state.message,
                    onRetry: () => context.read<InventoryCubit>().loadIngredients(),
                  );
                }

                if (state is InventoryEmpty) {
                  return _buildEmptyState();
                }

                if (state is InventoryLoaded) {
                  // Canonical name normalization migration
                  final items = state.items.map((i) {
                    final canonical = IngredientVocabulary.resolve(i.name);
                    if (canonical != i.name) {
                      return i.copyWith(name: canonical);
                    }
                    return i;
                  }).toList();

                  return _viewMode == KitchenViewMode.expiry
                      ? _buildExpiryView(context, items)
                      : _buildInventoryView(context, items);
                }

                return const SizedBox.shrink();
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: EmptyState(
        icon: Icons.kitchen_outlined,
        title: 'Your kitchen is empty',
        message: 'Add ingredients or tap suggestions below to get started.',
        actionLabel: 'Add first ingredient',
        onAction: _openAddSheet,
        extraContent: Padding(
          padding: const EdgeInsets.only(top: AppSpacing.lg),
          child: Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            alignment: WrapAlignment.center,
            children: [
              ActionChip(
                avatar: const Text('🍅'),
                label: const Text('Add Tomatoes'),
                onPressed: () {
                  context.read<InventoryCubit>().add(Ingredient(
                    id: 'ing_${DateTime.now().millisecondsSinceEpoch}',
                    name: 'tomato',
                    quantity: 2,
                    unit: 'pcs',
                    expiryDate: DateTime.now().add(const Duration(days: 3)),
                    addedAt: DateTime.now(),
                    storage: StorageLocation.fridge,
                  ));
                },
              ),
              ActionChip(
                avatar: const Text('🧅'),
                label: const Text('Add Onions'),
                onPressed: () {
                  context.read<InventoryCubit>().add(Ingredient(
                    id: 'ing_${DateTime.now().millisecondsSinceEpoch}',
                    name: 'onion',
                    quantity: 3,
                    unit: 'pcs',
                    expiryDate: DateTime.now().add(const Duration(days: 7)),
                    addedAt: DateTime.now(),
                    storage: StorageLocation.pantry,
                  ));
                },
              ),
              ActionChip(
                avatar: const Text('🥬'),
                label: const Text('Add Spinach'),
                onPressed: () {
                  context.read<InventoryCubit>().add(Ingredient(
                    id: 'ing_${DateTime.now().millisecondsSinceEpoch}',
                    name: 'spinach',
                    quantity: 100,
                    unit: 'g',
                    expiryDate: DateTime.now().add(const Duration(days: 2)),
                    addedAt: DateTime.now(),
                    storage: StorageLocation.fridge,
                  ));
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInventoryView(BuildContext context, List<Ingredient> allItems) {
    final now = DateTime.now();
    final todayDate = DateTime(now.year, now.month, now.day);
    final tokens = context.tokens;
    final text = context.text;

    for (final item in allItems) {
      if (_shouldShowPhoto(item)) {
        _fetchPhotoIfNeeded(item.name);
      }
    }

    var filtered = allItems;
    if (_selectedStorageTab != 'All') {
      filtered = filtered.where((i) {
        return i.storage.displayName.toLowerCase() == _selectedStorageTab.toLowerCase();
      }).toList();
    }

    if (_selectedCategory != null && _selectedCategory != 'All') {
      filtered = filtered.where((i) {
        final cat = IngredientCatalog.getCategory(i.name);
        return cat.name.toLowerCase() == _selectedCategory!.toLowerCase() ||
            cat.displayName.toLowerCase() == _selectedCategory!.toLowerCase();
      }).toList();
    }

    if (_searchQuery.trim().isNotEmpty) {
      final q = _searchQuery.trim().toLowerCase();
      filtered = filtered.where((i) => i.name.toLowerCase().contains(q) || i.displayName.toLowerCase().contains(q)).toList();
    }

    filtered = List<Ingredient>.from(filtered);
    switch (_sortOrder) {
      case KitchenSort.expiringFirst:
        filtered.sort((a, b) {
          final aDays = a.daysLeft(today: todayDate) ?? 999;
          final bDays = b.daysLeft(today: todayDate) ?? 999;
          return aDays.compareTo(bDays);
        });
        break;
      case KitchenSort.recentlyAdded:
        filtered.sort((a, b) => b.addedAt.compareTo(a.addedAt));
        break;
      case KitchenSort.category:
        filtered.sort((a, b) {
          final catA = IngredientCatalog.getCategory(a.name).displayName;
          final catB = IngredientCatalog.getCategory(b.name).displayName;
          return catA.compareTo(catB);
        });
        break;
    }

    // 3. Compact "Kitchen Health" bar calculation
    int expiredC = 0, criticalC = 0, highC = 0, mediumC = 0, fineC = 0;
    for (final i in allItems) {
      final p = i.priority(today: todayDate);
      switch (p) {
        case ExpiryPriority.expired:
          expiredC++;
          break;
        case ExpiryPriority.critical:
          criticalC++;
          break;
        case ExpiryPriority.high:
          highC++;
          break;
        case ExpiryPriority.medium:
          mediumC++;
          break;
        case ExpiryPriority.low:
        case ExpiryPriority.unknown:
          fineC++;
          break;
      }
    }

    return ListView(
      padding: const EdgeInsets.only(bottom: 120), // Lifted so FAB never covers last card
      children: [
        // 3. Kitchen Health Row: Segmented mini bar + legend (no border box)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.xs),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      'Kitchen Health',
                      style: text.labelMedium?.copyWith(fontWeight: FontWeight.bold),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Text(
                    '${allItems.length} total',
                    style: text.bodySmall?.copyWith(color: AppColors.inkSoft),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.pill),
                child: SizedBox(
                  height: 8,
                  child: Row(
                    children: [
                      if (expiredC > 0) Expanded(flex: expiredC, child: Container(color: AppColors.expired)),
                      if (criticalC > 0) ...[
                        if (expiredC > 0) const SizedBox(width: 4),
                        Expanded(flex: criticalC, child: Container(color: AppColors.critical)),
                      ],
                      if (highC > 0) ...[
                        if (expiredC > 0 || criticalC > 0) const SizedBox(width: 4),
                        Expanded(flex: highC, child: Container(color: AppColors.high)),
                      ],
                      if (mediumC > 0) ...[
                        if (expiredC > 0 || criticalC > 0 || highC > 0) const SizedBox(width: 4),
                        Expanded(flex: mediumC, child: Container(color: AppColors.medium)),
                      ],
                      if (fineC > 0) ...[
                        if (expiredC > 0 || criticalC > 0 || highC > 0 || mediumC > 0) const SizedBox(width: 4),
                        Expanded(flex: fineC, child: Container(color: AppColors.low)),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: AppSpacing.sm,
                children: [
                  if (expiredC > 0) _healthLegend(AppColors.expired, '$expiredC Expired'),
                  if (criticalC > 0) _healthLegend(AppColors.critical, '$criticalC Urgent'),
                  if (highC > 0) _healthLegend(AppColors.high, '$highC Soon'),
                  if (mediumC > 0) _healthLegend(AppColors.medium, '$mediumC Medium'),
                  if (fineC > 0) _healthLegend(AppColors.low, '$fineC Fresh'),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),

        // 4. Storage Zones: 4 tappable zone tiles in a row (All, Fridge, Freezer, Pantry)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          child: Row(
            children: [
              _buildZoneTile('All', Icons.all_inbox_rounded, allItems, todayDate),
              const SizedBox(width: AppSpacing.xs),
              _buildZoneTile('Fridge', Icons.kitchen_rounded, allItems, todayDate),
              const SizedBox(width: AppSpacing.xs),
              _buildZoneTile('Freezer', Icons.ac_unit_rounded, allItems, todayDate),
              const SizedBox(width: AppSpacing.xs),
              _buildZoneTile('Pantry', Icons.inventory_2_rounded, allItems, todayDate),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        // 5. Categories: Horizontal row of round emoji badges with small label below
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          child: Row(
            children: _categoryTabs.map((tab) {
              final isSel = (_selectedCategory == null && tab.key == 'All') || _selectedCategory == tab.key;
              return Padding(
                padding: const EdgeInsets.only(right: AppSpacing.md),
                child: GestureDetector(
                  onTap: () {
                    HapticFeedback.lightImpact();
                    setState(() => _selectedCategory = tab.key == 'All' ? null : tab.key);
                  },
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isSel ? AppColors.orange.withValues(alpha: 0.15) : tokens.hairline,
                          border: isSel ? Border.all(color: AppColors.orange, width: 2) : Border.all(color: tokens.hairline),
                        ),
                        alignment: Alignment.center,
                        child: Text(tab.emoji, style: AppTypography.largeEmoji),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        tab.displayName,
                        style: text.labelSmall?.copyWith(
                          fontWeight: isSel ? FontWeight.bold : FontWeight.normal,
                          color: isSel ? AppColors.orange : AppColors.inkSoft,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),

        // 6. Search Pill: Soft filled pill (no dark outline) with search icon, clear and mic
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.xs),
          child: Container(
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(AppRadius.pill),
              border: Border.all(color: tokens.hairline),
            ),
            child: TextField(
              decoration: InputDecoration(
                hintText: 'Search kitchen items...',
                prefixIcon: const Icon(Icons.search_rounded, size: 20),
                suffixIcon: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_searchQuery.isNotEmpty)
                      IconButton(
                        icon: const Icon(Icons.clear_rounded, size: 18),
                        onPressed: () => setState(() => _searchQuery = ''),
                      ),
                    IconButton(
                      icon: const Icon(Icons.mic_rounded, color: AppColors.orange, size: 20),
                      onPressed: () {
                        context.read<VoiceInputBloc>().add(const StartListening());
                        Navigator.push(context, MaterialPageRoute(builder: (_) => const VoiceInputPage()));
                      },
                    ),
                  ],
                ),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
              ),
              onChanged: (val) => setState(() => _searchQuery = val),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.xs),

        // 7. Item Cards / Grid
        if (filtered.isEmpty)
          Padding(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Center(
              child: Text(
                'No ingredients match current filters.',
                style: text.bodyMedium?.copyWith(color: AppColors.inkSoft),
              ),
            ),
          )
        else if (_isGridMode)
          _buildGridView(context, filtered, todayDate)
        else
          Column(
            children: [
              for (final item in filtered)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: 4),
                  child: _buildItemCard(context, item, todayDate),
                ),
            ],
          ),
      ],
    );
  }

  Widget _healthLegend(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 6, height: 6, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 4),
        Text(label, style: AppTypography.badgeTiny.copyWith(color: AppColors.inkSoft)),
      ],
    );
  }

  Widget _buildZoneTile(String title, IconData icon, List<Ingredient> allItems, DateTime today) {
    final isSel = _selectedStorageTab.toLowerCase() == title.toLowerCase();
    final itemsInZone = title == 'All'
        ? allItems
        : allItems.where((i) => i.storage.displayName.toLowerCase() == title.toLowerCase()).toList();

    final hasCritical = itemsInZone.any((i) {
      final p = i.priority(today: today);
      return p == ExpiryPriority.critical || p == ExpiryPriority.expired;
    });

    final tokens = context.tokens;

    return Expanded(
      child: GestureDetector(
        onTap: () {
          HapticFeedback.lightImpact();
          setState(() => _selectedStorageTab = title);
        },
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm, horizontal: 2),
          decoration: BoxDecoration(
            color: isSel
                ? AppColors.orange.withValues(alpha: 0.12)
                : Theme.of(context).colorScheme.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(
              color: isSel ? AppColors.orange.withValues(alpha: 0.5) : tokens.hairline,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Icon(icon, size: 20, color: isSel ? AppColors.orange : AppColors.inkSoft),
                  if (hasCritical)
                    Positioned(
                      top: -2,
                      right: -4,
                      child: Container(
                        width: 6,
                        height: 6,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.critical,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                title,
                style: AppTypography.cardMicro.copyWith(
                  fontWeight: isSel ? FontWeight.bold : FontWeight.w500,
                  color: isSel ? AppColors.orange : AppColors.inkSoft,
                ),
                maxLines: 1,
              ),
              Text(
                '${itemsInZone.length}',
                style: AppTypography.cardMicro.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildItemCard(BuildContext context, Ingredient item, DateTime todayDate) {
    final priority = item.priority(today: todayDate);
    final pColor = context.tokens.priorityColor(priority);
    final text = context.text;
    final showPhoto = _shouldShowPhoto(item);
    final photo = showPhoto ? _ingredientPhotoCache[item.name] : null;

    return Dismissible(
      key: Key(item.id),
      direction: DismissDirection.horizontal,
      background: Container(
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.only(left: AppSpacing.lg),
        decoration: BoxDecoration(
          color: AppColors.low,
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: const Icon(Icons.check_circle_outline, color: AppColors.white),
      ),
      secondaryBackground: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: AppSpacing.lg),
        decoration: BoxDecoration(
          color: AppColors.critical,
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: const Icon(Icons.delete_outline, color: AppColors.white),
      ),
      onDismissed: (direction) {
        if (direction == DismissDirection.startToEnd) {
          _markUsed(item);
        } else {
          _delete(item);
        }
      },
      child: Container(
        decoration: BoxDecoration(
          color: pColor.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: context.tokens.hairline),
        ),
        child: IntrinsicHeight(
          child: Row(
            children: [
              // Left color rail
              Container(
                width: 4,
                decoration: BoxDecoration(
                  color: pColor,
                  borderRadius: const BorderRadius.horizontal(left: Radius.circular(AppRadius.md)),
                ),
              ),
              Expanded(
                child: Material(
                  color: Colors.transparent,
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 2),
                    leading: FreshnessRing(
                      daysLeft: item.daysLeft(today: todayDate),
                      ingredientName: item.name,
                      size: 44,
                      photoUrl: photo,
                    ),
                    title: Row(
                      children: [
                        Expanded(
                          child: Text(
                            item.displayName,
                            style: text.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Icon(item.storage.icon, size: 16, color: AppColors.inkSoft),
                      ],
                    ),
                    subtitle: Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: 2,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(item.quantityLabel, style: text.bodySmall?.copyWith(color: AppColors.inkSoft)),
                        PriorityChip(priority: priority, dense: true),
                      ],
                    ),
                    trailing: IconButton(
                      icon: const Icon(Icons.more_vert_rounded),
                      onPressed: () => _showItemActionSheet(context, item),
                    ),
                    onTap: () => _openDetailsSheet(item),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGridView(BuildContext context, List<Ingredient> items, DateTime today) {
    return LayoutBuilder(
      builder: (ctx, constraints) {
        int cols = 2;
        if (constraints.maxWidth >= 900) {
          cols = 4;
        } else if (constraints.maxWidth >= 600) {
          cols = 3;
        }

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          child: GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: items.length,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: cols,
              crossAxisSpacing: AppSpacing.sm,
              mainAxisSpacing: AppSpacing.sm,
              childAspectRatio: 1.1,
            ),
            itemBuilder: (ctx, idx) {
              final item = items[idx];
              final priority = item.priority(today: today);
              final pColor = context.tokens.priorityColor(priority);

              return GestureDetector(
                onTap: () => _openDetailsSheet(item),
                child: Container(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  decoration: BoxDecoration(
                    color: pColor.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    border: Border.all(color: context.tokens.hairline),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      FreshnessRing(
                        daysLeft: item.daysLeft(today: today),
                        ingredientName: item.name,
                        size: 40,
                        photoUrl: _shouldShowPhoto(item) ? _ingredientPhotoCache[item.name] : null,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        item.displayName,
                        style: context.text.labelMedium?.copyWith(fontWeight: FontWeight.bold),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        item.quantityLabel,
                        style: context.text.labelSmall?.copyWith(color: AppColors.inkSoft),
                        maxLines: 1,
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  // 8. Expiry view: Timeline style with colored dots & suggested recipe chips
  Widget _buildExpiryView(BuildContext context, List<Ingredient> allItems) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    final expired = allItems.where((i) => (i.daysLeft(today: today) ?? 999) < 0).toList();
    final todayItems = allItems.where((i) => i.daysLeft(today: today) == 0).toList();
    final tomorrowItems = allItems.where((i) => i.daysLeft(today: today) == 1).toList();
    final thisWeekItems = allItems.where((i) {
      final d = i.daysLeft(today: today);
      return d != null && d >= 2 && d <= 7;
    }).toList();
    final laterItems = allItems.where((i) => (i.daysLeft(today: today) ?? 0) > 7).toList();
    final noDateItems = allItems.where((i) => i.expiryDate == null).toList();

    return ListView(
      padding: const EdgeInsets.only(left: AppSpacing.lg, right: AppSpacing.lg, top: AppSpacing.sm, bottom: 120),
      children: [
        if (expired.isNotEmpty) _buildTimelineSection(context, 'Expired', expired, today, AppColors.expired),
        if (todayItems.isNotEmpty) _buildTimelineSection(context, 'Today', todayItems, today, AppColors.critical),
        if (tomorrowItems.isNotEmpty) _buildTimelineSection(context, 'Tomorrow', tomorrowItems, today, AppColors.high),
        if (thisWeekItems.isNotEmpty) _buildTimelineSection(context, 'This week', thisWeekItems, today, AppColors.medium),
        if (laterItems.isNotEmpty) _buildTimelineSection(context, 'Later', laterItems, today, AppColors.low),
        if (noDateItems.isNotEmpty) _buildTimelineSection(context, 'No date', noDateItems, today, AppColors.unknown),
      ],
    );
  }

  Widget _buildTimelineSection(
    BuildContext context,
    String title,
    List<Ingredient> items,
    DateTime today,
    Color color,
  ) {
    final text = Theme.of(context).textTheme;
    final tokens = context.tokens;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(width: 10, height: 10, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
              const SizedBox(width: AppSpacing.sm),
              Text('$title (${items.length})', style: text.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          for (final item in items) ...[
            Container(
              margin: const EdgeInsets.only(bottom: AppSpacing.xs),
              padding: const EdgeInsets.all(AppSpacing.sm),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                borderRadius: BorderRadius.circular(AppRadius.md),
                border: Border.all(color: tokens.hairline),
              ),
              child: Row(
                children: [
                  Text(IngredientEmoji.forIngredient(item.name), style: AppTypography.largeEmoji),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(item.displayName, style: text.bodyMedium?.copyWith(fontWeight: FontWeight.bold)),
                        Text(
                          '${item.quantityLabel} • Suggests: Quick stir-fry or soup',
                          style: text.bodySmall?.copyWith(color: AppColors.inkSoft),
                        ),
                      ],
                    ),
                  ),
                  FilledButton.tonal(
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      minimumSize: Size.zero,
                    ),
                    onPressed: () {
                      context.read<RescueSuggestionsCubit>().toggleFocusIngredient(item.name);
                      context.read<NavigationCubit>().select(NavTab.recipes);
                    },
                    child: const Text('Use now', style: AppTypography.chipLabel),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
