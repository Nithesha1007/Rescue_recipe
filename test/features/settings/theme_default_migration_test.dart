import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:rescue_recipe/app.dart';
import 'package:rescue_recipe/core/di/injection.dart';
import 'package:rescue_recipe/features/cooking/domain/repositories/usage_log_repository.dart';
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
import 'package:rescue_recipe/features/insights/domain/usecases/get_insights.dart';
import 'package:rescue_recipe/features/insights/presentation/cubit/insights_cubit.dart';
import 'package:rescue_recipe/features/recipes/domain/repositories/recipe_repository.dart';
import 'package:rescue_recipe/features/recipes/domain/usecases/generate_recipes.dart';
import 'package:rescue_recipe/features/recipes/domain/usecases/update_diet_preference.dart';
import 'package:rescue_recipe/features/recipes/presentation/bloc/recipes_bloc.dart';
import 'package:rescue_recipe/features/recipes/presentation/cubit/rescue_suggestions_cubit.dart';
import 'package:rescue_recipe/features/settings/data/datasources/settings_local_datasource.dart';
import 'package:rescue_recipe/features/settings/data/repositories/settings_repository_impl.dart';
import 'package:rescue_recipe/features/settings/domain/repositories/settings_repository.dart';
import 'package:rescue_recipe/features/settings/domain/usecases/clear_all_data.dart';
import 'package:rescue_recipe/features/settings/domain/usecases/get_settings.dart';
import 'package:rescue_recipe/features/settings/domain/usecases/update_settings.dart';
import 'package:rescue_recipe/features/settings/presentation/cubit/settings_cubit.dart';
import 'package:rescue_recipe/features/shell/presentation/cubit/navigation_cubit.dart';
import 'package:rescue_recipe/features/shopping/presentation/cubit/shopping_cubit.dart';
import 'package:rescue_recipe/features/voice/domain/repositories/ingredient_extraction_repository.dart';
import 'package:rescue_recipe/features/voice/domain/repositories/speech_repository.dart';
import 'package:rescue_recipe/features/voice/domain/usecases/apply_voice_correction.dart';
import 'package:rescue_recipe/features/voice/domain/usecases/confirm_ingredients.dart';
import 'package:rescue_recipe/features/voice/domain/usecases/extract_ingredients_from_transcript.dart';
import 'package:rescue_recipe/features/voice/presentation/bloc/voice_input_bloc.dart';

import '../../widget_test.dart' show FakeUsageLogRepo;
import '../ingredients/inventory_cubit_test.dart' show FakeIngredientRepository;
import '../recipes/recipes_bloc_test.dart' show FakeRecipeRepository;
import '../voice/voice_input_bloc_test.dart'
    show FakeExtractionRepo, FakeSpeechRepository;

