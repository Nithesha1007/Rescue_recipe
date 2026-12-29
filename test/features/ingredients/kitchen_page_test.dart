import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rescue_recipe/core/theme/app_theme.dart';
import 'package:rescue_recipe/features/ingredients/domain/entities/ingredient.dart';
import 'package:rescue_recipe/features/ingredients/domain/usecases/add_ingredient.dart';
import 'package:rescue_recipe/features/ingredients/domain/usecases/add_ingredients.dart';
import 'package:rescue_recipe/features/ingredients/domain/usecases/delete_ingredient.dart';
import 'package:rescue_recipe/features/ingredients/domain/usecases/get_active_ingredients.dart';
import 'package:rescue_recipe/features/ingredients/domain/usecases/mark_ingredient_discarded.dart';
import 'package:rescue_recipe/features/ingredients/domain/usecases/mark_ingredient_used.dart';
import 'package:rescue_recipe/features/ingredients/domain/usecases/update_ingredient.dart';
import 'package:rescue_recipe/features/ingredients/presentation/cubit/inventory_cubit.dart';
import 'package:rescue_recipe/features/ingredients/presentation/pages/kitchen_page.dart';

import 'inventory_cubit_test.dart';

void main() {
  late FakeIngredientRepository fakeRepo;
  late InventoryCubit inventoryCubit;

  setUp(() {
    fakeRepo = FakeIngredientRepository();
    inventoryCubit = InventoryCubit(
      getActiveIngredients: GetActiveIngredients(fakeRepo),
      addIngredient: AddIngredient(fakeRepo),
      addIngredients: AddIngredients(fakeRepo),
      updateIngredient: UpdateIngredient(fakeRepo),
      deleteIngredient: DeleteIngredient(fakeRepo),
      markIngredientUsed: MarkIngredientUsed(fakeRepo),
      markIngredientDiscarded: MarkIngredientDiscarded(fakeRepo),
    );
  });

  tearDown(() {
    inventoryCubit.close();
  });

  Widget buildKitchenApp({ThemeData? theme}) {
    return BlocProvider<InventoryCubit>.value(
      value: inventoryCubit,
      child: MaterialApp(
        theme: theme ?? AppTheme.light(),
        home: const KitchenPage(),
      ),
    );
  }

  testWidgets('KitchenPage displays empty state when no ingredients',
      (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await tester.pumpWidget(buildKitchenApp());
    await tester.pumpAndSettle();

    expect(find.text('Your kitchen is empty'), findsOneWidget);
    expect(find.text('Add first ingredient'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'KitchenPage does not overflow at 320dp width with text scale 1.5 in loaded state',
      (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    final now = DateTime.now();
    await fakeRepo.addIngredient(
      Ingredient(
        id: '1',
        name: 'tomato',
        quantity: 3,
        unit: 'pieces',
        expiryDate: now.add(const Duration(days: 1)),
        addedAt: now,
      ),
    );
    await fakeRepo.addIngredient(
      Ingredient(
        id: '2',
        name: 'spinach leaves from the garden',
        quantity: 200,
        unit: 'grams',
        expiryDate: now,
        addedAt: now,
      ),
    );

    await tester.pumpWidget(buildKitchenApp());
    await tester.pumpAndSettle();

    expect(find.text('Tomato'), findsOneWidget);
    expect(find.text('Spinach leaves from the garden'), findsOneWidget);

    // Verify filter button opens bottom sheet with disclaimer
    final filterBtn = find.byIcon(Icons.tune_rounded);
    expect(filterBtn, findsOneWidget);
    await tester.tap(filterBtn);
    await tester.pumpAndSettle();

    expect(find.text('Dates are estimates. Check before use.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'Search field uses single Material with StadiumBorder and no extra background rectangle',
      (tester) async {
    final now = DateTime.now();
    await fakeRepo.addIngredient(
      Ingredient(
        id: '1',
        name: 'tomato',
        quantity: 1,
        unit: 'pcs',
        addedAt: now,
      ),
    );

    await tester.pumpWidget(buildKitchenApp());
    await tester.pumpAndSettle();

    // Verify search field exists
    final searchField = find.byType(TextField);
    expect(searchField, findsOneWidget);

    // Verify parent of search TextField is Material with StadiumBorder
    final materialFinder = find.ancestor(
      of: searchField,
      matching: find.byWidgetPredicate(
        (w) => w is Material && w.shape is StadiumBorder,
      ),
    );
    expect(materialFinder, findsOneWidget);
  });

  testWidgets(
      'Combines zone, category, and search filters correctly',
      (tester) async {
    final now = DateTime.now();
    await fakeRepo.addIngredient(
      Ingredient(
        id: '1',
        name: 'tomato',
        quantity: 3,
        unit: 'pieces',
        storage: StorageLocation.fridge,
        expiryDate: now.add(const Duration(days: 2)),
        addedAt: now,
      ),
    );
    await fakeRepo.addIngredient(
      Ingredient(
        id: '2',
        name: 'apple',
        quantity: 4,
        unit: 'pieces',
        storage: StorageLocation.pantry,
        expiryDate: now.add(const Duration(days: 4)),
        addedAt: now,
      ),
    );

    await tester.pumpWidget(buildKitchenApp());
    await tester.pumpAndSettle();

    expect(find.text('Tomato'), findsOneWidget);
    expect(find.text('Apple'), findsOneWidget);

    // Filter by Pantry zone chip
    await tester.tap(find.text('Pantry (1)'));
    await tester.pumpAndSettle();

    expect(find.text('Apple'), findsOneWidget);
    expect(find.text('Tomato'), findsNothing);

    // Search for non-existent item
    await tester.enterText(find.byType(TextField), 'banana');
    await tester.pumpAndSettle();

    expect(find.text('No ingredients match current filters.'), findsOneWidget);
  });

  testWidgets('Renders KitchenPage in dark mode without throwing', (tester) async {
    await tester.pumpWidget(buildKitchenApp(theme: AppTheme.dark()));
    await tester.pumpAndSettle();

    expect(find.text('My Kitchen'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Grid view layout and Expiry timeline tab tests', (tester) async {
    final now = DateTime.now();
    await fakeRepo.addIngredient(
      Ingredient(
        id: '1',
        name: 'tomato',
        quantity: 3,
        unit: 'pieces',
        storage: StorageLocation.fridge,
        expiryDate: now.add(const Duration(days: 1)),
        addedAt: now,
      ),
    );
    await fakeRepo.addIngredient(
      Ingredient(
        id: '2',
        name: 'salt',
        storage: StorageLocation.pantry,
        addedAt: now,
      ),
    );

    await tester.pumpWidget(buildKitchenApp());
    await tester.pumpAndSettle();

    // Toggle grid view
    await tester.tap(find.byTooltip('Grid view'));
    await tester.pumpAndSettle();

    expect(find.byType(GridView), findsOneWidget);

    // Switch to Expiry view
    await tester.tap(find.text('Expiry'));
    await tester.pumpAndSettle();

    expect(find.text('Use-first list (jump to Rescue Plan)'), findsOneWidget);
    expect(find.text('Tomorrow (1) • Needs cooking tomorrow'), findsOneWidget);
    expect(find.text('No date (1) • Shelf life unspecified'), findsOneWidget);
    expect(find.text('Add date'), findsOneWidget);
  });

  testWidgets(
      'Phase 3: No-date items show Add expiry dates prompt, one Add date chip, and Search kitchen items hint',
      (tester) async {
    tester.view.physicalSize = const Size(360, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final now = DateTime.now();
    await fakeRepo.addIngredient(
      Ingredient(
        id: '1',
        name: 'carrot',
        quantity: 2,
        unit: 'pcs',
        storage: StorageLocation.fridge,
        addedAt: now,
      ),
    );

    await tester.pumpWidget(buildKitchenApp());
    await tester.pumpAndSettle();

    expect(find.text('1 item has no expiry date'), findsOneWidget);
    expect(find.text('Add expiry dates to see what to use first'), findsNothing);
    expect(find.text('All items are in healthy freshness windows'), findsNothing);
    expect(find.text('Add date'), findsOneWidget);
    expect(find.text('No date'), findsNothing);
    expect(find.text('Search kitchen items'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('W4: status wording for 3+ days and 2 items needing action today',
      (tester) async {
    tester.view.physicalSize = const Size(360, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    await fakeRepo.addIngredient(
      Ingredient(
        id: '1',
        name: 'carrot',
        quantity: 2,
        unit: 'pcs',
        storage: StorageLocation.fridge,
        expiryDate: today.add(const Duration(days: 5)),
        addedAt: today,
      ),
    );

    await tester.pumpWidget(buildKitchenApp());
    await tester.pumpAndSettle();

    expect(find.text('Nothing expires in the next 3 days'), findsOneWidget);
    expect(find.textContaining('freshness'), findsNothing);
    expect(find.textContaining('healthy'), findsNothing);

    await fakeRepo.addIngredient(
      Ingredient(
        id: '2',
        name: 'tomato',
        quantity: 1,
        unit: 'pcs',
        storage: StorageLocation.fridge,
        expiryDate: today,
        addedAt: today,
      ),
    );
    await fakeRepo.addIngredient(
      Ingredient(
        id: '3',
        name: 'spinach',
        quantity: 1,
        unit: 'bunch',
        storage: StorageLocation.fridge,
        expiryDate: today,
        addedAt: today,
      ),
    );

    await inventoryCubit.loadIngredients();
    await tester.pumpAndSettle();

    expect(find.text('2 items need action today'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('W4: all 4 zone pills visible without overflow at 320dp and 2.0 scale',
      (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    final now = DateTime.now();
    await fakeRepo.addIngredient(
      Ingredient(
        id: '1',
        name: 'milk',
        quantity: 1,
        unit: 'l',
        storage: StorageLocation.fridge,
        addedAt: now,
      ),
    );
    await fakeRepo.addIngredient(
      Ingredient(
        id: '2',
        name: 'peas',
        quantity: 1,
        unit: 'pack',
        storage: StorageLocation.freezer,
        addedAt: now,
      ),
    );
    await fakeRepo.addIngredient(
      Ingredient(
        id: '3',
        name: 'rice',
        quantity: 1,
        unit: 'kg',
        storage: StorageLocation.pantry,
        addedAt: now,
      ),
    );

    await tester.pumpWidget(buildKitchenApp());
    await tester.pumpAndSettle();

    expect(find.text('All (3)'), findsOneWidget);
    expect(find.text('Fridge (1)'), findsOneWidget);
    expect(find.text('Freezer (1)'), findsOneWidget);
    expect(find.text('Pantry (1)'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('W4: bulk date sheet sets expiry dates for no-date items',
      (tester) async {
    tester.view.physicalSize = const Size(360, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    await fakeRepo.addIngredient(
      Ingredient(
        id: '1',
        name: 'onion',
        quantity: 3,
        unit: 'pcs',
        storage: StorageLocation.pantry,
        addedAt: today,
      ),
    );

    await tester.pumpWidget(buildKitchenApp());
    await tester.pumpAndSettle();

    expect(find.text('1 item has no expiry date'), findsOneWidget);
    await tester.tap(find.text('Set dates'));
    await tester.pumpAndSettle();

    expect(find.text('Set expiry dates'), findsOneWidget);
    await tester.tap(find.text('Tomorrow'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Apply (1)'));
    await tester.pumpAndSettle();

    final updated = await fakeRepo.getActiveIngredients();
    expect(
      updated.getOrElse((_) => []).first.expiryDate,
      today.add(const Duration(days: 1)),
    );
    expect(find.text('1 item has no expiry date'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
