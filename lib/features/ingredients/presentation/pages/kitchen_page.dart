import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/domain/expiry_priority.dart';
import '../../../../core/domain/ingredient_vocabulary.dart';
import '../../../../core/l10n/l10n_extensions.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/error_state.dart';
import '../../../../core/widgets/freshness_ring.dart';
import '../../../../core/widgets/loading_skeleton.dart';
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
import '../widgets/ingredient_visual.dart';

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

  static const List<({String key, String displayName, String sampleIngredient})> _categoryTabs = [
    (key: 'All', displayName: 'All', sampleIngredient: ''),
    (key: 'vegetables', displayName: 'Vegetables', sampleIngredient: 'tomato'),
    (key: 'fruits', displayName: 'Fruits', sampleIngredient: 'apple'),
    (key: 'dairyEggs', displayName: 'Dairy & Eggs', sampleIngredient: 'milk'),
    (key: 'meatFish', displayName: 'Meat & Fish', sampleIngredient: 'chicken'),
    (key: 'grainsPulses', displayName: 'Grains & Pulses', sampleIngredient: 'rice'),
    (key: 'spicesStaples', displayName: 'Spices & Staples', sampleIngredient: 'turmeric'),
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
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (sheetCtx, setSheetState) {
          final theme = Theme.of(sheetCtx);
          final scheme = theme.colorScheme;
          final text = theme.textTheme;
          final tokens = sheetCtx.tokens;

          Widget buildSortOption(String title, IconData icon, KitchenSort sort) {
            final isSelected = _sortOrder == sort;
            return InkWell(
              onTap: () {
                HapticFeedback.lightImpact();
                setState(() => _sortOrder = sort);
                setSheetState(() {});
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.sm,
                ),
                child: Row(
                  children: [
                    Icon(
                      icon,
                      size: 18,
                      color: isSelected
                          ? AppColors.orangeDark
                          : scheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        title,
                        style: text.bodyMedium?.copyWith(
                          fontWeight:
                              isSelected ? FontWeight.w700 : FontWeight.w500,
                          color: isSelected
                              ? AppColors.orangeDark
                              : scheme.onSurface,
                        ),
                      ),
                    ),
                    Icon(
                      isSelected
                          ? Icons.radio_button_checked_rounded
                          : Icons.radio_button_off_rounded,
                      size: 20,
                      color: isSelected
                          ? AppColors.orange
                          : scheme.onSurfaceVariant,
                    ),
                  ],
                ),
              ),
            );
          }

          return Container(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(sheetCtx).height * 0.85,
            ),
            decoration: BoxDecoration(
              color: scheme.surface,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
            ),
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Handle & Title
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.pageGutter,
                      AppSpacing.sm,
                      AppSpacing.sm,
                      0,
                    ),
                    child: Column(
                      children: [
                        Container(
                          margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                          width: 36,
                          height: 4,
                          decoration: BoxDecoration(
                            color: scheme.outlineVariant,
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                          ),
                        ),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Filter & Sort',
                                style: text.titleMedium
                                    ?.copyWith(fontWeight: FontWeight.bold),
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.close_rounded),
                              onPressed: () => Navigator.pop(sheetCtx),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Divider(height: 1, color: tokens.hairline),

                  // Scrollable body
                  Flexible(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(AppSpacing.pageGutter),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Sort by',
                            style: text.labelLarge
                                ?.copyWith(fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          AppCard(
                            padding: EdgeInsets.zero,
                            child: Column(
                              children: [
                                buildSortOption(
                                  'Expiring first',
                                  Icons.schedule_rounded,
                                  KitchenSort.expiringFirst,
                                ),
                                Divider(height: 1, color: tokens.hairline),
                                buildSortOption(
                                  'Recently added',
                                  Icons.history_rounded,
                                  KitchenSort.recentlyAdded,
                                ),
                                Divider(height: 1, color: tokens.hairline),
                                buildSortOption(
                                  'By category',
                                  Icons.category_outlined,
                                  KitchenSort.category,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),

                          Text(
                            'Categories',
                            style: text.labelLarge
                                ?.copyWith(fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          GridView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            padding: EdgeInsets.zero,
                            itemCount: _categoryTabs.length,
                            gridDelegate:
                                const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 2,
                              mainAxisSpacing: AppSpacing.sm,
                              crossAxisSpacing: AppSpacing.sm,
                              mainAxisExtent: 44,
                            ),
                            itemBuilder: (context, index) {
                              final tab = _categoryTabs[index];
                              final isSel = (_selectedCategory == null &&
                                      tab.key == 'All') ||
                                  _selectedCategory == tab.key;
                              return InkWell(
                                borderRadius:
                                    BorderRadius.circular(AppRadius.md),
                                onTap: () {
                                  setState(() {
                                    _selectedCategory =
                                        tab.key == 'All' ? null : tab.key;
                                  });
                                  setSheetState(() {});
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppSpacing.sm,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isSel
                                        ? AppColors.orange
                                            .withValues(alpha: 0.14)
                                        : scheme.surfaceContainerLow,
                                    borderRadius:
                                        BorderRadius.circular(AppRadius.md),
                                    border: Border.all(
                                      color: isSel
                                          ? AppColors.orange
                                          : tokens.hairline,
                                      width: isSel ? 1.5 : 1,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      tab.sampleIngredient.isEmpty
                                          ? Icon(
                                              Icons.restaurant_menu_rounded,
                                              size: 18,
                                              color: isSel
                                                  ? AppColors.orangeDark
                                                  : scheme.onSurfaceVariant,
                                            )
                                          : IngredientVisual(
                                              name: tab.sampleIngredient,
                                              size: 22,
                                            ),
                                      const SizedBox(width: AppSpacing.xs),
                                      Expanded(
                                        child: Text(
                                          tab.displayName,
                                          maxLines: 1,
                                          style: text.labelMedium?.copyWith(
                                            color: isSel
                                                ? AppColors.orangeDark
                                                : scheme.onSurface,
                                            fontWeight: isSel
                                                ? FontWeight.w700
                                                : FontWeight.w500,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                          const SizedBox(height: AppSpacing.md),
                          Text(
                            'Dates are estimates. Check before use.',
                            style: text.labelSmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Sticky Reset and Apply buttons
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
                    child: Row(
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
                            child: const Text('Reset'),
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
                  ),
                ],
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

  String _formatTimeText(int? days) => L10nFormatters.timeText(context.l10n, days);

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
        toolbarHeight: 52,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              context.l10n.navKitchenFull,
              style: text.headlineMedium?.copyWith(
                fontFamily: AppTypography.headingFont,
                fontWeight: FontWeight.w700,
                color: isLight ? AppColors.forest : theme.colorScheme.onSurface,
              ),
            ),
            BlocBuilder<InventoryCubit, InventoryState>(
              builder: (context, state) {
                final count = state is InventoryLoaded ? state.items.length : 0;
                return Text(
                  context.l10n.kitchenItemCount(count),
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
                Expanded(child: _buildUnderlineTab(context.l10n.kitchenTabInventory, KitchenViewMode.inventory)),
                const SizedBox(width: AppSpacing.md),
                Expanded(child: _buildUnderlineTab(context.l10n.kitchenTabExpiry, KitchenViewMode.expiry)),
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
        padding: const EdgeInsets.only(top: 4, bottom: 4),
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
    final l10n = context.l10n;
    return Center(
      child: EmptyState(
        icon: Icons.kitchen_outlined,
        title: l10n.kitchenEmptyTitle,
        message: l10n.kitchenEmptyMsg,
        actionLabel: l10n.kitchenAddFirst,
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
    int lowC = 0;
    int noDateC = 0;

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
          lowC++;
          break;
        case ExpiryPriority.unknown:
          noDateC++;
          break;
      }
    }

    final int datedTotal = expiredC + criticalC + highC + mediumC + lowC;

    // Expiry status sentence (never uses "safe", "fresh", or "healthy")
    final String statusSentence;
    if (allItems.isEmpty) {
      statusSentence = 'No ingredients in stock';
    } else if (datedTotal == 0 && noDateC > 0) {
      statusSentence = 'Add expiry dates to see what to use first';
    } else if (expiredC > 0 || criticalC > 0) {
      final parts = <String>[];
      if (expiredC > 0) parts.add('$expiredC expired');
      if (criticalC > 0) {
        parts.add('$criticalC ${criticalC == 1 ? 'item needs' : 'items need'} action today');
      }
      statusSentence = parts.join(', ');
    } else if (highC > 0) {
      statusSentence = '$highC expiring soon';
    } else {
      statusSentence = 'Nothing expires in the next 3 days';
    }

    final noDateItems = allItems.where((i) => i.expiryDate == null).toList();

    // Active category object for removable chip
    final activeTab = _selectedCategory != null
        ? _categoryTabs.firstWhere(
            (t) => t.key.toLowerCase() == _selectedCategory!.toLowerCase(),
            orElse: () => (
              key: _selectedCategory!,
              displayName: _selectedCategory!,
              sampleIngredient: '',
            ),
          )
        : null;

    return ListView(
      padding: const EdgeInsets.only(bottom: 104), // Clears round FAB completely
      children: [
        const SizedBox(height: AppSpacing.xs),

        // 2a. Slim expiry summary (hidden when no-date banner already covers it)
        if (datedTotal > 0 || noDateItems.isEmpty) ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.pageGutter),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (datedTotal > 0) ...[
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
                          if (lowC > 0) ...[
                            if (expiredC > 0 || criticalC > 0 || highC > 0 || mediumC > 0) const SizedBox(width: 4),
                            Expanded(flex: lowC, child: Container(color: AppColors.low)),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                ],
                Text(
                  statusSentence,
                  style: text.bodySmall?.copyWith(color: AppColors.inkSoft, fontWeight: FontWeight.w500),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
        ],

        // 2b. Storage chips in one scrollable row, equal height
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.pageGutter),
          child: Row(
            children: [
              _buildZoneChip(
                'All',
                Icons.all_inbox_rounded,
                allItems.length,
              ),
              const SizedBox(width: AppSpacing.sm),
              _buildZoneChip(
                'Fridge',
                Icons.kitchen_rounded,
                allItems.where((i) => i.storage == StorageLocation.fridge).length,
              ),
              const SizedBox(width: AppSpacing.sm),
              _buildZoneChip(
                'Freezer',
                Icons.ac_unit_rounded,
                allItems.where((i) => i.storage == StorageLocation.freezer).length,
              ),
              const SizedBox(width: AppSpacing.sm),
              _buildZoneChip(
                'Pantry',
                Icons.inventory_2_rounded,
                allItems.where((i) => i.storage == StorageLocation.pantry).length,
              ),
            ],
          ),
        ),

        // 2c. Active category removable chip under zone row
        if (activeTab != null && activeTab.key != 'All') ...[
          const SizedBox(height: AppSpacing.sm),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.pageGutter),
            child: Align(
              alignment: Alignment.centerLeft,
              child: InputChip(
                avatar: activeTab.sampleIngredient.isEmpty
                    ? const Icon(Icons.label_outline_rounded, size: 18)
                    : IngredientVisual(name: activeTab.sampleIngredient, size: 20),
                label: Text(activeTab.displayName, style: AppTypography.chipLabel),
                onDeleted: () => setState(() => _selectedCategory = null),
                deleteIconColor: AppColors.inkSoft,
              ),
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.md),

        // 3. Search: Slim StadiumBorder Material with travelling gradient border
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.pageGutter),
          child: _TravellingSearchBorder(
            child: SizedBox(
              height: 40,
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
                    hintText: 'Search kitchen items',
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
                    contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 10),
                  ),
                  onChanged: (val) => setState(() => _searchQuery = val),
                ),
              ),
            ),
          ),
        ),
        if (noDateItems.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.pageGutter),
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: 6,
              ),
              decoration: BoxDecoration(
                color: AppColors.orange.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(AppRadius.md),
                border: Border.all(
                  color: AppColors.orange.withValues(alpha: 0.35),
                ),
              ),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final scale = MediaQuery.textScalerOf(context).scale(1.0);
                  final stackAction = constraints.maxWidth < 290 || scale > 1.25;

                  final actionButton = TextButton(
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      minimumSize: Size.zero,
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                        vertical: 4,
                      ),
                      foregroundColor: AppColors.orangeDark,
                    ),
                    onPressed: () => _openBulkDateSheet(context, noDateItems),
                    child: const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text('Set dates', maxLines: 1),
                    ),
                  );

                  final label = Text(
                    '${noDateItems.length} ${noDateItems.length == 1 ? 'item has' : 'items have'} no expiry date',
                    style: text.labelMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurface,
                      fontWeight: FontWeight.w600,
                    ),
                  );

                  if (stackAction) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Padding(
                              padding: EdgeInsets.only(top: 2),
                              child: Icon(
                                Icons.event_note_rounded,
                                size: 18,
                                color: AppColors.orangeDark,
                              ),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(child: label),
                          ],
                        ),
                        Align(
                          alignment: Alignment.centerRight,
                          child: actionButton,
                        ),
                      ],
                    );
                  }

                  return Row(
                    children: [
                      const Icon(
                        Icons.event_note_rounded,
                        size: 18,
                        color: AppColors.orangeDark,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(child: label),
                      actionButton,
                    ],
                  );
                },
              ),
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.md),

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
    final fg = isSel ? AppColors.orangeDark : Theme.of(context).colorScheme.onSurfaceVariant;

    return InkWell(
      onTap: () {
        HapticFeedback.lightImpact();
        setState(() => _selectedStorageTab = title);
      },
      borderRadius: BorderRadius.circular(AppRadius.pill),
      child: Container(
        height: 34,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        decoration: BoxDecoration(
          color: isSel
              ? AppColors.orange.withValues(alpha: 0.14)
              : Theme.of(context).colorScheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(AppRadius.pill),
          border: Border.all(
            color: isSel ? AppColors.orange : tokens.hairline,
          ),
        ),
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 14, color: fg),
                const SizedBox(width: 4),
                Text(
                  '$title ($count)',
                  maxLines: 1,
                  style: AppTypography.chipLabel.copyWith(
                    color: fg,
                    fontWeight: isSel ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildItemCard(BuildContext context, Ingredient item, DateTime todayDate) {
    final days = item.daysLeft(today: todayDate);
    final urgency = _urgencyColor(days);
    final timeText = _formatTimeText(days);
    final text = context.text;
    final tokens = context.tokens;
    final scheme = Theme.of(context).colorScheme;

    return Dismissible(
      key: Key(item.id),
      direction: DismissDirection.horizontal,
      background: Container(
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.only(left: AppSpacing.lg),
        decoration: BoxDecoration(
          color: AppColors.low,
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
        child: const Icon(Icons.check_circle_outline, color: AppColors.white),
      ),
      secondaryBackground: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: AppSpacing.lg),
        decoration: BoxDecoration(
          color: AppColors.critical,
          borderRadius: BorderRadius.circular(AppRadius.lg),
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
      child: Material(
        color: scheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: BorderSide(color: tokens.hairline),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _openDetailsSheet(item),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.sm,
              AppSpacing.sm,
              AppSpacing.sm,
            ),
            child: LayoutBuilder(
                      builder: (context, constraints) {
                        final scale = MediaQuery.textScalerOf(context).scale(1.0);
                        final stackChip = constraints.maxWidth < 300 || scale > 1.25;

                        final Widget statusChip = days == null
                            ? InkWell(
                                onTap: () => _openDetailsSheet(item),
                                borderRadius: BorderRadius.circular(AppRadius.pill),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppSpacing.sm,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.orange.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(AppRadius.pill),
                                    border: Border.all(
                                      color: AppColors.orange.withValues(alpha: 0.4),
                                    ),
                                  ),
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(
                                          Icons.calendar_today_outlined,
                                          size: 13,
                                          color: AppColors.orangeDark,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          'Add date',
                                          maxLines: 1,
                                          style: text.labelSmall?.copyWith(
                                            color: AppColors.orangeDark,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              )
                            : Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.sm,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: urgency.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(AppRadius.pill),
                                ),
                                child: Text(
                                  timeText,
                                  maxLines: 1,
                                  style: text.labelSmall?.copyWith(
                                    color: urgency,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              );

                        return Row(
                          children: [
                            IngredientVisual(name: item.name, size: 48),
                            const SizedBox(width: AppSpacing.md),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    item.displayName,
                                    style: text.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                                  ),
                                  const SizedBox(height: 2),
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerLeft,
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(item.storage.icon, size: 13, color: scheme.onSurfaceVariant),
                                        const SizedBox(width: 4),
                                        Text(
                                          '${item.quantityLabel} • ${item.storage.displayName}',
                                          maxLines: 1,
                                          style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (stackChip) ...[
                                    const SizedBox(height: 6),
                                    statusChip,
                                  ],
                                ],
                              ),
                            ),
                            if (!stackChip) ...[
                              const SizedBox(width: AppSpacing.xs),
                              statusChip,
                            ],
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(Icons.more_vert_rounded),
                              constraints: const BoxConstraints(minWidth: 40, minHeight: 48),
                              onPressed: () => _showItemActionSheet(context, item),
                            ),
                          ],
                        );
                      },
                    ),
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
          padding: const EdgeInsets.only(left: AppSpacing.lg, right: AppSpacing.lg, bottom: 104),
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
              final timeText = days == null ? 'Add date' : _formatTimeText(days);
              final text = context.text;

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
            padding: const EdgeInsets.only(left: AppSpacing.lg, right: AppSpacing.lg, top: AppSpacing.xs, bottom: 96),
            children: [
              if (expired.isNotEmpty)
                _buildTimelineSection(context, 'Expired', 'Past expiry date', expired, today, AppColors.expired),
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
    final scheme = Theme.of(context).colorScheme;
    final recipeTitle = _findMatchingRecipeTitle(context, item.name);
    final days = item.daysLeft(today: today);
    final timeText = _formatTimeText(days);

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Material(
        color: scheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: BorderSide(color: tokens.hairline),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _openDetailsSheet(item),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            child: Row(
              children: [
                IngredientVisual(name: item.name, size: 48),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.displayName,
                        style: text.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${item.quantityLabel} • $timeText',
                        style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                      if (recipeTitle != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          'Try: $recipeTitle',
                          style: text.labelSmall?.copyWith(
                            color: AppColors.orangeDark,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                if (item.expiryDate == null)
                  ActionChip(
                    avatar: const Icon(Icons.edit_calendar_rounded, size: 14),
                    label: const Text('Add date', style: AppTypography.chipLabel),
                    onPressed: () => _openDetailsSheet(item),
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
          ),
        ),
      ),
    );
  }

  Future<void> _openBulkDateSheet(
    BuildContext context,
    List<Ingredient> noDateItems,
  ) async {
    final cubit = context.read<InventoryCubit>();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
      ),
      builder: (_) => _BulkExpirySheet(
        items: noDateItems,
        onApply: (updates) async {
          for (final item in updates) {
            await cubit.update(item);
          }
        },
      ),
    );
  }
}

class _BulkExpirySheet extends StatefulWidget {
  const _BulkExpirySheet({
    required this.items,
    required this.onApply,
  });

  final List<Ingredient> items;
  final Future<void> Function(List<Ingredient> updatedItems) onApply;

  @override
  State<_BulkExpirySheet> createState() => _BulkExpirySheetState();
}

class _BulkExpirySheetState extends State<_BulkExpirySheet> {
  final Map<String, int> _selectedDaysById = {};
  bool _saving = false;

  static const _quickOptions = <(String label, int days)>[
    ('Today', 0),
    ('Tomorrow', 1),
    ('+3 days', 3),
    ('+1 week', 7),
  ];

  Future<void> _apply() async {
    if (_saving || _selectedDaysById.isEmpty) return;
    setState(() => _saving = true);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final updates = <Ingredient>[];
    for (final item in widget.items) {
      final days = _selectedDaysById[item.id];
      if (days != null) {
        updates.add(
          item.copyWith(expiryDate: () => today.add(Duration(days: days))),
        );
      }
    }
    await widget.onApply(updates);
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = context.text;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.82;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: AppSpacing.sm),
          Container(
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: theme.colorScheme.outlineVariant,
              borderRadius: BorderRadius.circular(AppRadius.pill),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.md,
              AppSpacing.lg,
              AppSpacing.sm,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Set expiry dates', style: text.titleMedium),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        'Pick quick dates for items without an expiry date',
                        style: text.bodySmall?.copyWith(color: AppColors.inkSoft),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Flexible(
            child: ListView.separated(
              shrinkWrap: true,
              padding: const EdgeInsets.all(AppSpacing.lg),
              itemCount: widget.items.length,
              separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.md),
              itemBuilder: (context, index) {
                final item = widget.items[index];
                final selectedDays = _selectedDaysById[item.id];
                return Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    border: Border.all(
                      color: theme.colorScheme.outlineVariant.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          IngredientVisual(name: item.name, size: 36),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Text(
                              item.displayName,
                              style: text.titleSmall,
                              maxLines: 2,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Wrap(
                        spacing: AppSpacing.xs,
                        runSpacing: AppSpacing.xs,
                        children: _quickOptions.map((opt) {
                          final isSelected = selectedDays == opt.$2;
                          return ChoiceChip(
                            label: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(opt.$1, maxLines: 1),
                            ),
                            selected: isSelected,
                            onSelected: (selected) {
                              setState(() {
                                if (selected) {
                                  _selectedDaysById[item.id] = opt.$2;
                                } else {
                                  _selectedDaysById.remove(item.id);
                                }
                              });
                            },
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.sm,
                AppSpacing.lg,
                AppSpacing.md,
              ),
              child: SizedBox(
                width: double.infinity,
                height: AppSizes.minTap,
                child: FilledButton(
                  onPressed: _selectedDaysById.isEmpty || _saving ? null : _apply,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.orange,
                    foregroundColor: AppColors.white,
                    shape: const StadiumBorder(),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      _selectedDaysById.isEmpty
                          ? 'Apply'
                          : 'Apply (${_selectedDaysById.length})',
                      maxLines: 1,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TravellingSearchBorder extends StatefulWidget {
  const _TravellingSearchBorder({required this.child});

  final Widget child;

  @override
  State<_TravellingSearchBorder> createState() => _TravellingSearchBorderState();
}

class _TravellingSearchBorderState extends State<_TravellingSearchBorder>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disableAnimations = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (disableAnimations) {
      _controller.stop();
      _controller.value = 0;
    } else if (!_started) {
      _started = true;
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (disableAnimations) {
      return widget.child;
    }
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return CustomPaint(
          foregroundPainter: _SearchBorderPainter(
            progress: _controller.value,
            isActive: _controller.isAnimating,
            outlineColor: Theme.of(context).colorScheme.outlineVariant,
          ),
          child: child,
        );
      },
      child: widget.child,
    );
  }
}

class _SearchBorderPainter extends CustomPainter {
  const _SearchBorderPainter({
    required this.progress,
    required this.isActive,
    required this.outlineColor,
  });

  final double progress;
  final bool isActive;
  final Color outlineColor;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(
      rect.deflate(0.75),
      const Radius.circular(AppRadius.pill),
    );

    final Paint paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    if (isActive) {
      paint.shader = SweepGradient(
        startAngle: 0,
        endAngle: math.pi * 2,
        transform: GradientRotation(progress * math.pi * 2),
        colors: [
          outlineColor.withValues(alpha: 0.25),
          AppColors.orange,
          AppColors.amber,
          AppColors.lime,
          outlineColor.withValues(alpha: 0.25),
        ],
        stops: const [0.0, 0.25, 0.5, 0.75, 1.0],
      ).createShader(rect);
    } else {
      paint.color = outlineColor.withValues(alpha: 0.45);
    }

    canvas.drawRRect(rrect, paint);
  }

  @override
  bool shouldRepaint(covariant _SearchBorderPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.isActive != isActive ||
        oldDelegate.outlineColor != outlineColor;
  }
}
