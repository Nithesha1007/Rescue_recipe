import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hive/hive.dart';
import 'package:share_plus/share_plus.dart';

import '../../domain/entities/shopping_item.dart';

class ShoppingCubit extends Cubit<List<ShoppingItem>> {
  ShoppingCubit({Box<dynamic>? box})
      : _box = box,
        super(const []) {
    loadItems();
  }

  final Box<dynamic>? _box;
  static const String boxName = 'shopping_list_box';

  Future<void> loadItems() async {
    if (_box != null) {
      final items = _box.values
          .whereType<Map<dynamic, dynamic>>()
          .map((m) => ShoppingItem.fromMap(m))
          .toList();
      emit(items);
    } else if (Hive.isBoxOpen(boxName)) {
      try {
        final openedBox = Hive.box<dynamic>(boxName);
        final items = openedBox.values
            .whereType<Map<dynamic, dynamic>>()
            .map((m) => ShoppingItem.fromMap(m))
            .toList();
        if (state.isEmpty) {
          emit(items);
        }
      } catch (_) {
        // Keep current in-memory items if Hive is unavailable
      }
    }
  }

  Future<void> addItem({
    required String name,
    double? quantity,
    String? unit,
    String? sourceRecipeTitle,
  }) async {
    final newItem = ShoppingItem(
      id: 'shop_${DateTime.now().millisecondsSinceEpoch}_${name.hashCode}',
      name: name,
      quantity: quantity,
      unit: unit,
      sourceRecipeTitle: sourceRecipeTitle,
      addedAt: DateTime.now(),
    );

    final updated = [...state, newItem];
    emit(updated);
    await _saveToDisk(updated);
  }

  Future<void> toggleChecked(String id) async {
    final updated = state.map((item) {
      if (item.id == id) {
        return item.copyWith(isChecked: !item.isChecked);
      }
      return item;
    }).toList();
    emit(updated);
    await _saveToDisk(updated);
  }

  Future<void> removeItem(String id) async {
    final updated = state.where((item) => item.id != id).toList();
    emit(updated);
    await _saveToDisk(updated);
  }

  Future<void> clearPurchased() async {
    final updated = state.where((item) => !item.isChecked).toList();
    emit(updated);
    await _saveToDisk(updated);
  }

  Future<void> shareAsText() async {
    if (state.isEmpty) return;

    final buffer = StringBuffer('🛒 RescueRecipe Shopping List:\n\n');
    for (final item in state) {
      final check = item.isChecked ? '✓ ' : '□ ';
      final qty = item.quantity != null ? '${item.quantity} ${item.unit ?? ""} ' : '';
      buffer.writeln('$check$qty${item.name}');
    }

    await SharePlus.instance.share(ShareParams(
      text: buffer.toString(),
      subject: 'My Grocery List',
    ));
  }

  Future<void> _saveToDisk(List<ShoppingItem> items) async {
    try {
      final box = _box ?? (Hive.isBoxOpen(boxName) ? Hive.box<dynamic>(boxName) : null);
      if (box == null) return;
      await box.clear();
      for (final item in items) {
        await box.put(item.id, item.toMap());
      }
    } catch (_) {}
  }
}
