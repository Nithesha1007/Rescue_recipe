import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rescue_recipe/core/theme/app_theme.dart';
import 'package:rescue_recipe/features/recipes/presentation/widgets/substitution_sheet.dart';
import 'package:rescue_recipe/features/shopping/domain/entities/shopping_item.dart';
import 'package:rescue_recipe/features/shopping/presentation/cubit/shopping_cubit.dart';

void main() {
  group('ShoppingItem and ShoppingCubit tests', () {
    test('ShoppingItem toMap and fromMap serialization', () {
      final now = DateTime.now();
      final item = ShoppingItem(
        id: 'shop_1',
        name: 'Olive Oil',
        quantity: 1.0,
        unit: 'bottle',
        isChecked: false,
        addedAt: now,
      );

      final map = item.toMap();
      final revived = ShoppingItem.fromMap(map);

      expect(revived.id, equals('shop_1'));
      expect(revived.name, equals('Olive Oil'));
      expect(revived.quantity, equals(1.0));
      expect(revived.isChecked, isFalse);
    });

    test('ShoppingCubit adds and toggles items', () async {
      final cubit = ShoppingCubit();
      expect(cubit.state, isEmpty);

      await cubit.addItem(name: 'Bread', quantity: 2, unit: 'pcs');
      expect(cubit.state.length, equals(1));
      expect(cubit.state.first.name, equals('Bread'));
      expect(cubit.state.first.isChecked, isFalse);

      await cubit.toggleChecked(cubit.state.first.id);
      expect(cubit.state.first.isChecked, isTrue);

      await cubit.removeItem(cubit.state.first.id);
      expect(cubit.state, isEmpty);
    });
  });

  group('SubstitutionSheet tests', () {
    testWidgets('SubstitutionSheet renders common fallback options without crash', (tester) async {
      String? chosen;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: SubstitutionSheet(
              missingIngredient: 'butter',
              recipeTitle: 'Tomato Curry',
              onSelectAlternative: (alt) => chosen = alt,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Swap "butter"'), findsOneWidget);
      expect(find.text('Vegetable Oil / Ghee'), findsOneWidget);

      await tester.tap(find.text('Use this').first);
      expect(chosen, equals('Vegetable Oil / Ghee'));
    });
  });
}
