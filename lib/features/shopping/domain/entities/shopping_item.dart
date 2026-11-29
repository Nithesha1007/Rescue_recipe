import 'package:equatable/equatable.dart';

class ShoppingItem extends Equatable {
  final String id;
  final String name;
  final double? quantity;
  final String? unit;
  final bool isChecked;
  final String? sourceRecipeTitle;
  final DateTime addedAt;

  const ShoppingItem({
    required this.id,
    required this.name,
    this.quantity,
    this.unit,
    this.isChecked = false,
    this.sourceRecipeTitle,
    required this.addedAt,
  });

  ShoppingItem copyWith({
    String? id,
    String? name,
    double? quantity,
    String? unit,
    bool? isChecked,
    String? sourceRecipeTitle,
    DateTime? addedAt,
  }) {
    return ShoppingItem(
      id: id ?? this.id,
      name: name ?? this.name,
      quantity: quantity ?? this.quantity,
      unit: unit ?? this.unit,
      isChecked: isChecked ?? this.isChecked,
      sourceRecipeTitle: sourceRecipeTitle ?? this.sourceRecipeTitle,
      addedAt: addedAt ?? this.addedAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'quantity': quantity,
      'unit': unit,
      'isChecked': isChecked,
      'sourceRecipeTitle': sourceRecipeTitle,
      'addedAt': addedAt.toIso8601String(),
    };
  }

  factory ShoppingItem.fromMap(Map<dynamic, dynamic> map) {
    return ShoppingItem(
      id: map['id'] as String,
      name: map['name'] as String,
      quantity: map['quantity'] != null ? (map['quantity'] as num).toDouble() : null,
      unit: map['unit'] as String?,
      isChecked: map['isChecked'] as bool? ?? false,
      sourceRecipeTitle: map['sourceRecipeTitle'] as String?,
      addedAt: map['addedAt'] != null
          ? DateTime.parse(map['addedAt'] as String)
          : DateTime.now(),
    );
  }

  @override
  List<Object?> get props => [id, name, quantity, unit, isChecked, sourceRecipeTitle, addedAt];
}
