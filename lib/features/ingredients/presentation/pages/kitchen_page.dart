import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/domain/expiry_priority.dart';
import '../../../../core/domain/ingredient_emoji.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/error_state.dart';
import '../../../../core/widgets/expiry_disclaimer.dart';
import '../../../../core/widgets/ingredient_tile.dart';
import '../../../../core/widgets/loading_skeleton.dart';
import '../../../../core/widgets/priority_chip.dart';
import '../../../../core/widgets/responsive_builder.dart';
import '../../../recipes/domain/services/media_resolver.dart';
import '../../../shell/presentation/cubit/navigation_cubit.dart';
import '../../domain/entities/ingredient.dart';
import '../../domain/utils/ingredient_catalog.dart';
import '../cubit/inventory_cubit.dart';
import '../cubit/inventory_state.dart';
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
  ExpiryPriority? _selectedPriorityFilter;
  String _searchQuery = '';
  bool _isGridMode = false;
  final Set<String> _selectedItemIds = {};
  final bool _isMultiSelectMode = false;

  final Map<String, String?> _ingredientPhotoCache = {};

  static const List<String> _categories = [
    'All',
    'Vegetables',
    'Fruits',
    'Dairy and Eggs',
    'Meat and Fish',
    'Grains and Pulses',
    'Spices and Staples',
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

  void _openEditSheet(Ingredient item) {
    IngredientFormSheet.show(context, initial: item).then((updated) {
      if (updated != null && mounted) {
        context.read<InventoryCubit>().update(updated);
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(content: Text('Updated ${updated.displayName}')),
          );
      }
    });
  }

  void _openDetailsSheet(Ingredient item) {
    IngredientDetailsSheet.show(
      context,
      ingredient: item,
      onFindRecipes: () {
        context.read<NavigationCubit>().select(NavTab.recipes);
      },
    );
  }

  void _markUsed(Ingredient item) {
    HapticFeedback.lightImpact();
    context.read<InventoryCubit>().markUsed(item.id);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('Marked ${item.displayName} as used!'),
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
                leading: const Icon(Icons.info_outline_rounded),
                title: const Text('View ingredient details'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _openDetailsSheet(item);
                },
              ),
              ListTile(
                leading: const Icon(Icons.edit_outlined),
                title: const Text('Edit ingredient'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _openEditSheet(item);
                },
              ),
              ListTile(
                leading: const Icon(Icons.drive_file_move_outlined),
                title: const Text('Move storage location'),
                subtitle: Text('Current: ${item.storage.displayName}'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _showMoveStorageDialog(context, item);
                },
              ),
              ListTile(
                leading: const Icon(Icons.check_circle_outline, color: AppColors.low),
                title: const Text('Mark as used'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _markUsed(item);
                },
              ),
              ListTile(
                leading: const Icon(Icons.delete_sweep_outlined, color: AppColors.critical),
                title: const Text('Mark as discarded', style: TextStyle(color: AppColors.critical)),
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
                  Text(loc.emoji, style: AppTypography.mediumEmoji),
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
    return Scaffold(
      appBar: AppBar(
        title: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            _isMultiSelectMode
                ? '${_selectedItemIds.length} selected'
                : 'My Kitchen',
          ),
        ),
        actions: [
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
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.xs),
            child: SizedBox(
              width: double.infinity,
              child: SegmentedButton<KitchenViewMode>(
                segments: const [
                  ButtonSegment(value: KitchenViewMode.inventory, label: Text('Kitchen')),
                  ButtonSegment(value: KitchenViewMode.expiry, label: Text('Expiry')),
                ],
                selected: {_viewMode},
                showSelectedIcon: false,
                style: const ButtonStyle(
                  visualDensity: VisualDensity.compact,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onSelectionChanged: (set) {
                  setState(() => _viewMode = set.first);
                },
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
                  return _viewMode == KitchenViewMode.expiry
                      ? _buildExpiryView(context, state.items)
                      : _buildInventoryView(context, state.items);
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

    for (final item in allItems) {
      _fetchPhotoIfNeeded(item.name);
    }

    var filtered = allItems;
    if (_selectedStorageTab != 'All') {
      filtered = filtered.where((i) {
        return i.storage.displayName.toLowerCase() == _selectedStorageTab.toLowerCase();
      }).toList();
    }

    if (_selectedCategory != null && _selectedCategory != 'All') {
      filtered = filtered.where((i) {
        return IngredientCatalog.getCategory(i.name).displayName.toLowerCase() == _selectedCategory!.toLowerCase();
      }).toList();
    }

    if (_selectedPriorityFilter != null) {
      filtered = filtered.where((i) => i.priority(today: todayDate) == _selectedPriorityFilter).toList();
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

    final urgentCount = allItems.where((i) {
      final p = i.priority(today: todayDate);
      return p == ExpiryPriority.critical || p == ExpiryPriority.high;
    }).length;

    return ListView(
      padding: const EdgeInsets.only(bottom: 100),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.xs),
          child: AppCard(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${allItems.length} items • $urgentCount at risk soon',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: AppSpacing.xs),
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  child: SizedBox(
                    height: 6,
                    child: Row(
                      children: [
                        if (urgentCount > 0)
                          Expanded(flex: urgentCount, child: Container(color: AppColors.critical)),
                        Expanded(
                          flex: (allItems.length - urgentCount).clamp(1, 999),
                          child: Container(color: AppColors.low),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),

        const Padding(
          padding: EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.xs),
          child: ExpiryDisclaimer(),
        ),

        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: Row(
            children: ['All', 'Fridge', 'Freezer', 'Pantry'].map((tab) {
              final isSel = _selectedStorageTab == tab;
              return Padding(
                padding: const EdgeInsets.only(right: AppSpacing.xs),
                child: ChoiceChip(
                  label: Text(tab),
                  selected: isSel,
                  selectedColor: AppColors.orange,
                  labelStyle: TextStyle(color: isSel ? AppColors.white : null),
                  onSelected: (_) => setState(() => _selectedStorageTab = tab),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: AppSpacing.xs),

        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: Row(
            children: _categories.map((cat) {
              final isSel = (_selectedCategory == null && cat == 'All') || _selectedCategory == cat;
              return Padding(
                padding: const EdgeInsets.only(right: AppSpacing.xs),
                child: FilterChip(
                  label: Text(cat),
                  selected: isSel,
                  selectedColor: AppColors.orange.withValues(alpha: 0.15),
                  onSelected: (_) => setState(() => _selectedCategory = cat == 'All' ? null : cat),
                ),
              );
            }).toList(),
          ),
        ),

        Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: TextField(
            decoration: InputDecoration(
              hintText: 'Search kitchen...',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _searchQuery.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear_rounded),
                      onPressed: () => setState(() => _searchQuery = ''),
                    )
                  : null,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
              isDense: true,
            ),
            onChanged: (val) => setState(() => _searchQuery = val),
          ),
        ),

        Column(
          children: [
            for (final item in filtered)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 4),
                child: _buildItemCard(context, item, todayDate),
              ),
          ],
        ),
        const Padding(
          padding: EdgeInsets.all(AppSpacing.md),
          child: ExpiryDisclaimer(),
        ),
      ],
    );
  }

  Widget _buildItemCard(BuildContext context, Ingredient item, DateTime todayDate) {
    return IngredientTile(
      name: item.displayName,
      quantityLabel: item.quantityLabel,
      priority: item.priority(today: todayDate),
      daysLeft: item.daysLeft(today: todayDate),
      photoUrl: _ingredientPhotoCache[item.name],
      storageIcon: item.storage.icon,
      onTap: () => _openDetailsSheet(item),
      trailing: IconButton(
        icon: const Icon(Icons.more_vert_rounded),
        onPressed: () => _showItemActionSheet(context, item),
      ),
    );
  }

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
    final freshItems = allItems.where((i) => (i.daysLeft(today: today) ?? 0) > 7).toList();
    final noDateItems = allItems.where((i) => i.expiryDate == null).toList();

    return ListView(
      padding: const EdgeInsets.only(left: AppSpacing.md, right: AppSpacing.md, top: AppSpacing.md, bottom: 100),
      children: [
        const ExpiryDisclaimer(),
        const SizedBox(height: AppSpacing.md),
        if (expired.isNotEmpty) _buildExpirySection(context, 'Expired', expired, today, AppColors.critical),
        if (todayItems.isNotEmpty) _buildExpirySection(context, 'Expiring Today', todayItems, today, AppColors.critical),
        if (tomorrowItems.isNotEmpty) _buildExpirySection(context, 'Tomorrow', tomorrowItems, today, AppColors.orange),
        if (thisWeekItems.isNotEmpty) _buildExpirySection(context, 'This Week', thisWeekItems, today, AppColors.medium),
        if (freshItems.isNotEmpty) _buildExpirySection(context, 'Fresh / Later', freshItems, today, AppColors.low),
        if (noDateItems.isNotEmpty) _buildExpirySection(context, 'No Expiry Date Set', noDateItems, today, AppColors.unknown),
      ],
    );
  }

  Widget _buildExpirySection(
    BuildContext context,
    String title,
    List<Ingredient> items,
    DateTime today,
    Color color,
  ) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(width: 10, height: 10, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
            const SizedBox(width: 8),
            Text(
              '$title (${items.length})',
              style: text.titleSmall?.copyWith(fontWeight: FontWeight.bold),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        for (final item in items) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.xs),
            child: AppCard(
              padding: const EdgeInsets.all(AppSpacing.sm),
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Text(IngredientEmoji.forIngredient(item.name), style: AppTypography.largeEmoji),
                title: Text(item.displayName, style: text.bodyMedium?.copyWith(fontWeight: FontWeight.bold)),
                subtitle: Text('${item.quantityLabel} • Suggests quick stir fry or curry'),
                trailing: FilledButton.tonal(
                  onPressed: () {
                    context.read<NavigationCubit>().select(NavTab.recipes);
                  },
                  child: const Text('Use now'),
                ),
                onTap: () => _openDetailsSheet(item),
              ),
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.md),
      ],
    );
  }
}
