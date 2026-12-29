import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:rescue_recipe/core/di/injection.dart';
import 'package:rescue_recipe/core/theme/app_theme.dart';
import 'package:rescue_recipe/core/widgets/app_card.dart';
import 'package:rescue_recipe/core/widgets/app_page_scaffold.dart';
import 'package:rescue_recipe/features/cooking/domain/repositories/usage_log_repository.dart';
import 'package:rescue_recipe/features/ingredients/domain/entities/ingredient.dart';
import 'package:rescue_recipe/features/ingredients/domain/repositories/ingredient_repository.dart';
import 'package:rescue_recipe/features/ingredients/domain/usecases/add_ingredient.dart';
import 'package:rescue_recipe/features/ingredients/domain/usecases/add_ingredients.dart';
import 'package:rescue_recipe/features/ingredients/domain/usecases/delete_ingredient.dart';
import 'package:rescue_recipe/features/ingredients/domain/usecases/get_active_ingredients.dart';
import 'package:rescue_recipe/features/ingredients/domain/usecases/mark_ingredient_discarded.dart';
import 'package:rescue_recipe/features/ingredients/domain/usecases/mark_ingredient_used.dart';
import 'package:rescue_recipe/features/ingredients/domain/usecases/update_ingredient.dart';
import 'package:rescue_recipe/features/ingredients/domain/usecases/watch_active_ingredients.dart';
import 'package:rescue_recipe/features/ingredients/presentation/cubit/inventory_cubit.dart';
import 'package:rescue_recipe/features/ingredients/presentation/pages/kitchen_page.dart';
import 'package:rescue_recipe/features/insights/domain/usecases/get_insights.dart';
import 'package:rescue_recipe/features/insights/presentation/cubit/insights_cubit.dart';
import 'package:rescue_recipe/features/insights/presentation/pages/insights_page.dart';
import 'package:rescue_recipe/features/recipes/domain/repositories/recipe_repository.dart';
import 'package:rescue_recipe/features/recipes/domain/usecases/generate_recipes.dart';
import 'package:rescue_recipe/features/recipes/domain/usecases/update_diet_preference.dart';
import 'package:rescue_recipe/features/recipes/presentation/bloc/recipes_bloc.dart';
import 'package:rescue_recipe/features/recipes/presentation/cubit/rescue_suggestions_cubit.dart';
import 'package:rescue_recipe/features/recipes/presentation/pages/recipes_page.dart';
import 'package:rescue_recipe/features/settings/domain/repositories/settings_repository.dart';
import 'package:rescue_recipe/features/settings/domain/usecases/clear_all_data.dart';
import 'package:rescue_recipe/features/settings/domain/usecases/get_settings.dart';
import 'package:rescue_recipe/features/settings/domain/usecases/update_settings.dart';
import 'package:rescue_recipe/features/settings/presentation/cubit/settings_cubit.dart';
import 'package:rescue_recipe/features/settings/presentation/pages/profile_page.dart';
import 'package:rescue_recipe/features/shell/presentation/cubit/navigation_cubit.dart';
import 'package:rescue_recipe/features/shell/presentation/pages/home_page.dart';
import 'package:rescue_recipe/features/shopping/presentation/cubit/shopping_cubit.dart';
import 'package:rescue_recipe/l10n/app_localizations.dart';

import '../features/ingredients/inventory_cubit_test.dart' show FakeIngredientRepository;
import '../features/recipes/recipes_bloc_test.dart' show FakeRecipeRepository;
import '../widget_test.dart' show FakeSettingsRepo, FakeUsageLogRepo;

