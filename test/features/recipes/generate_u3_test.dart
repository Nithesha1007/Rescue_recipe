import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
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
import 'package:rescue_recipe/features/ingredients/domain/usecases/watch_active_ingredients.dart';
import 'package:rescue_recipe/features/ingredients/presentation/cubit/inventory_cubit.dart';
import 'package:rescue_recipe/features/recipes/data/datasources/offline_recipe_source.dart';
import 'package:rescue_recipe/features/recipes/domain/entities/diet_tag.dart';
import 'package:rescue_recipe/features/recipes/domain/usecases/generate_recipes.dart';
import 'package:rescue_recipe/features/recipes/domain/usecases/update_diet_preference.dart';
import 'package:rescue_recipe/features/recipes/domain/utils/rescue_first_ranker.dart';
import 'package:rescue_recipe/features/recipes/presentation/cubit/rescue_suggestions_cubit.dart';
import 'package:rescue_recipe/features/recipes/presentation/pages/generated_recipes_page.dart';
import 'package:rescue_recipe/features/recipes/presentation/widgets/ai_generate_sheet.dart';
import 'package:rescue_recipe/l10n/app_localizations.dart';

import '../ingredients/inventory_cubit_test.dart';

class _StubGenerate implements GenerateRecipes {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _StubUpdateDiet implements UpdateDietPreference {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets(
      'AiGenerateSheet deduplicates ingredients, excludes expired from pre-selection, and has no overflow at 320dp',
      (tester) async {
    final now = DateTime.now();
    final repo = FakeIngredientRepository();
    await repo.addIngredients([
      Ingredient(id: '1', name: 'tomato', quantity: 2, unit: 'pcs', expiryDate: now.add(const Duration(days: 1)), addedAt: now),
      Ingredient(id: '2', name: 'Tomatoes', quantity: 3, unit: 'pcs', expiryDate: now.add(const Duration(days: 2)), addedAt: now),
      Ingredient(id: '3', name: 'milk', quantity: 1, unit: 'l', expiryDate: now.subtract(const Duration(days: 2)), addedAt: now),
    ]);

    final invCubit = InventoryCubit(
      getActiveIngredients: GetActiveIngredients(repo),
      addIngredient: AddIngredient(repo),
      addIngredients: AddIngredients(repo),
      updateIngredient: UpdateIngredient(repo),
      deleteIngredient: DeleteIngredient(repo),
      markIngredientUsed: MarkIngredientUsed(repo),
      markIngredientDiscarded: MarkIngredientDiscarded(repo),
    );
    await invCubit.loadIngredients();
    addTearDown(invCubit.close);

    final sugCubit = RescueSuggestionsCubit(
      watchActiveIngredients: WatchActiveIngredients(repo),
      generateRecipes: _StubGenerate(),
      updateDietPreference: _StubUpdateDiet(),
      enableTimers: false,
    );
    addTearDown(sugCubit.close);

    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1.0;
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    final oldOnError = FlutterError.onError;
    FlutterError.onError = (d) {
      debugPrint('U3_ERR: ${d.exceptionAsString()}\n${d.informationCollector?.call().map((e) => e.toString()).take(10).join('\n')}');
      oldOnError?.call(d);
    };
    addTearDown(() => FlutterError.onError = oldOnError);

    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<InventoryCubit>.value(value: invCubit),
          BlocProvider<RescueSuggestionsCubit>.value(value: sugCubit),
        ],
        child: MaterialApp(
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          theme: AppTheme.dark(),
          home: const Scaffold(body: AiGenerateSheet()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('1 selected'), findsOneWidget);
    expect(find.text('Tomato'), findsOneWidget);
    expect(find.textContaining('(Expired)'), findsOneWidget);
    expect(find.text('Generate recipes (1)'), findsOneWidget);

    tester.widget<ListView>(find.byType(ListView).first).controller!.jumpTo(200);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Clear'));
    await tester.pumpAndSettle();
    expect(find.text('0 selected'), findsOneWidget);
    expect(find.text('Generate recipes (0)'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('AiGenerateSheet shows 2 rows with Show all toggle when many ingredients exist',
      (tester) async {
    final now = DateTime.now();
    final repo = FakeIngredientRepository();
    await repo.addIngredients([
      for (final name in ['tomato', 'onion', 'potato', 'spinach', 'carrot', 'garlic', 'ginger', 'beetroot'])
        Ingredient(
          id: name,
          name: name,
          quantity: 1,
          unit: 'pcs',
          expiryDate: now.add(const Duration(days: 2)),
          addedAt: now,
        ),
    ]);

    final invCubit = InventoryCubit(
      getActiveIngredients: GetActiveIngredients(repo),
      addIngredient: AddIngredient(repo),
      addIngredients: AddIngredients(repo),
      updateIngredient: UpdateIngredient(repo),
      deleteIngredient: DeleteIngredient(repo),
      markIngredientUsed: MarkIngredientUsed(repo),
      markIngredientDiscarded: MarkIngredientDiscarded(repo),
    );
    await invCubit.loadIngredients();
    addTearDown(invCubit.close);

    final sugCubit = RescueSuggestionsCubit(
      watchActiveIngredients: WatchActiveIngredients(repo),
      generateRecipes: _StubGenerate(),
      updateDietPreference: _StubUpdateDiet(),
      enableTimers: false,
    );
    addTearDown(sugCubit.close);

    tester.view.physicalSize = const Size(360, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<InventoryCubit>.value(value: invCubit),
          BlocProvider<RescueSuggestionsCubit>.value(value: sugCubit),
        ],
        child: MaterialApp(
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          theme: AppTheme.light(),
          home: const Scaffold(body: AiGenerateSheet()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Show all (8)'), findsOneWidget);
    expect(find.text('Beetroot'), findsNothing);

    await tester.tap(find.text('Show all (8)'));
    await tester.pumpAndSettle();

    expect(find.text('Show less'), findsOneWidget);
    expect(find.text('Beetroot'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('GeneratedRecipesPage shows Recipe ideas title without truncation and renders cards cleanly',
      (tester) async {
    final ranked = RescueFirstRanker.rank(
      recipes: OfflineRecipeSource.recipes.take(2).toList(),
      inventory: const [],
      dietPreference: DietTag.none,
    );

    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final oldOnError = FlutterError.onError;
    FlutterError.onError = (d) {
      debugPrint('U3_ERR: ${d.exceptionAsString()}\n${d.informationCollector?.call().map((e) => e.toString()).take(10).join('\n')}');
      oldOnError?.call(d);
    };
    addTearDown(() => FlutterError.onError = oldOnError);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: GeneratedRecipesPage(
          recipes: ranked,
          selectedIngredients: const ['tomato'],
          mealType: 'Dinner',
          maxMinutes: 30,
          onChangeFilters: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Recipe ideas'), findsOneWidget);
    expect(find.byTooltip('Change filters'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
