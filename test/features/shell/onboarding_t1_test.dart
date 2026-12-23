import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:rescue_recipe/core/di/injection.dart';
import 'package:rescue_recipe/core/theme/app_theme.dart';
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
import 'package:rescue_recipe/features/recipes/domain/entities/diet_tag.dart';
import 'package:rescue_recipe/features/recipes/domain/repositories/recipe_repository.dart';
import 'package:rescue_recipe/features/recipes/domain/usecases/generate_recipes.dart';
import 'package:rescue_recipe/features/recipes/domain/usecases/update_diet_preference.dart';
import 'package:rescue_recipe/features/recipes/presentation/bloc/recipes_bloc.dart';
import 'package:rescue_recipe/features/recipes/presentation/cubit/rescue_suggestions_cubit.dart';
import 'package:rescue_recipe/features/settings/domain/entities/user_preferences.dart';
import 'package:rescue_recipe/features/settings/domain/repositories/settings_repository.dart';
import 'package:rescue_recipe/features/settings/domain/usecases/clear_all_data.dart';
import 'package:rescue_recipe/features/settings/domain/usecases/get_settings.dart';
import 'package:rescue_recipe/features/settings/domain/usecases/update_settings.dart';
import 'package:rescue_recipe/features/settings/presentation/cubit/settings_cubit.dart';
import 'package:rescue_recipe/features/settings/presentation/cubit/settings_state.dart';
import 'package:rescue_recipe/features/shell/presentation/cubit/navigation_cubit.dart';
import 'package:rescue_recipe/features/shell/presentation/pages/app_shell.dart';
import 'package:rescue_recipe/features/shell/presentation/pages/splash_page.dart';
import 'package:rescue_recipe/features/shopping/presentation/cubit/shopping_cubit.dart';
import 'package:rescue_recipe/features/voice/domain/repositories/ingredient_extraction_repository.dart';
import 'package:rescue_recipe/features/voice/domain/repositories/speech_repository.dart';
import 'package:rescue_recipe/features/voice/domain/usecases/apply_voice_correction.dart';
import 'package:rescue_recipe/features/voice/domain/usecases/confirm_ingredients.dart';
import 'package:rescue_recipe/features/voice/domain/usecases/extract_ingredients_from_transcript.dart';
import 'package:rescue_recipe/features/voice/presentation/bloc/voice_input_bloc.dart';
import 'package:rescue_recipe/l10n/app_localizations.dart';

import '../../widget_test.dart' show FakeSettingsRepo, FakeUsageLogRepo;
import '../ingredients/inventory_cubit_test.dart' show FakeIngredientRepository;
import '../recipes/recipes_bloc_test.dart' show FakeRecipeRepository;
import '../voice/voice_input_bloc_test.dart'
    show FakeExtractionRepo, FakeSpeechRepository;

void _registerTestDi(FakeSettingsRepo settingsRepo) {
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
  sl.registerLazySingleton<ApplyVoiceCorrection>(ApplyVoiceCorrection.new);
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
}

Widget _buildHost({
  required Brightness brightness,
  EdgeInsets viewInsets = EdgeInsets.zero,
  Key? onboardingKey,
}) {
  return MultiBlocProvider(
    key: onboardingKey,
    providers: [
      BlocProvider<NavigationCubit>(create: (_) => sl<NavigationCubit>()),
      BlocProvider<SettingsCubit>(
        create: (_) => sl<SettingsCubit>()..loadSettings(),
      ),
      BlocProvider<InventoryCubit>(
        create: (_) => sl<InventoryCubit>()..loadIngredients(),
      ),
      BlocProvider<VoiceInputBloc>(create: (_) => sl<VoiceInputBloc>()),
      BlocProvider<RecipesBloc>(create: (_) => sl<RecipesBloc>()),
      BlocProvider<RescueSuggestionsCubit>.value(
        value: sl<RescueSuggestionsCubit>(),
      ),
      BlocProvider<InsightsCubit>(
        create: (_) => sl<InsightsCubit>()..loadInsights(),
      ),
      BlocProvider<ShoppingCubit>(create: (_) => sl<ShoppingCubit>()),
    ],
    child: BlocBuilder<SettingsCubit, SettingsState>(
      builder: (context, state) {
        final locale = state.preferences.appLanguage.locale;
        return MaterialApp(
          locale: locale,
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          theme: brightness == Brightness.dark
              ? AppTheme.dark(locale: locale)
              : AppTheme.light(locale: locale),
          builder: (context, child) {
            final mq = MediaQuery.of(context);
            return MediaQuery(
              data: mq.copyWith(viewInsets: viewInsets),
              child: child!,
            );
          },
          home: const OnboardingPage(),
        );
      },
    ),
  );
}

