import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rescue_recipe/core/theme/app_theme.dart';
import 'package:rescue_recipe/features/ingredients/domain/entities/ingredient.dart';
import 'package:rescue_recipe/features/ingredients/domain/utils/ingredient_media_resolver.dart';
import 'package:rescue_recipe/features/ingredients/domain/usecases/add_ingredient.dart';
import 'package:rescue_recipe/features/ingredients/domain/usecases/add_ingredients.dart';
import 'package:rescue_recipe/features/ingredients/domain/usecases/delete_ingredient.dart';
import 'package:rescue_recipe/features/ingredients/domain/usecases/get_active_ingredients.dart';
import 'package:rescue_recipe/features/ingredients/domain/usecases/mark_ingredient_discarded.dart';
import 'package:rescue_recipe/features/ingredients/domain/usecases/mark_ingredient_used.dart';
import 'package:rescue_recipe/features/ingredients/domain/usecases/update_ingredient.dart';
import 'package:rescue_recipe/features/ingredients/presentation/cubit/inventory_cubit.dart';
import 'package:rescue_recipe/features/ingredients/presentation/widgets/add_ingredient_sheet.dart';
import 'package:rescue_recipe/features/ingredients/presentation/widgets/ingredient_details_sheet.dart';
import 'package:rescue_recipe/features/ingredients/presentation/widgets/ingredient_visual.dart';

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

  Widget buildTestHost(Widget child, {ThemeData? theme}) {
    return BlocProvider<InventoryCubit>.value(
      value: inventoryCubit,
      child: MaterialApp(
        theme: theme ?? AppTheme.light(),
        home: Scaffold(body: Stack(children: [child])),
      ),
    );
  }

  group('AddIngredientSheet Redesign Tests', () {
    testWidgets('Renders AddIngredientSheet without overflow at 320dp width & 2.0 text scale',
        (tester) async {
      tester.view.physicalSize = const Size(320, 700);
      tester.view.devicePixelRatio = 1.0;
      tester.platformDispatcher.textScaleFactorTestValue = 2.0;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      await tester.pumpWidget(
        buildTestHost(
          AddIngredientSheet(onAdd: (_, __) async {}),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Add Ingredient'), findsOneWidget);
      expect(find.text('Vegetables'), findsOneWidget);
      expect(find.text('Quantity'), findsNothing);
      expect(find.text('Storage Location'), findsNothing);

      // Select Tomato from the 3-column grid
      await tester.tap(find.text('Tomato'));
      await tester.pumpAndSettle();

      final listFinder = find.byKey(const Key('add_ingredient_form_scroll'));
      final scrollCtrl = tester.widget<ListView>(listFinder).controller!;
      await tester.scrollUntilVisible(
        find.text('Quantity'),
        100,
        scrollable: find.descendant(of: listFinder, matching: find.byType(Scrollable)).first,
      );
      expect(find.text('Quantity'), findsOneWidget);
      scrollCtrl.jumpTo(scrollCtrl.position.maxScrollExtent);
      await tester.pumpAndSettle();
      expect(find.text('Storage Location'), findsOneWidget);
      expect(find.text('Add and close'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Live preview card updates canonical name, smart unit, and shelf life advice',
        (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        buildTestHost(
          AddIngredientSheet(onAdd: (_, __) async {}),
        ),
      );
      await tester.pumpAndSettle();

      // Enter 'tomato'
      final nameField = find.byType(TextField);
      await tester.enterText(nameField, 'tomato');
      await tester.pumpAndSettle();

      // Canonical name in preview card (and capitalised grid tile)
      expect(find.text('Tomato'), findsWidgets);

      // Shelf life advisory is present and marked approximate
      final scrollCtrl = tester.widget<ListView>(find.byKey(const Key('add_ingredient_form_scroll'))).controller!;
      scrollCtrl.jumpTo(scrollCtrl.position.maxScrollExtent);
      await tester.pumpAndSettle();
      expect(find.textContaining('Typical shelf life'), findsOneWidget);

      // Tap shelf life advisory to apply
      await tester.tap(find.textContaining('Typical shelf life'));
      await tester.pumpAndSettle();

      // Now date should be set
      final now = DateTime.now().add(const Duration(days: 5));
      expect(find.text('${now.day}/${now.month}'), findsOneWidget);
      expect(find.text('Clear'), findsOneWidget);
    });

    testWidgets('Suggests "Did you mean Broccoli?" for near misses', (tester) async {
      await tester.pumpWidget(
        buildTestHost(
          AddIngredientSheet(onAdd: (_, __) async {}),
        ),
      );
      await tester.pumpAndSettle();

      final nameField = find.byType(TextField);
      await tester.enterText(nameField, 'brocoli');
      await tester.pumpAndSettle();

      expect(find.text('Did you mean broccoli?'), findsOneWidget);

      await tester.tap(find.text('Did you mean broccoli?'));
      await tester.pumpAndSettle();

      expect(find.text('Broccoli'), findsWidgets);
    });

    testWidgets('Vegetables grid shows Bell pepper once (no duplicate Capsicum) and capitalised labels',
        (tester) async {
      await tester.pumpWidget(
        buildTestHost(
          AddIngredientSheet(onAdd: (_, __) async {}),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Bell Pepper'), findsOneWidget);
      expect(find.text('Capsicum'), findsNothing);
      expect(find.text('Spinach'), findsOneWidget);
      expect(find.text('Cabbage'), findsOneWidget);
      expect(find.text('Beetroot'), findsOneWidget);
      expect(find.text('Cauliflower'), findsOneWidget);
      expect(find.text('Radish'), findsOneWidget);
    });

    test('IngredientVisual maps all catalog items to assets/ingredients/*.png', () {
      final paths = IngredientVisual.requiredAssetPaths;
      expect(paths, contains('assets/ingredients/cabbage.png'));
      expect(paths, contains('assets/ingredients/cauliflower.png'));
      expect(paths, contains('assets/ingredients/beetroot.png'));
      expect(paths, contains('assets/ingredients/radish.png'));
      expect(paths, contains('assets/ingredients/spinach.png'));
      expect(paths, contains('assets/ingredients/apple.png'));
      expect(IngredientVisual.assetPathFor('Bell Pepper'), 'assets/ingredients/bell_pepper.png');
    });

    testWidgets('IngredientVisual falls back to neutral food icon with no container or letter',
        (tester) async {
      await tester.pumpWidget(
        buildTestHost(
          const Center(
            child: IngredientVisual(name: 'unknown_herb_xyz', size: 48),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('🧺'), findsOneWidget);
      expect(find.byIcon(Icons.restaurant_rounded), findsNothing);
      expect(find.text('U'), findsNothing);
      expect(find.byType(Container), findsNothing);
    });

    testWidgets('Storage location tiles can be toggled', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        buildTestHost(
          AddIngredientSheet(onAdd: (_, __) async {}),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Tomato'));
      await tester.pumpAndSettle();

      final scrollCtrl = tester.widget<ListView>(find.byKey(const Key('add_ingredient_form_scroll'))).controller!;
      scrollCtrl.jumpTo(scrollCtrl.position.maxScrollExtent);
      await tester.pumpAndSettle();
      // Tap Fridge
      await tester.tap(find.text('Fridge'));
      await tester.pumpAndSettle();

      // Tap Freezer
      await tester.tap(find.text('Freezer'));
      await tester.pumpAndSettle();

      // Tap Pantry
      await tester.tap(find.text('Pantry'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });
  });

  group('IngredientDetailsSheet Redesign Tests', () {
    testWidgets('Expired ingredient displays warning banner and Discard action first',
        (tester) async {
      tester.view.physicalSize = const Size(320, 700);
      tester.view.devicePixelRatio = 1.0;
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      final expired = Ingredient(
        id: 'ing_exp',
        name: 'milk',
        quantity: 1,
        unit: 'l',
        expiryDate: DateTime.now().subtract(const Duration(days: 2)),
        addedAt: DateTime.now().subtract(const Duration(days: 5)),
        storage: StorageLocation.fridge,
      );

      await tester.pumpWidget(
        buildTestHost(
          IngredientDetailsSheet(
            ingredient: expired,
            onFindRecipes: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Expired 2d ago'), findsWidgets);
      await tester.scrollUntilVisible(find.text('Past its date. Check before use or discard.'), 100);
      expect(find.text('Past its date. Check before use or discard.'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Find recipes'), 100);
      expect(find.text('Find recipes'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Critical ingredient displays "Use soon" context banner', (tester) async {
      final critical = Ingredient(
        id: 'ing_crit',
        name: 'spinach',
        quantity: 200,
        unit: 'g',
        expiryDate: DateTime.now(),
        addedAt: DateTime.now().subtract(const Duration(days: 2)),
        storage: StorageLocation.fridge,
      );

      await tester.pumpWidget(
        buildTestHost(
          IngredientDetailsSheet(
            ingredient: critical,
            onFindRecipes: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Use soon'), findsOneWidget);
      expect(find.text('Today'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Ingredient without expiry displays "Start tracking this item" banner with quick expiry chips',
        (tester) async {
      final noDate = Ingredient(
        id: 'ing_nodate',
        name: 'rice',
        quantity: 1,
        unit: 'kg',
        expiryDate: null,
        addedAt: DateTime.now(),
        storage: StorageLocation.pantry,
      );

      await tester.pumpWidget(
        buildTestHost(
          IngredientDetailsSheet(
            ingredient: noDate,
            onFindRecipes: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Set expiry'), findsOneWidget);
      expect(find.text('Today'), findsOneWidget);
      expect(find.text('Tomorrow'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Quick Stock Use stepper deducts partial quantity', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final item = Ingredient(
        id: 'ing_qty',
        name: 'tomato',
        quantity: 4,
        unit: 'pcs',
        expiryDate: DateTime.now().add(const Duration(days: 3)),
        addedAt: DateTime.now(),
        storage: StorageLocation.pantry,
      );
      await fakeRepo.addIngredient(item);

      await tester.pumpWidget(
        buildTestHost(
          IngredientDetailsSheet(
            ingredient: item,
            onFindRecipes: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.drag(find.byKey(const Key('ingredient_details_scroll')), const Offset(0, -300));
      await tester.pumpAndSettle();
      expect(find.text('Use 1 of 4 pcs'), findsOneWidget);

      // Increase used amount to 1.5
      await tester.tap(find.byIcon(Icons.add_circle_outline));
      await tester.pumpAndSettle();

      expect(find.text('Use 1.5 of 4 pcs'), findsOneWidget);

      // Tap Update
      await tester.tap(find.text('Update'));
      await tester.pumpAndSettle();

      expect(find.text('Use 1 of 2.5 pcs'), findsOneWidget);
    });

    testWidgets('Renders properly in dark mode without throwing exceptions', (tester) async {
      final item = Ingredient(
        id: 'ing_dark',
        name: 'apple',
        quantity: 2,
        unit: 'pcs',
        expiryDate: DateTime.now().add(const Duration(days: 7)),
        addedAt: DateTime.now(),
        storage: StorageLocation.fridge,
      );

      await tester.pumpWidget(
        buildTestHost(
          IngredientDetailsSheet(
            ingredient: item,
            onFindRecipes: () {},
          ),
          theme: AppTheme.dark(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Apple'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    test('IngredientMediaResolver.slugFor maps camelCase, snake_case, and aliases', () {
      expect(IngredientMediaResolver.slugFor('toorDal'), 'toor_dal');
      expect(IngredientMediaResolver.slugFor('toor_dal'), 'toor_dal');
      expect(IngredientMediaResolver.slugFor('toor dal'), 'toor_dal');
      expect(IngredientMediaResolver.slugFor('cookingOil'), 'cooking_oil');
      expect(IngredientMediaResolver.slugFor('oil'), 'cooking_oil');
      expect(IngredientMediaResolver.slugFor('dryFish'), 'dry_fish');
      expect(IngredientMediaResolver.slugFor('chickenLiver'), 'chicken_liver');
      expect(IngredientMediaResolver.slugFor('freshCream'), 'fresh_cream');
      expect(IngredientMediaResolver.slugFor('mustardSeeds'), 'mustard_seeds');
    });

    testWidgets('No overflow at 360dp with large text scale across en, ta, and hi', (tester) async {
      final noDate = Ingredient(
        id: 'ing_360_nodate',
        name: 'toor dal',
        quantity: 500,
        unit: 'g',
        addedAt: DateTime(2026, 12, 29),
        storage: StorageLocation.pantry,
      );

      for (final code in ['en', 'ta', 'hi']) {
        tester.view.physicalSize = const Size(360, 760);
        tester.view.devicePixelRatio = 1.0;
        tester.platformDispatcher.textScaleFactorTestValue = 2.0;

        await tester.pumpWidget(
          buildTestHost(
            IngredientDetailsSheet(
              ingredient: noDate,
              onFindRecipes: () {},
            ),
            theme: AppTheme.light(locale: Locale(code)),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Find recipes'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('Quantity'),
          150,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(find.text('Quantity'), findsOneWidget);
        expect(find.text('Storage'), findsOneWidget);
        expect(find.text('Added on'), findsOneWidget);
        expect(tester.takeException(), isNull, reason: 'Overflow for locale=$code');
      }

      tester.view.reset();
      tester.platformDispatcher.clearTextScaleFactorTestValue();
    });
  });
}
