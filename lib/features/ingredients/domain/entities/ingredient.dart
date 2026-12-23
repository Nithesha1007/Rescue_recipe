import 'package:equatable/equatable.dart';
import 'package:flutter/material.dart';

import '../../../../core/domain/expiry_priority.dart';
import '../utils/ingredient_catalog.dart';

enum IngredientStatus {
  active,
  used,
  discarded;

  bool get isActive => this == IngredientStatus.active;
  bool get isUsed => this == IngredientStatus.used;
  bool get isDiscarded => this == IngredientStatus.discarded;
}

enum StorageLocation {
  fridge('Fridge', '❄️', Icons.kitchen),
  freezer('Freezer', '🧊', Icons.ac_unit),
  pantry('Pantry', '🥫', Icons.inventory_2);

  const StorageLocation(this.displayName, this.emoji, this.icon);
  final String displayName;
  final String emoji;
  final IconData icon;
}

class Ingredient extends Equatable {
  const Ingredient({
    required this.id,
    required this.name,
    this.quantity,
    this.unit,
    this.expiryDate,
    required this.addedAt,
    this.status = IngredientStatus.active,
    this.statusChangedAt,
    this.storage = StorageLocation.pantry,
  });

  final String id;
  /// Normalized lowercase for matching; UI formats display name with capitalization.
  final String name;
  final double? quantity;
  final String? unit;
  /// Calendar date only (no time).
  final DateTime? expiryDate;
  final DateTime addedAt;
  final IngredientStatus status;
  final DateTime? statusChangedAt;
  final StorageLocation storage;

  /// Display name capitalized (e.g. "tomato" -> "Tomato").
  String get displayName {
    if (name.isEmpty) return '';
    return name[0].toUpperCase() + name.substring(1);
  }

  /// Formats a numeric [quantity] with a properly pluralized [unit]
  /// (e.g. "1 pc", "2 pcs", "1 cup", "2 cups").
  static String formatQuantity(double quantity, String unit) {
    final formattedQty = (quantity % 1 == 0)
        ? quantity.toInt().toString()
        : quantity.toStringAsFixed(1);
    final trimmed = unit.trim();
    if (trimmed.isEmpty) return formattedQty;

    final lower = trimmed.toLowerCase();
    final isOne = quantity == 1;
    final pluralized = switch (lower) {
      'pc' || 'pcs' => isOne ? 'pc' : 'pcs',
      'cup' || 'cups' => isOne ? 'cup' : 'cups',
      'clove' || 'cloves' => isOne ? 'clove' : 'cloves',
      'slice' || 'slices' => isOne ? 'slice' : 'slices',
      'bunch' || 'bunches' => isOne ? 'bunch' : 'bunches',
      _ => trimmed,
    };
    return '$formattedQty $pluralized';
  }

  /// Formatted quantity label (e.g. "1 pc", "2 pcs", "500 g", or "Quantity not specified").
  /// Always includes a unit when quantity is known.
  String get quantityLabel {
    if (quantity == null) {
      return 'Quantity not specified';
    }
    final resolvedUnit = (unit != null && unit!.trim().isNotEmpty)
        ? unit!.trim()
        : IngredientCatalog.resolveDefaultUnit(name);

    return formatQuantity(quantity!, resolvedUnit);
  }

  /// Calculates expiry priority given an optional [today] date.
  ExpiryPriority priority({DateTime? today}) =>
      ExpiryPriority.fromDate(expiryDate, today: today);

  /// Calculates calendar days remaining given an optional [today] date.
  int? daysLeft({DateTime? today}) =>
      ExpiryPriority.daysLeft(expiryDate, today: today);

  Ingredient copyWith({
    String? id,
    String? name,
    double? Function()? quantity,
    String? Function()? unit,
    DateTime? Function()? expiryDate,
    DateTime? addedAt,
    IngredientStatus? status,
    DateTime? Function()? statusChangedAt,
    StorageLocation? storage,
  }) {
    return Ingredient(
      id: id ?? this.id,
      name: name ?? this.name,
      quantity: quantity != null ? quantity() : this.quantity,
      unit: unit != null ? unit() : this.unit,
      expiryDate: expiryDate != null ? expiryDate() : this.expiryDate,
      addedAt: addedAt ?? this.addedAt,
      status: status ?? this.status,
      statusChangedAt:
          statusChangedAt != null ? statusChangedAt() : this.statusChangedAt,
      storage: storage ?? this.storage,
    );
  }

  @override
  List<Object?> get props => [
        id,
        name,
        quantity,
        unit,
        expiryDate,
        addedAt,
        status,
        statusChangedAt,
        storage,
      ];
}