void main() {
  setUp(() async {
    await GetIt.instance.reset();
    final ingRepo = FakeIngredientRepository();
    await ingRepo.addIngredient(
      Ingredient(
        id: 'tom_1',
        name: 'tomato',
        quantity: 2,
        unit: 'pcs',
        expiryDate: DateTime.now().add(const Duration(days: 1)),
        addedAt: DateTime.now(),
      ),
    );
    final recipeRepo = FakeRecipeRepository();
    final settingsRepo = FakeSettingsRepo();
    final usageRepo = FakeUsageLogRepo();

    sl.registerFactory<NavigationCubit>(NavigationCubit.new);
    sl.registerLazySingleton<IngredientRepository>(() => ingRepo);
    sl.registerLazySingleton<GetActiveIngredients>(() => GetActiveIngredients(ingRepo));
    sl.registerLazySingleton<AddIngredient>(() => AddIngredient(ingRepo));
    sl.registerLazySingleton<AddIngredients>(() => AddIngredients(ingRepo));
    sl.registerLazySingleton<UpdateIngredient>(() => UpdateIngredient(ingRepo));
    sl.registerLazySingleton<DeleteIngredient>(() => DeleteIngredient(ingRepo));
    sl.registerLazySingleton<MarkIngredientUsed>(() => MarkIngredientUsed(ingRepo));
    sl.registerLazySingleton<MarkIngredientDiscarded>(() => MarkIngredientDiscarded(ingRepo));
    sl.registerLazySingleton<WatchActiveIngredients>(() => WatchActiveIngredients(ingRepo));
    sl.registerFactory<InventoryCubit>(
      () => InventoryCubit(
        getActiveIngredients: sl<GetActiveIngredients>(),
        addIngredient: sl<AddIngredient>(),
        addIngredients: sl<AddIngredients>(),
        updateIngredient: sl<UpdateIngredient>(),
        deleteIngredient: sl<DeleteIngredient>(),
        markIngredientUsed: sl<MarkIngredientUsed>(),
        markIngredientDiscarded: sl<MarkIngredientDiscarded>(),
      ),
    );
    sl.registerLazySingleton<RecipeRepository>(() => recipeRepo);
    sl.registerLazySingleton<GenerateRecipes>(
      () => GenerateRecipes(
        ingredientRepository: ingRepo,
        recipeRepository: recipeRepo,
      ),
    );
    sl.registerLazySingleton<UpdateDietPreference>(() => UpdateDietPreference(recipeRepo));
    sl.registerFactory<RecipesBloc>(
      () => RecipesBloc(
        generateRecipes: sl<GenerateRecipes>(),
        updateDietPreference: sl<UpdateDietPreference>(),
      ),
    );
    sl.registerLazySingleton<RescueSuggestionsCubit>(
      () => RescueSuggestionsCubit(
        watchActiveIngredients: sl<WatchActiveIngredients>(),
        generateRecipes: sl<GenerateRecipes>(),
        updateDietPreference: sl<UpdateDietPreference>(),
        enableTimers: false,
      ),
    );
    sl.registerLazySingleton<SettingsRepository>(() => settingsRepo);
    sl.registerLazySingleton<GetSettings>(() => GetSettings(settingsRepo));
    sl.registerLazySingleton<UpdateSettings>(() => UpdateSettings(settingsRepo));
    sl.registerLazySingleton<ClearAllData>(
      () => ClearAllData(
        ingredientRepository: ingRepo,
        settingsRepository: settingsRepo,
      ),
    );
    sl.registerFactory<SettingsCubit>(
      () => SettingsCubit(
        getSettings: sl<GetSettings>(),
        updateSettings: sl<UpdateSettings>(),
        clearAllData: sl<ClearAllData>(),
      ),
    );
    sl.registerLazySingleton<UsageLogRepository>(() => usageRepo);
    sl.registerLazySingleton<GetInsights>(() => GetInsights(usageRepo));
    sl.registerFactory<InsightsCubit>(() => InsightsCubit(getInsights: sl<GetInsights>()));
    sl.registerFactory<ShoppingCubit>(() => ShoppingCubit());
  });

  tearDown(() async {
    await GetIt.instance.reset();
  });

  Widget wrapTab(Widget tab) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<NavigationCubit>(create: (_) => sl<NavigationCubit>()),
        BlocProvider<SettingsCubit>(create: (_) => sl<SettingsCubit>()..loadSettings()),
        BlocProvider<InventoryCubit>(create: (_) => sl<InventoryCubit>()..loadIngredients()),
        BlocProvider<RecipesBloc>(create: (_) => sl<RecipesBloc>()),
        BlocProvider<RescueSuggestionsCubit>.value(value: sl<RescueSuggestionsCubit>()),
        BlocProvider<InsightsCubit>(create: (_) => sl<InsightsCubit>()..loadInsights()),
        BlocProvider<ShoppingCubit>(create: (_) => sl<ShoppingCubit>()),
      ],
      child: MaterialApp(
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.light(),
        home: Scaffold(body: tab),
      ),
    );
  }

  group('Alignment and Margins Contract', () {
    test('enforces identical responsive horizontal padding across breakpoints', () {
      expect(AppPageScaffold.horizontalPadding(320), equals(16.0));
      expect(AppPageScaffold.horizontalPadding(360), equals(16.0));
      expect(AppPageScaffold.horizontalPadding(411), equals(16.0));
      expect(AppPageScaffold.horizontalPadding(720), equals(24.0));
      expect(AppPageScaffold.horizontalPadding(1024), equals(32.0));
    });

    testWidgets(
        'Home, Kitchen, Recipes, Insights, and Profile first card left edge equals 16dp at 360dp and 411dp',
        (tester) async {
      for (final width in [360.0, 411.0]) {
        tester.view.physicalSize = Size(width, 800);
        tester.view.devicePixelRatio = 1.0;

        // 1. Home
        await tester.pumpWidget(wrapTab(const HomePage()));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        expect(tester.getTopLeft(find.byType(AppCard).first).dx, equals(16.0),
            reason: 'Home left edge at $width');

        // 2. Kitchen
        await tester.pumpWidget(wrapTab(const KitchenPage()));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        final kitchenSearchOrCard = find.byType(TextField).first;
        expect(tester.getTopLeft(kitchenSearchOrCard).dx, equals(16.0),
            reason: 'Kitchen left edge at $width');

        // 3. Recipes
        await tester.pumpWidget(wrapTab(const RecipesPage()));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        final recipeCard = find.byType(Container).evaluate().firstWhere(
              (el) {
                final dec = (el.widget as Container).decoration;
                if (dec is! BoxDecoration) return false;
                return dec.borderRadius == BorderRadius.circular(AppRadius.lg) ||
                    dec.borderRadius == BorderRadius.circular(22);
              },
            );
        expect(tester.getTopLeft(find.byElementPredicate((e) => e == recipeCard)).dx,
            equals(16.0),
            reason: 'Recipes left edge at $width');

        // 4. Insights
        await tester.pumpWidget(wrapTab(const InsightsPage()));
        await tester.pumpAndSettle();
        expect(tester.getTopLeft(find.byType(AppCard).first).dx, equals(16.0),
            reason: 'Insights left edge at $width');

        // 5. Profile
        await tester.pumpWidget(wrapTab(const ProfilePage()));
        await tester.pumpAndSettle();
        expect(tester.getTopLeft(find.byType(AppCard).first).dx, equals(16.0),
            reason: 'Profile left edge at $width');
      }

      tester.view.reset();
    });
  });
}
