import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rescue_recipe/core/domain/ingredient_emoji.dart';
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
import 'package:rescue_recipe/features/ingredients/presentation/widgets/ingredient_details_sheet.dart';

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

  tearDown(() => inventoryCubit.close());

  Widget wrap(Widget child, {ThemeData? theme}) {
    return BlocProvider<InventoryCubit>.value(
      value: inventoryCubit,
      child: MaterialApp(
        theme: theme ?? AppTheme.light(),
        home: Scaffold(body: child),
      ),
    );
  }

  group('T2 Ingredient Details Sheet, Pluralization, and Emoji Coverage', () {
    test('Quantity pluralization formats 1 pc vs 2 pcs and 1 cup vs 2 cups', () {
      expect(Ingredient.formatQuantity(1, 'pcs'), '1 pc');
      expect(Ingredient.formatQuantity(2, 'pcs'), '2 pcs');
      expect(Ingredient.formatQuantity(1.5, 'pcs'), '1.5 pcs');
      expect(Ingredient.formatQuantity(1, 'cup'), '1 cup');
      expect(Ingredient.formatQuantity(2, 'cup'), '2 cups');

      final oneBeet = Ingredient(
        id: 'b1',
        name: 'beetroot',
        quantity: 1,
        unit: 'pcs',
        addedAt: DateTime.now(),
      );
      expect(oneBeet.quantityLabel, '1 pc');
    });

    test('Emoji coverage: beetroot and radish use neutral fallback, not wood/chopsticks/broccoli', () {
      expect(IngredientEmoji.forIngredient('beetroot'), IngredientEmoji.fallback);
      expect(IngredientEmoji.forIngredient('beetroot'), isNot('🪵'));
      expect(IngredientEmoji.forIngredient('beetroot'), isNot('🥦'));
      expect(IngredientEmoji.forIngredient('radish'), IngredientEmoji.fallback);
      expect(IngredientEmoji.forIngredient('radish'), isNot('🥢'));
      expect(IngredientEmoji.forIngredient('tomato'), '🍅');
      expect(IngredientEmoji.forIngredient('milk'), '🥛');
    });

    testWidgets('Beetroot shows single status badge, no broccoli emoji, and 1 pc', (tester) async {
      final beetroot = Ingredient(
        id: 'beet_1',
        name: 'beetroot',
        quantity: 1,
        unit: 'pcs',
        expiryDate: null,
        addedAt: DateTime.now(),
        storage: StorageLocation.fridge,
      );
      await fakeRepo.addIngredient(beetroot);

      await tester.pumpWidget(
        wrap(
          IngredientDetailsSheet(
            ingredient: beetroot,
            onFindRecipes: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Exactly one status badge ('No date')
      expect(find.text('No date'), findsOneWidget);
      // No broccoli emoji next to Vegetables
      expect(find.textContaining('🥦'), findsNothing);
      expect(find.text('Vegetables • Fridge'), findsOneWidget);
      // Pluralization in facts grid
      final mainScroll = find.descendant(
        of: find.byKey(const Key('ingredient_details_scroll')),
        matching: find.byType(Scrollable),
      ).first;
      await tester.scrollUntilVisible(find.text('1 pc'), 100, scrollable: mainScroll);
      expect(find.text('1 pc'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Banners adapt for Medium/Low and Delete uses Undo snackbar', (tester) async {
      final freshEnough = Ingredient(
        id: 'car_1',
        name: 'carrot',
        quantity: 3,
        unit: 'pcs',
        expiryDate: DateTime.now().add(const Duration(days: 6)),
        addedAt: DateTime.now(),
        storage: StorageLocation.fridge,
      );
      await fakeRepo.addIngredient(freshEnough);

      await tester.pumpWidget(
        wrap(
          Builder(
            builder: (context) => ElevatedButton(
              onPressed: () => IngredientDetailsSheet.show(
                context,
                ingredient: freshEnough,
                onFindRecipes: () {},
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      expect(find.text('Plan it'), findsOneWidget);

      final mainScroll = find.descendant(
        of: find.byKey(const Key('ingredient_details_scroll')),
        matching: find.byType(Scrollable),
      ).first;
      await tester.scrollUntilVisible(find.text('Delete'), 150, scrollable: mainScroll);
      await tester.ensureVisible(find.text('Delete'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();

      expect(find.text('Deleted Carrot'), findsOneWidget);
      expect(find.text('Undo'), findsOneWidget);
    });

    testWidgets('Renders without overflow at 320dp, textScale 1.2, dark theme', (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      tester.platformDispatcher.textScaleFactorTestValue = 1.2;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      final item = Ingredient(
        id: 'tom_320',
        name: 'tomato',
        quantity: 3,
        unit: 'pcs',
        expiryDate: DateTime.now().add(const Duration(days: 1)),
        addedAt: DateTime.now(),
        storage: StorageLocation.fridge,
      );

      await tester.pumpWidget(
        wrap(
          IngredientDetailsSheet(
            ingredient: item,
            onFindRecipes: () {},
          ),
          theme: AppTheme.dark(),
        ),
      );
      await tester.pumpAndSettle();

      final mainScroll = find.descendant(
        of: find.byKey(const Key('ingredient_details_scroll')),
        matching: find.byType(Scrollable),
      ).first;
      await tester.scrollUntilVisible(find.text('Use soon'), 100, scrollable: mainScroll);
      expect(find.text('Use soon'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Mark used'), 100, scrollable: mainScroll);
      expect(find.text('Mark used'), findsOneWidget);
      expect(find.text('Edit'), findsOneWidget);
      expect(find.text('Delete'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    test('Cutout detection classifies alpha, near-white corners, and photos', () {
      // 2x2 RGBA buffer
      // 1. Transparent corner -> alphaCutout
      final alphaBytes = Uint8List.fromList([
        255, 255, 255, 0,   255, 255, 255, 255,
        255, 255, 255, 255, 255, 255, 255, 255,
      ]);
      expect(
        IngredientMediaResolver.classifyRgbaCorners(alphaBytes, 2, 2),
        IngredientMediaKind.alphaCutout,
      );

      // 2. All 4 corners near white (opaque) -> whiteCutout
      final whiteBytes = Uint8List.fromList([
        250, 250, 250, 255, 245, 248, 250, 255,
        240, 240, 240, 255, 255, 255, 255, 255,
      ]);
      expect(
        IngredientMediaResolver.classifyRgbaCorners(whiteBytes, 2, 2),
        IngredientMediaKind.whiteCutout,
      );

      // 3. Colored/dark photo corner -> photo
      final photoBytes = Uint8List.fromList([
        40, 90, 30, 255, 255, 255, 255, 255,
        255, 255, 255, 255, 255, 255, 255, 255,
      ]);
      expect(
        IngredientMediaResolver.classifyRgbaCorners(photoBytes, 2, 2),
        IngredientMediaKind.photo,
      );
    });

    testWidgets('White cutout renders with BlendMode.multiply path', (tester) async {
      final carrot = Ingredient(
        id: 'car_cut',
        name: 'carrot',
        quantity: 2,
        unit: 'pcs',
        addedAt: DateTime.now(),
      );

      await tester.pumpWidget(
        wrap(
          IngredientDetailsSheet(
            ingredient: carrot,
            onFindRecipes: () {},
            initialMedia: const IngredientMediaResult(
              kind: IngredientMediaKind.whiteCutout,
              networkUrl: 'https://example.com/carrot.png',
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.byKey(const Key('cutout_multiply')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Start tracking preview shows priority per chip, Undo works, and shelf-life never auto-applies',
        (tester) async {
      final carrot = Ingredient(
        id: 'car_track',
        name: 'carrot',
        quantity: 2,
        unit: 'pcs',
        expiryDate: null,
        addedAt: DateTime.now(),
      );
      await fakeRepo.addIngredient(carrot);

      await tester.pumpWidget(
        wrap(
          IngredientDetailsSheet(
            ingredient: carrot,
            onFindRecipes: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Shelf-life chip is shown, NOT auto-applied
      expect(find.text('Typical shelf life: about 10 days (approximate)'), findsOneWidget);
      expect(find.text('Start tracking'), findsNothing);
      expect(find.text('No date'), findsOneWidget);

      // Tap Today -> Critical preview
      await tester.tap(find.text('Today'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Priority: Critical'), findsOneWidget);
      expect(find.text('Start tracking'), findsOneWidget);

      // Tap +3 days -> Medium preview
      await tester.tap(find.text('+3 days'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Priority: Medium'), findsOneWidget);

      // Tap Start tracking -> saves with Undo snackbar & switches to countdown ring
      final mainScroll = find.descendant(
        of: find.byKey(const Key('ingredient_details_scroll')),
        matching: find.byType(Scrollable),
      ).first;
      await tester.scrollUntilVisible(find.text('Start tracking'), 150, scrollable: mainScroll);
      await tester.ensureVisible(find.text('Start tracking'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Start tracking'));
      await tester.pumpAndSettle();
      expect(find.text('Undo'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Change date'), -150, scrollable: mainScroll);
      expect(find.text('Change date'), findsOneWidget);

      // Tap Undo -> reverts to No date
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(find.text('Start tracking this item'), findsOneWidget);
    });
  });
}
