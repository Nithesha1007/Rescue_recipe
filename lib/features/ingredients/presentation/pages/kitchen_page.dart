import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/domain/expiry_priority.dart';
import '../../../../core/domain/ingredient_vocabulary.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/error_state.dart';
import '../../../../core/widgets/expiry_disclaimer.dart';
import '../../../../core/widgets/freshness_ring.dart';
import '../../../../core/widgets/loading_skeleton.dart';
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

enum KitchenSort { expiringFirst, recentlyAdded, category, nameAtoZ }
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
  final TextEditingController _searchController = TextEditingController();
  bool _isGridMode = false;

  final Map<String, String?> _ingredientPhotoCache = {};

  static const List<({String key, String displayName, String emoji})> _categoryTabs = [
    (key: 'All', displayName: 'All', emoji: '🍽️'),
    (key: 'vegetables', displayName: 'Vegetables', emoji: '🥦'),
    (key: 'fruits', displayName: 'Fruits', emoji: '🍎'),
    (key: 'dairyEggs', displayName: 'Dairy & Eggs', emoji: '🥛'),
    (key: 'meatFish', displayName: 'Meat & Fish', emoji: '🍗'),
    (key: 'grainsPulses', displayName: 'Grains & Pulses', emoji: '🌾'),
    (key: 'spicesStaples', displayName: 'Spices & Staples', emoji: '🧂'),
  ];

  @override
  void initState() {
    super.initState();
    final cubit = context.read<InventoryCubit>();
    if (cubit.state is InventoryInitial) {
      cubit.loadIngredients();
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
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

  void _showSortSheet(BuildContext context) {
    final theme = Theme.of(context);
    final text = context.text;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
        ),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: AppSpacing.md),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.outlineVariant,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Sort ingredients', style: text.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.pop(sheetCtx),
                  ),
                ],
              ),
              const Divider(),
              _buildSortRadioRow(
                title: 'Expiring first',
                icon: Icons.hourglass_bottom_rounded,
                sort: KitchenSort.expiringFirst,
                sheetCtx: sheetCtx,
              ),
              _buildSortRadioRow(
                title: 'Recently added',
                icon: Icons.history_rounded,
                sort: KitchenSort.recentlyAdded,
                sheetCtx: sheetCtx,
              ),
              _buildSortRadioRow(
                title: 'By category',
                icon: Icons.category_outlined,
                sort: KitchenSort.category,
                sheetCtx: sheetCtx,
              ),
              _buildSortRadioRow(
                title: 'Name A to Z',
                icon: Icons.sort_by_alpha_rounded,
                sort: KitchenSort.nameAtoZ,
                sheetCtx: sheetCtx,
              ),
              const SizedBox(height: AppSpacing.sm),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSortRadioRow({
    required String title,
    required IconData icon,
    required KitchenSort sort,
    required BuildContext sheetCtx,
  }) {
    final isSelected = _sortOrder == sort;
    final theme = Theme.of(context);
    final text = context.text;

    return InkWell(
      onTap: () {
        HapticFeedback.lightImpact();
        setState(() => _sortOrder = sort);
        Navigator.pop(sheetCtx);
      },
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm, horizontal: AppSpacing.xs),
        child: Row(
          children: [
            Icon(icon, size: 20, color: isSelected ? AppColors.orange : AppColors.inkSoft),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Text(
                title,
                style: text.bodyMedium?.copyWith(
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                  color: isSelected ? AppColors.orange : theme.colorScheme.onSurface,
                ),
              ),
            ),
            if (isSelected)
              const Icon(Icons.check_rounded, color: AppColors.orange, size: 20),
          ],
        ),
      ),
    );
  }

  void _showFilterSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (sheetCtx, setSheetState) {
          final theme = Theme.of(sheetCtx);
          final text = theme.textTheme;
          final tokens = sheetCtx.tokens;

          return Container(
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
            ),
            child: SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Handle & Title
                    Center(
                      child: Container(
                        margin: const EdgeInsets.only(bottom: AppSpacing.md),
                        width: 36,
                        height: 4,
                        decoration: BoxDecoration(
                          color: theme.colorScheme.outlineVariant,
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: Text('Filter & Sort', style: text.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () => Navigator.pop(sheetCtx),
                        ),
                      ],
                    ),
                    const Divider(),

                    // Sort Order Section
                    const SizedBox(height: AppSpacing.xs),
                    Text('Sort by', style: text.labelLarge?.copyWith(fontWeight: FontWeight.bold)),
                    const SizedBox(height: AppSpacing.xs),
                    Wrap(
                      spacing: AppSpacing.sm,
                      children: [
                        ChoiceChip(
                          label: const Text('Expiring first'),
                          selected: _sortOrder == KitchenSort.expiringFirst,
                          onSelected: (_) {
                            setState(() => _sortOrder = KitchenSort.expiringFirst);
                            setSheetState(() {});
                          },
                        ),
                        ChoiceChip(
                          label: const Text('Recently added'),
                          selected: _sortOrder == KitchenSort.recentlyAdded,
                          onSelected: (_) {
                            setState(() => _sortOrder = KitchenSort.recentlyAdded);
                            setSheetState(() {});
                          },
                        ),
                        ChoiceChip(
                          label: const Text('By category'),
                          selected: _sortOrder == KitchenSort.category,
                          onSelected: (_) {
                            setState(() => _sortOrder = KitchenSort.category);
                            setSheetState(() {});
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),

                    // Categories Grid Filter Section
                    Text('Categories', style: text.labelLarge?.copyWith(fontWeight: FontWeight.bold)),
                    const SizedBox(height: AppSpacing.xs),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.xs,
                      children: _categoryTabs.map((tab) {
                        final isSel = (_selectedCategory == null && tab.key == 'All') ||
                            _selectedCategory == tab.key;
                        return FilterChip(
                          avatar: Text(tab.emoji),
                          label: Text(tab.displayName),
                          selected: isSel,
                          onSelected: (_) {
                            setState(() {
                              _selectedCategory = tab.key == 'All' ? null : tab.key;
                            });
                            setSheetState(() {});
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: AppSpacing.lg),

                    // Freshness Disclaimer Section
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        border: Border.all(color: tokens.hairline),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.info_outline_rounded, color: AppColors.orange, size: 20),
                              const SizedBox(width: AppSpacing.sm),
                              Expanded(
                                child: Text('Kitchen Freshness Note', style: text.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          const ExpiryDisclaimer(),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),

                    // Action buttons
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () {
                              setState(() {
                                _selectedCategory = null;
                                _selectedStorageTab = 'All';
                                _sortOrder = KitchenSort.expiringFirst;
                                _searchQuery = '';
                                _searchController.clear();
                              });
                              Navigator.pop(sheetCtx);
                            },
                            child: const Text('Reset filters'),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: FilledButton(
                            onPressed: () => Navigator.pop(sheetCtx),
                            child: const Text('Apply'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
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
                    Text(
                      _formatTimeText(item.daysLeft(today: DateTime.now())),
                      style: TextStyle(
                        color: _urgencyColor(item.daysLeft(today: DateTime.now())),
                        fontWeight: FontWeight.bold,
                      ),
                    ),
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

  String _formatTimeText(int? days) {
    if (days == null) return 'No date';
    if (days < 0) return 'Expired ${(-days)}d ago';
    if (days == 0) return 'Today';
    if (days == 1) return 'Tomorrow';
    return 'In $days days';
  }

  Color _urgencyColor(int? days) {
    if (days == null) return AppColors.unknown;
    if (days < 0) return AppColors.expired;
    if (days == 0) return AppColors.critical;
    if (days == 1) return AppColors.high;
    if (days <= 5) return AppColors.medium;
    return AppColors.low;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = context.text;
    final isLight = theme.brightness == Brightness.light;

    return Scaffold(
      backgroundColor: isLight ? AppColors.cream : theme.colorScheme.surface,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'My Kitchen',
              style: text.titleLarge?.copyWith(fontWeight: FontWeight.bold),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            BlocBuilder<InventoryCubit, InventoryState>(
              builder: (context, state) {
                final count = state is InventoryLoaded ? state.items.length : 0;
                return Text(
                  '$count item${count == 1 ? "" : "s"}',
                  style: text.bodySmall?.copyWith(color: AppColors.inkSoft),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                );
              },
            ),
          ],
        ),
        actions: [
          // Sort button opening sort bottom sheet
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.sort_rounded),
            tooltip: 'Sort ingredients',
            onPressed: () => _showSortSheet(context),
          ),
          // Filter button opening bottom sheet
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.tune_rounded),
            tooltip: 'Filter categories',
            onPressed: () => _showFilterSheet(context),
          ),
          // View toggle
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: Icon(_isGridMode ? Icons.view_list_rounded : Icons.grid_view_rounded),
            tooltip: _isGridMode ? 'List view' : 'Grid view',
            onPressed: () => setState(() => _isGridMode = !_isGridMode),
          ),
        ],
      ),
      // Compact round FAB with bottom padding on list
      floatingActionButton: FloatingActionButton(
        onPressed: _openAddSheet,
        tooltip: 'Add ingredient',
        child: const Icon(Icons.add),
      ),
      body: Column(
        children: [
          // 2d. Underline Tab Bar directly under header (Kitchen | Expiry)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            child: Row(
              children: [
                Expanded(child: _buildUnderlineTab('Kitchen', KitchenViewMode.inventory)),
                const SizedBox(width: AppSpacing.md),
                Expanded(child: _buildUnderlineTab('Expiry', KitchenViewMode.expiry)),
              ],
            ),
          ),
          const Divider(height: 1),

          Expanded(
            child: BlocBuilder<InventoryCubit, InventoryState>(
              builder: (context, state) {
                if (state is InventoryLoading || state is InventoryInitial) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.xl),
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

  Widget _buildUnderlineTab(String title, KitchenViewMode mode) {
    final isSel = _viewMode == mode;
    final text = context.text;
    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        setState(() => _viewMode = mode);
      },
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.only(top: 8, bottom: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              title,
              style: text.titleSmall?.copyWith(
                color: isSel ? AppColors.orange : AppColors.inkSoft,
                fontWeight: isSel ? FontWeight.bold : FontWeight.w500,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 4),
            Container(
              height: 3,
              width: 32,
              decoration: BoxDecoration(
                color: isSel ? AppColors.orange : Colors.transparent,
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
            ),
          ],
        ),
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
                avatar: const Text('🥛'),
                label: const Text('Add Milk'),
                onPressed: () {
                  context.read<InventoryCubit>().add(Ingredient(
                    id: 'ing_${DateTime.now().millisecondsSinceEpoch}',
                    name: 'milk',
                    quantity: 1,
                    unit: 'l',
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
      filtered = filtered
          .where((i) => i.name.toLowerCase().contains(q) || i.displayName.toLowerCase().contains(q))
          .toList();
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
      case KitchenSort.nameAtoZ:
        filtered.sort((a, b) => a.displayName.toLowerCase().compareTo(b.displayName.toLowerCase()));
        break;
    }

    int expiredC = 0;
    int criticalC = 0;
    int highC = 0;
    int mediumC = 0;
    int fineC = 0;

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

    // Health sentence
    final String healthSentence;
    if (expiredC > 0 || criticalC > 0) {
      final parts = <String>[];
      if (expiredC > 0) parts.add('$expiredC expired');
      if (criticalC > 0) parts.add('$criticalC need action today');
      healthSentence = parts.join(', ');
    } else if (highC > 0) {
      healthSentence = '$highC expiring soon';
    } else if (allItems.isEmpty) {
      healthSentence = 'No ingredients in stock';
    } else {
      healthSentence = 'All items are in healthy freshness windows';
    }

    // Active category object for removable chip
    final activeTab = _selectedCategory != null
        ? _categoryTabs.firstWhere(
            (t) => t.key.toLowerCase() == _selectedCategory!.toLowerCase(),
            orElse: () => (key: _selectedCategory!, displayName: _selectedCategory!, emoji: '🏷️'),
          )
        : null;

    return ListView(
      padding: const EdgeInsets.only(bottom: 100), // Clean bottom padding clearing round FAB
      children: [
        const SizedBox(height: AppSpacing.sm),

        // 2a. Slim "Kitchen health" line: rounded segmented bar with 4dp gaps and ONE sentence below
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.pill),
                child: SizedBox(
                  height: 6,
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
                      if (allItems.isEmpty)
                        Expanded(child: Container(color: Theme.of(context).colorScheme.surfaceContainerHighest)),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                healthSentence,
                style: text.bodySmall?.copyWith(color: AppColors.inkSoft, fontWeight: FontWeight.w500),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),

        // 2b. ONE horizontal chip row for zones: All, Fridge, Freezer, Pantry with real icon and count
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildZoneChip('All', Icons.all_inbox_rounded, allItems.length),
                const SizedBox(width: AppSpacing.xs),
                _buildZoneChip(
                  'Fridge',
                  Icons.kitchen_rounded,
                  allItems.where((i) => i.storage == StorageLocation.fridge).length,
                ),
                const SizedBox(width: AppSpacing.xs),
                _buildZoneChip(
                  'Freezer',
                  Icons.ac_unit_rounded,
                  allItems.where((i) => i.storage == StorageLocation.freezer).length,
                ),
                const SizedBox(width: AppSpacing.xs),
                _buildZoneChip(
                  'Pantry',
                  Icons.inventory_2_rounded,
                  allItems.where((i) => i.storage == StorageLocation.pantry).length,
                ),
              ],
            ),
          ),
        ),

        // 2c. Active category removable chip under zone row
        if (activeTab != null && activeTab.key != 'All') ...[
          const SizedBox(height: AppSpacing.xs),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            child: Align(
              alignment: Alignment.centerLeft,
              child: InputChip(
                avatar: Text(activeTab.emoji),
                label: Text(activeTab.displayName, style: AppTypography.chipLabel),
                onDeleted: () => setState(() => _selectedCategory = null),
                deleteIconColor: AppColors.inkSoft,
              ),
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.sm),

        // 3. Search: Single Material with StadiumBorder, filled with surfaceContainer token, no outline, height 48dp
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          child: SizedBox(
            height: 48,
            child: Material(
              color: Theme.of(context).colorScheme.surfaceContainer,
              shape: const StadiumBorder(),
              clipBehavior: Clip.antiAlias,
              child: TextField(
                controller: _searchController,
                decoration: InputDecoration(
                  isDense: true,
                  filled: false,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  prefixIcon: const Icon(Icons.search_rounded, size: 20),
                  hintText: 'Search kitchen items...',
                  suffixIcon: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_searchQuery.isNotEmpty)
                        IconButton(
                          icon: const Icon(Icons.clear_rounded, size: 18),
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _searchQuery = '');
                          },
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
                  contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 12),
                ),
                onChanged: (val) => setState(() => _searchQuery = val),
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),

        // Item Cards / Grid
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

  Widget _buildZoneChip(String title, IconData icon, int count) {
    final isSel = _selectedStorageTab.toLowerCase() == title.toLowerCase();
    final tokens = context.tokens;

    return FilterChip(
      selected: isSel,
      showCheckmark: false,
      avatar: Icon(
        icon,
        size: 16,
        color: isSel ? AppColors.orange : AppColors.inkSoft,
      ),
      label: Text('$title ($count)', style: AppTypography.chipLabel),
      labelStyle: TextStyle(
        color: isSel ? AppColors.orange : AppColors.inkSoft,
        fontWeight: isSel ? FontWeight.bold : FontWeight.normal,
      ),
      selectedColor: AppColors.orange.withValues(alpha: 0.12),
      side: BorderSide(color: isSel ? AppColors.orange.withValues(alpha: 0.5) : tokens.hairline),
      onSelected: (_) {
        HapticFeedback.lightImpact();
        setState(() => _selectedStorageTab = title);
      },
    );
  }

  Widget _buildItemCard(BuildContext context, Ingredient item, DateTime todayDate) {
    final days = item.daysLeft(today: todayDate);
    final urgency = _urgencyColor(days);
    final timeText = _formatTimeText(days);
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
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: context.tokens.hairline),
        ),
        child: IntrinsicHeight(
          child: Row(
            children: [
              // 4dp urgency left rail
              Container(
                width: 4,
                decoration: BoxDecoration(
                  color: urgency,
                  borderRadius: const BorderRadius.horizontal(left: Radius.circular(AppRadius.md)),
                ),
              ),
              Expanded(
                child: Material(
                  color: Colors.transparent,
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 2),
                    leading: FreshnessRing(
                      daysLeft: days,
                      ingredientName: item.name,
                      size: 44,
                      photoUrl: photo,
                    ),
                    title: Text(
                      item.displayName,
                      style: text.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(item.storage.icon, size: 14, color: AppColors.inkSoft),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            '${item.quantityLabel} • ${item.storage.displayName}',
                            style: text.bodySmall?.copyWith(color: AppColors.inkSoft),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    trailing: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 112),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              timeText,
                              style: text.labelMedium?.copyWith(
                                color: urgency,
                                fontWeight: FontWeight.bold,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(Icons.more_vert_rounded),
                            constraints: const BoxConstraints(minWidth: 40, minHeight: 48),
                            onPressed: () => _showItemActionSheet(context, item),
                          ),
                        ],
                      ),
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
          padding: const EdgeInsets.only(left: AppSpacing.lg, right: AppSpacing.lg, bottom: 100),
          child: GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: items.length,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: cols,
              crossAxisSpacing: AppSpacing.sm,
              mainAxisSpacing: AppSpacing.sm,
              childAspectRatio: 0.72,
            ),
            itemBuilder: (ctx, idx) {
              final item = items[idx];
              final days = item.daysLeft(today: today);
              final urgency = _urgencyColor(days);
              final timeText = _formatTimeText(days);
              final text = context.text;
              final showPhoto = _shouldShowPhoto(item);
              final photo = showPhoto ? _ingredientPhotoCache[item.name] : null;

              return GestureDetector(
                onTap: () => _openDetailsSheet(item),
                onLongPress: () {
                  HapticFeedback.heavyImpact();
                  _showItemActionSheet(context, item);
                },
                child: Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surface,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    border: Border.all(color: context.tokens.hairline),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Top 60%: tinted area with big emoji/photo, corner urgency dot
                      Expanded(
                        flex: 6,
                        child: Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                urgency.withValues(alpha: 0.14),
                                Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
                              ],
                            ),
                          ),
                          child: Stack(
                            children: [
                              Center(
                                child: FreshnessRing(
                                  daysLeft: days,
                                  ingredientName: item.name,
                                  size: 52,
                                  photoUrl: photo,
                                ),
                              ),
                              // Small urgency dot on top-left corner
                              Positioned(
                                top: AppSpacing.sm,
                                left: AppSpacing.sm,
                                child: Container(
                                  width: 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    color: urgency,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      // Below: name, quantity with unit, one time-text line, storage icon bottom-right
                      Expanded(
                        flex: 4,
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.xs + 2),
                          child: Stack(
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                                children: [
                                  Text(
                                    item.displayName,
                                    style: text.labelMedium?.copyWith(fontWeight: FontWeight.bold),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  Text(
                                    item.quantityLabel,
                                    style: text.labelSmall?.copyWith(color: AppColors.inkSoft),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  Text(
                                    timeText,
                                    style: text.labelSmall?.copyWith(
                                      color: urgency,
                                      fontWeight: FontWeight.bold,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                              Positioned(
                                bottom: 0,
                                right: 0,
                                child: Icon(item.storage.icon, size: 14, color: AppColors.inkSoft),
                              ),
                            ],
                          ),
                        ),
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

  // 8. Expiry view: Vertical timeline with thin line, colored dots, count + time phrase headers,
  // real recipe suggestions from RescueSuggestionsCubit, small "Use now" / "Set date", and sticky "Use-first list" button.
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

    return Column(
      children: [
        // Sticky "Use-first list" button at the top of the view
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.xs),
          child: FilledButton.tonalIcon(
            icon: const Icon(Icons.flash_on_rounded, size: 16, color: AppColors.orange),
            label: const Text('Use-first list (jump to Rescue Plan)'),
            onPressed: () {
              HapticFeedback.lightImpact();
              context.read<NavigationCubit>().select(NavTab.recipes);
            },
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.only(left: AppSpacing.lg, right: AppSpacing.lg, top: AppSpacing.xs, bottom: 100),
            children: [
              if (expired.isNotEmpty)
                _buildTimelineSection(context, 'Expired', 'Past freshness date', expired, today, AppColors.expired),
              if (todayItems.isNotEmpty)
                _buildTimelineSection(context, 'Today', 'Expires by end of day', todayItems, today, AppColors.critical),
              if (tomorrowItems.isNotEmpty)
                _buildTimelineSection(context, 'Tomorrow', 'Needs cooking tomorrow', tomorrowItems, today, AppColors.high),
              if (thisWeekItems.isNotEmpty)
                _buildTimelineSection(context, 'This week', 'Use within 7 days', thisWeekItems, today, AppColors.medium),
              if (laterItems.isNotEmpty)
                _buildTimelineSection(context, 'Later', 'Good for over a week', laterItems, today, AppColors.low),
              if (noDateItems.isNotEmpty)
                _buildTimelineSection(context, 'No date', 'Shelf life unspecified', noDateItems, today, AppColors.unknown),
            ],
          ),
        ),
      ],
    );
  }

  String? _findMatchingRecipeTitle(BuildContext context, String ingredientName) {
    RescueSuggestionsCubit? cubit;
    try {
      cubit = context.read<RescueSuggestionsCubit>();
    } catch (_) {
      if (sl.isRegistered<RescueSuggestionsCubit>()) {
        cubit = sl<RescueSuggestionsCubit>();
      }
    }
    if (cubit == null) return null;

    final canonical = IngredientVocabulary.resolve(ingredientName).toLowerCase();
    for (final r in cubit.state.allRankedPool) {
      final usesIt = r.recipe.ingredients.any((ri) {
        final riName = IngredientVocabulary.resolve(ri.name).toLowerCase();
        return riName == canonical || riName.contains(canonical) || canonical.contains(riName);
      });
      if (usesIt) {
        return r.recipe.title;
      }
    }
    return null;
  }

  Widget _buildTimelineSection(
    BuildContext context,
    String title,
    String timePhrase,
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
              Expanded(
                child: Text(
                  '$title (${items.length}) • $timePhrase',
                  style: text.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          for (final item in items) ...[
            _buildTimelineItemRow(context, item, today, color, tokens),
          ],
        ],
      ),
    );
  }

  Widget _buildTimelineItemRow(
    BuildContext context,
    Ingredient item,
    DateTime today,
    Color color,
    AppTokens tokens,
  ) {
    final text = Theme.of(context).textTheme;
    final recipeTitle = _findMatchingRecipeTitle(context, item.name);
    final days = item.daysLeft(today: today);
    final timeText = _formatTimeText(days);

    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.xs),
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: tokens.hairline),
      ),
      child: Row(
        children: [
          // Thin vertical line indicator + emoji ring
          FreshnessRing(
            daysLeft: days,
            ingredientName: item.name,
            size: 38,
            photoUrl: _shouldShowPhoto(item) ? _ingredientPhotoCache[item.name] : null,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.displayName,
                  style: text.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  '${item.quantityLabel} • $timeText',
                  style: text.bodySmall?.copyWith(color: AppColors.inkSoft),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (recipeTitle != null)
                  Text(
                    'Try: $recipeTitle',
                    style: text.labelSmall?.copyWith(
                      color: AppColors.orange,
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          if (item.expiryDate == null)
            ActionChip(
              avatar: const Icon(Icons.edit_calendar_rounded, size: 14),
              label: const Text('Set date', style: AppTypography.chipLabel),
              onPressed: () {
                _openDetailsSheet(item);
              },
            )
          else
            TextButton(
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                foregroundColor: AppColors.orange,
              ),
              onPressed: () {
                context.read<RescueSuggestionsCubit>().toggleFocusIngredient(item.name);
                context.read<NavigationCubit>().select(NavTab.recipes);
              },
              child: const Text('Use now', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
        ],
      ),
    );
  }
}
