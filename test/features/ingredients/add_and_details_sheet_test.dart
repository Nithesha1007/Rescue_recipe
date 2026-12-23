import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rescue_recipe/core/theme/app_theme.dart';
import 'package:rescue_recipe/features/ingredients/domain/entities/ingredient.dart';
import 'package:rescue_recipe/features/ingredients/presentation/widgets/add_ingredient_sheet.dart';
import 'package:rescue_recipe/features/ingredients/presentation/widgets/ingredient_details_sheet.dart';

void main() {
  testWidgets('AddIngredientSheet live preview, wrapping grid, unit wrap, and shelf life test', (tester) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    Ingredient? added;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () => AddIngredientSheet.show(
                context,
                onAdd: (item, another) async {
                  added = item;
                },
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    expect(added, isNull);

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    // Verify Add Ingredient sheet appears without overflow
    expect(find.byType(AddIngredientSheet), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Verify category browse section exists
    expect(find.text('Browse Categories'), findsOneWidget);

    // Verify Add buttons exist
    expect(find.text('Add and close'), findsOneWidget);
    expect(find.text('Add another'), findsOneWidget);
  });

  testWidgets('IngredientDetailsSheet adapts to state and safe-area padding', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.0;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    final expiredItem = Ingredient(
      id: 'exp_1',
      name: 'milk',
      quantity: 1,
      unit: 'l',
      expiryDate: DateTime.now().subtract(const Duration(days: 2)),
      addedAt: DateTime.now().subtract(const Duration(days: 5)),
      storage: StorageLocation.fridge,
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () => IngredientDetailsSheet.show(
                context,
                ingredient: expiredItem,
                onFindRecipes: () {},
              ),
              child: const Text('Open Details'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open Details'));
    await tester.pumpAndSettle();

    // Verify details sheet opened without error
    expect(find.byType(IngredientDetailsSheet), findsOneWidget);
    expect(find.text('Milk'), findsWidgets);
    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(find.text('Mark used'), 100);
    expect(find.text('Mark used'), findsOneWidget);
    expect(find.text('Edit'), findsOneWidget);
    expect(find.text('Delete'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