void main() {
  late FakeSettingsRepo settingsRepo;

  setUp(() async {
    await GetIt.instance.reset();
    settingsRepo = FakeSettingsRepo();
    _registerTestDi(settingsRepo);
  });

  tearDown(() async {
    await GetIt.instance.reset();
  });

  testWidgets(
      'All 4 onboarding pages render without overflow across 320, 360, 411, landscape, textScale 1.0 & 1.2, light & dark',
      (tester) async {
    final sizes = [
      const Size(320, 568),
      const Size(360, 640),
      const Size(411, 891),
      const Size(640, 360),
    ];

    for (final brightness in [Brightness.light, Brightness.dark]) {
      for (final scale in [1.0, 1.2]) {
        for (final size in sizes) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          tester.platformDispatcher.textScaleFactorTestValue = scale;

          // Reset onboarding page to 0 for each pass
          settingsRepo.prefs = const UserPreferences(onboardingPage: 0);

          await tester.pumpWidget(_buildHost(
            brightness: brightness,
            onboardingKey: UniqueKey(),
          ));
          await tester.pumpAndSettle();

          for (int step = 0; step < 4; step++) {
            expect(find.text('Step ${step + 1} of 4'), findsOneWidget);
            expect(tester.takeException(), isNull,
                reason:
                    'Overflow on step ${step + 1} at $size scale=$scale $brightness');

            if (step < 3) {
              await tester.tap(find.text('Next'));
              await tester.pumpAndSettle();
            }
          }
        }
      }
    }

    tester.view.reset();
    tester.platformDispatcher.clearTextScaleFactorTestValue();
  });

  testWidgets('Keyboard open on Page 2 hides illustration and has no overflow',
      (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      _buildHost(
        brightness: Brightness.light,
        viewInsets: const EdgeInsets.only(bottom: 260),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();

    expect(find.text('Step 2 of 4'), findsOneWidget);
    // Illustration icon (88dp circle) is hidden when keyboard is open
    expect(find.byIcon(Icons.kitchen_rounded), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Skip navigates to AppShell (Home) and marks completed',
      (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_buildHost(brightness: Brightness.light));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Skip'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(AppShell), findsOneWidget);
    expect(settingsRepo.prefs.hasCompletedOnboarding, isTrue);
  });

  testWidgets(
      'Get started on Page 4 persists profile choices and navigates to AppShell',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_buildHost(brightness: Brightness.light));
    await tester.pumpAndSettle();

    // Page 1 -> Page 2
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();

    // Enter name and pick Vegetarian
    await tester.enterText(find.byType(TextField), 'Asha');
    await tester.tap(find.text('Vegetarian'));
    await tester.pumpAndSettle();

    // Page 2 -> Page 3 -> Page 4
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('1'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);

    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Get started'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(AppShell), findsOneWidget);
    expect(settingsRepo.prefs.hasCompletedOnboarding, isTrue);
    expect(settingsRepo.prefs.displayName, 'Asha');
    expect(settingsRepo.prefs.diet, DietTag.vegetarian);
  });

  testWidgets(
      'U4: Tanglish segment stays in same row at 360dp and wraps to 2x2 at textScale 1.2',
      (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    tester.platformDispatcher.textScaleFactorTestValue = 1.0;
    addTearDown(() {
      tester.view.reset();
      tester.platformDispatcher.clearTextScaleFactorTestValue();
    });

    await tester.pumpWidget(_buildHost(
      brightness: Brightness.light,
      onboardingKey: UniqueKey(),
    ));
    await tester.pumpAndSettle();

    final tanglishCenter1 = tester.getCenter(find.text('Tanglish'));
    final sameRowEnglish = find.text('English').evaluate().any((el) {
      final box = el.renderObject as RenderBox;
      final center = box.localToGlobal(box.size.center(Offset.zero));
      return (center.dy - tanglishCenter1.dy).abs() < 4.0;
    });
    expect(sameRowEnglish, isTrue,
        reason: 'Tanglish must stay on the same row as English at 360dp');

    // At textScale 1.2 (> 1.15), segmented bar switches to 2x2 grid
    tester.platformDispatcher.textScaleFactorTestValue = 1.2;
    await tester.pumpWidget(_buildHost(
      brightness: Brightness.light,
      onboardingKey: UniqueKey(),
    ));
    await tester.pumpAndSettle();

    final tanglishCenter2 = tester.getCenter(find.text('Tanglish'));
    final stillSameRow = find.text('English').evaluate().any((el) {
      final box = el.renderObject as RenderBox;
      final center = box.localToGlobal(box.size.center(Offset.zero));
      return (center.dy - tanglishCenter2.dy).abs() < 4.0;
    });
    expect(stillSameRow, isFalse,
        reason: 'Segmented bar should switch to 2x2 grid at textScale 1.2');
  });

  testWidgets(
      'U4: Page 1 & Page 2 selections persist (guide, voice, name, diet, allergens, household)',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_buildHost(brightness: Brightness.light));
    await tester.pumpAndSettle();

    // Page 1: select Tanglish guide language
    await tester.tap(find.text('Tanglish'));
    await tester.pumpAndSettle();

    // Page 1 -> Page 2
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'Kavi');
    await tester.tap(find.text('Vegan'));
    await tester.ensureVisible(find.text('Peanuts'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Peanuts'));
    await tester.ensureVisible(find.text('Sesame'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sesame'));
    await tester.ensureVisible(find.byIcon(Icons.add_circle_outline_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.add_circle_outline_rounded));
    await tester.pumpAndSettle();

    // Page 2 -> Page 3 -> Page 4 -> Get started
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Get started'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(AppShell), findsOneWidget);
    expect(settingsRepo.prefs.guideLanguage, GuideLanguage.tanglish);
    expect(settingsRepo.prefs.displayName, 'Kavi');
    expect(settingsRepo.prefs.diet, DietTag.vegan);
    expect(settingsRepo.prefs.allergens, containsAll(['Peanuts', 'Sesame']));
    expect(settingsRepo.prefs.householdSize, 3);
  });
}
