import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_page_scaffold.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../ingredients/presentation/cubit/inventory_cubit.dart';
import '../../../ingredients/presentation/widgets/add_ingredient_sheet.dart';
import '../cubit/shopping_cubit.dart';
import '../../domain/entities/shopping_item.dart';

class ShoppingListPage extends StatefulWidget {
  const ShoppingListPage({super.key});

  @override
  State<ShoppingListPage> createState() => _ShoppingListPageState();
}

class _ShoppingListPageState extends State<ShoppingListPage> {
  final TextEditingController _itemController = TextEditingController();

  void _showAddDialog() {
    showDialog<void>(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        title: const Text('Add Shopping Item'),
        content: TextField(
          controller: _itemController,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Item Name',
            hintText: 'e.g. Olive oil, Tomatoes',
          ),
          onSubmitted: (_) {
            _addItemAndClose(dlgCtx);
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dlgCtx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => _addItemAndClose(dlgCtx),
            child: const Text('Add'),
          ),
        ],
      ),
    );
  }

  void _addItemAndClose(BuildContext dialogCtx) {
    final text = _itemController.text.trim();
    if (text.isNotEmpty) {
      context.read<ShoppingCubit>().addItem(name: text);
      _itemController.clear();
      Navigator.pop(dialogCtx);
    }
  }

  void _movePurchasedToKitchen(List<ShoppingItem> purchased) {
    if (purchased.isEmpty) return;

    for (final p in purchased) {
      AddIngredientSheet.show(
        context,
        onAdd: (ingredient, addAnother) async {
          await context.read<InventoryCubit>().add(ingredient);
          if (mounted) {
            context.read<ShoppingCubit>().removeItem(p.id);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Added ${ingredient.displayName} to kitchen!')),
            );
          }
        },
      );
      break; // Open one at a time for the user to review shelf-life & storage
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;

    return BlocBuilder<ShoppingCubit, List<ShoppingItem>>(
      builder: (context, items) {
        final purchased = items.where((i) => i.isChecked).toList();

        return AppPageScaffold(
          title: 'Shopping List',
          subtitle: 'Keep track of missing ingredients and groceries',
          scrollable: false,
          actions: [
            if (items.isNotEmpty)
              IconButton(
                icon: const Icon(Icons.share_rounded),
                tooltip: 'Share Grocery List',
                onPressed: () => context.read<ShoppingCubit>().shareAsText(),
              ),
          ],
          body: items.isEmpty
              ? EmptyState(
                  icon: Icons.shopping_basket_outlined,
                  title: 'Shopping list is empty',
                  message: 'Add missing ingredients from recipes or tap Add Item below.',
                  actionLabel: 'Add Item',
                  onAction: _showAddDialog,
                )
              : Column(
                  children: [
                    if (purchased.isNotEmpty) ...[
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.xs),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              '${purchased.length} marked purchased',
                              style: text.bodySmall?.copyWith(color: AppColors.low, fontWeight: FontWeight.bold),
                            ),
                            TextButton.icon(
                              icon: const Icon(Icons.move_to_inbox_rounded, size: 18),
                              label: const Text('Move to Kitchen'),
                              onPressed: () => _movePurchasedToKitchen(purchased),
                            ),
                          ],
                        ),
                      ),
                    ],
                    Expanded(
                      child: ListView.separated(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        itemCount: items.length,
                        separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.xs),
                        itemBuilder: (ctx, idx) {
                          final item = items[idx];
                          return AppCard(
                            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
                            child: ListTile(
                              leading: Checkbox(
                                value: item.isChecked,
                                activeColor: AppColors.orange,
                                onChanged: (_) {
                                  context.read<ShoppingCubit>().toggleChecked(item.id);
                                },
                              ),
                              title: Text(
                                item.name,
                                style: text.bodyLarge?.copyWith(
                                  decoration: item.isChecked ? TextDecoration.lineThrough : null,
                                  color: item.isChecked ? theme.colorScheme.onSurfaceVariant : null,
                                ),
                              ),
                              subtitle: item.sourceRecipeTitle != null
                                  ? Text(
                                      'For recipe: ${item.sourceRecipeTitle}',
                                      style: text.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                                    )
                                  : null,
                              trailing: IconButton(
                                icon: const Icon(Icons.delete_outline, size: 20),
                                onPressed: () {
                                  context.read<ShoppingCubit>().removeItem(item.id);
                                },
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: AppButton(
                        label: 'Add Item',
                        icon: Icons.add_rounded,
                        onPressed: _showAddDialog,
                      ),
                    ),
                  ],
                ),
        );
      },
    );
  }
}