void main() {
  late Directory tempDir;
  late Box<String> prefsBox;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('rr_theme_test_');
    Hive.init(tempDir.path);
    prefsBox = await Hive.openBox<String>('test_prefs_box');
  });

  tearDown(() async {
    await prefsBox.close();
    await Hive.close();
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
    await sl.reset();
  });

  group('Theme default and migration', () {
    test('fresh install defaults to ThemeMode.light and themeUserChosen=false',
        () async {
      final ds = SettingsLocalDataSourceImpl(prefsBox);
      final prefs = await ds.getPreferences();

      expect(prefs.themeMode, ThemeMode.light);
      expect(prefs.themeUserChosen, isFalse);
    });

    test(
        'stored old "system" without themeUserChosen migrates to ThemeMode.light',
        () async {
      await prefsBox.put('theme_mode', 'system');
      final ds = SettingsLocalDataSourceImpl(prefsBox);

      final prefs = await ds.getPreferences();
      expect(prefs.themeMode, ThemeMode.light);
      expect(prefs.themeUserChosen, isFalse);
    });

    test(
        'user picks dark -> themeUserChosen=true and Dark persists across reloads',
        () async {
      final ds = SettingsLocalDataSourceImpl(prefsBox);
      final repo = SettingsRepositoryImpl(ds);
      final cubit = SettingsCubit(
        getSettings: GetSettings(repo),
        updateSettings: UpdateSettings(repo),
        clearAllData: ClearAllData(
          settingsRepository: repo,
          ingredientRepository: FakeIngredientRepository(),
        ),
      );
      await cubit.loadSettings();

      await cubit.setThemeMode(ThemeMode.dark);
      expect(cubit.state.preferences.themeMode, ThemeMode.dark);
      expect(cubit.state.preferences.themeUserChosen, isTrue);

      final reloaded = await ds.getPreferences();
      expect(reloaded.themeMode, ThemeMode.dark);
      expect(reloaded.themeUserChosen, isTrue);
      await cubit.close();
    });

    testWidgets('fresh install on a dark phone still renders Light theme',
        (tester) async {
      final ds = SettingsLocalDataSourceImpl(prefsBox);
      final settingsRepo = SettingsRepositoryImpl(ds);
      final ingRepo = FakeIngredientRepository();
      final recipeRepo = FakeRecipeRepository();
      final usageRepo = FakeUsageLogRepo();
      final speechRepo = FakeSpeechRepository();
      final extractionRepo = FakeExtractionRepo();

      sl.registerFactory<NavigationCubit>(NavigationCubit.new);
      sl.registerLazySingleton<IngredientRepository>(() => ingRepo);
      sl.registerLazySingleton<GetActiveIngredients>(
        () => GetActiveIngredients(sl<IngredientRepository>()),
      );
      sl.registerLazySingleton<AddIngredient>(
        () => AddIngredient(sl<IngredientRepository>()),
      );
      sl.registerLazySingleton<AddIngredients>(
        () => AddIngredients(sl<IngredientRepository>()),
      );
      sl.registerLazySingleton<UpdateIngredient>(
        () => UpdateIngredient(sl<IngredientRepository>()),
      );
      sl.registerLazySingleton<DeleteIngredient>(
        () => DeleteIngredient(sl<IngredientRepository>()),
      );
      sl.registerLazySingleton<MarkIngredientUsed>(
        () => MarkIngredientUsed(sl<IngredientRepository>()),
      );
      sl.registerLazySingleton<MarkIngredientDiscarded>(
        () => MarkIngredientDiscarded(sl<IngredientRepository>()),
      );
      sl.registerLazySingleton<WatchActiveIngredients>(
        () => WatchActiveIngredients(sl<IngredientRepository>()),
      );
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
      sl.registerLazySingleton<SpeechRepository>(() => speechRepo);
      sl.registerLazySingleton<IngredientExtractionRepository>(
          () => extractionRepo);
      sl.registerLazySingleton<ExtractIngredientsFromTranscript>(
        () => ExtractIngredientsFromTranscript(
            sl<IngredientExtractionRepository>()),
      );
      sl.registerLazySingleton<ApplyVoiceCorrection>(
          ApplyVoiceCorrection.new);
      sl.registerLazySingleton<ConfirmIngredients>(
        () => ConfirmIngredients(sl<AddIngredients>()),
      );
      sl.registerFactory<VoiceInputBloc>(
        () => VoiceInputBloc(
          speechRepository: sl<SpeechRepository>(),
          extractIngredients: sl<ExtractIngredientsFromTranscript>(),
          applyVoiceCorrection: sl<ApplyVoiceCorrection>(),
          confirmIngredients: sl<ConfirmIngredients>(),
        ),
      );
      sl.registerLazySingleton<RecipeRepository>(() => recipeRepo);
      sl.registerLazySingleton<GenerateRecipes>(
        () => GenerateRecipes(
          ingredientRepository: sl<IngredientRepository>(),
          recipeRepository: sl<RecipeRepository>(),
        ),
      );
      sl.registerLazySingleton<UpdateDietPreference>(
        () => UpdateDietPreference(sl<RecipeRepository>()),
      );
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
      sl.registerLazySingleton<GetSettings>(
        () => GetSettings(sl<SettingsRepository>()),
      );
      sl.registerLazySingleton<UpdateSettings>(
        () => UpdateSettings(sl<SettingsRepository>()),
      );
      sl.registerLazySingleton<ClearAllData>(
        () => ClearAllData(
          ingredientRepository: sl<IngredientRepository>(),
          settingsRepository: sl<SettingsRepository>(),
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
      sl.registerLazySingleton<GetInsights>(
        () => GetInsights(sl<UsageLogRepository>()),
      );
      sl.registerFactory<InsightsCubit>(
        () => InsightsCubit(getInsights: sl<GetInsights>()),
      );
      sl.registerFactory<ShoppingCubit>(() => ShoppingCubit());

      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

      await tester.pumpWidget(
        const RescueRecipeApp(
          home: Scaffold(body: Text('Probe')),
        ),
      );
      await tester.pumpAndSettle();

      final materialApp = tester.widget<MaterialApp>(find.byType(MaterialApp));
      expect(materialApp.themeMode, ThemeMode.light);

      final ctx = tester.element(find.text('Probe'));
      expect(Theme.of(ctx).brightness, Brightness.light);
    });
  });
}
