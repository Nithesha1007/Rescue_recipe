import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:get_it/get_it.dart';
import 'package:rescue_recipe/core/error/failures.dart';
import 'package:rescue_recipe/core/models/ai_status.dart';
import 'package:rescue_recipe/core/theme/app_theme.dart';
import 'package:rescue_recipe/core/widgets/icon_badge.dart';
import 'package:rescue_recipe/core/widgets/settings_tile.dart';
import 'package:rescue_recipe/features/cooking/data/services/tts_service.dart';
import 'package:rescue_recipe/features/cooking/domain/entities/usage_log_entry.dart';
import 'package:rescue_recipe/features/cooking/domain/repositories/usage_log_repository.dart';
import 'package:rescue_recipe/features/ingredients/domain/entities/ingredient.dart';
import 'package:rescue_recipe/features/ingredients/domain/repositories/ingredient_repository.dart';
import 'package:rescue_recipe/features/insights/domain/usecases/get_insights.dart';
import 'package:rescue_recipe/features/insights/presentation/cubit/insights_cubit.dart';
import 'package:rescue_recipe/features/notifications/domain/entities/planned_alert.dart';
import 'package:rescue_recipe/features/notifications/domain/services/notification_scheduler.dart';
import 'package:rescue_recipe/features/notifications/domain/usecases/request_notification_permission.dart';
import 'package:rescue_recipe/features/recipes/domain/entities/diet_tag.dart';
import 'package:rescue_recipe/features/settings/domain/entities/cuisine_tag.dart';
import 'package:rescue_recipe/features/settings/domain/entities/user_preferences.dart';
import 'package:rescue_recipe/features/settings/domain/repositories/settings_repository.dart';
import 'package:rescue_recipe/features/settings/domain/usecases/clear_all_data.dart';
import 'package:rescue_recipe/features/settings/domain/usecases/get_settings.dart';
import 'package:rescue_recipe/features/settings/domain/usecases/update_settings.dart';
import 'package:rescue_recipe/features/settings/presentation/cubit/settings_cubit.dart';
import 'package:rescue_recipe/features/settings/presentation/pages/profile_page.dart';
import 'package:rescue_recipe/features/voice/data/datasources/gemini_remote_datasource.dart';
import 'package:rescue_recipe/features/voice/domain/entities/audio_extraction_result.dart';
import 'package:rescue_recipe/features/voice/domain/entities/extracted_ingredient.dart';

class _FakeTtsService implements TtsService {
  @override
  Future<void> init() async {}
  @override
  Future<void> speak(String text) async {}
  @override
  Future<void> stop() async {}
  @override
  Future<void> setLanguage(String language) async {}
  @override
  Future<void> setSpeechRate(double rate) async {}
  @override
  Future<void> setVolume(double volume) async {}
  @override
  Future<void> setPitch(double pitch) async {}
  @override
  void setCompletionHandler(void Function() handler) {}
  @override
  void setErrorHandler(void Function(dynamic msg) handler) {}
  @override
  Future<bool> openVoiceSettings() async => true;
  @override
  String? get currentLanguage => 'en-IN';
  @override
  bool get isAvailable => true;
  @override
  String? get lastError => null;
}

class _FakeGeminiRemoteDataSource implements GeminiRemoteDataSource {
  @override
  AiStatus get lastStatus => const AiStatus(state: AiConnectionState.ok);
  @override
  Future<List<ExtractedIngredient>> extractIngredients(String transcript) async => [];
  @override
  Future<AudioExtractionResult> extractFromAudio({
    required List<int> audioBytes,
    required String mimeType,
  }) async =>
      const AudioExtractionResult(
        transcript: '',
        detectedLanguage: 'en',
        ingredients: [],
      );
  @override
  Future<List<ExtractedIngredient>> extractFromImage({
    required List<int> imageBytes,
    required String mimeType,
  }) async => [];
  @override
  Future<AiStatus> testConnection() async => const AiStatus(state: AiConnectionState.ok);
}

class MockSettingsRepository implements SettingsRepository {
  UserPreferences preferences = const UserPreferences();

  @override
  FutureEither<UserPreferences> getPreferences() async => Right(preferences);

  @override
  FutureEither<void> savePreferences(UserPreferences prefs) async {
    preferences = prefs;
    return const Right(null);
  }

  @override
  FutureEither<void> clearAllData() async {
    preferences = const UserPreferences();
    return const Right(null);
  }
}

class MockNotificationScheduler implements NotificationScheduler {
  @override
  Future<void> init({void Function(String? payload)? onSelectNotification}) async {}
  @override
  Future<bool> checkPermission() async => true;
  @override
  Future<bool> requestPermission() async => true;
  @override
  FutureEither<void> scheduleAlerts(List<PlannedAlert> alerts) async => const Right(null);
  @override
  FutureEither<void> cancelAlert(int alertId) async => const Right(null);
  @override
  FutureEither<void> cancelAllAlerts() async => const Right(null);
}

class _DummyIngredientRepository implements IngredientRepository {
  @override
  Stream<List<Ingredient>> watchActiveIngredients() => Stream.value([]);
  @override
  FutureEither<List<Ingredient>> getActiveIngredients() async => const Right([]);
  @override
  FutureEither<Ingredient?> getIngredientById(String id) async => const Right(null);
  @override
  FutureEither<void> addIngredient(Ingredient ingredient) async => const Right(null);
  @override
  FutureEither<void> addIngredients(List<Ingredient> ingredients) async => const Right(null);
  @override
  FutureEither<void> updateIngredient(Ingredient ingredient) async => const Right(null);
  @override
  FutureEither<void> deleteIngredient(String id) async => const Right(null);
  @override
  FutureEither<void> markUsed(String id) async => const Right(null);
  @override
  FutureEither<void> markDiscarded(String id) async => const Right(null);
}

class _DummyUsageLogRepo implements UsageLogRepository {
  @override
  FutureEither<void> logUsage(UsageLogEntry entry) async => const Right(null);
  @override
  FutureEither<List<UsageLogEntry>> getUsageLogs() async => const Right([]);
  @override
  FutureEither<int> getRescuedCount() async => const Right(0);
  @override
  FutureEither<void> clearHistory() async => const Right(null);
}

void main() {
  late MockSettingsRepository settingsRepo;
  late MockNotificationScheduler scheduler;
  late SettingsCubit settingsCubit;
  late InsightsCubit insightsCubit;

  setUp(() async {
    final sl = GetIt.instance;
    if (!sl.isRegistered<TtsService>()) {
      sl.registerSingleton<TtsService>(_FakeTtsService());
    }
    if (!sl.isRegistered<GeminiRemoteDataSource>()) {
      sl.registerSingleton<GeminiRemoteDataSource>(_FakeGeminiRemoteDataSource());
    }

    settingsRepo = MockSettingsRepository();
    scheduler = MockNotificationScheduler();
    settingsCubit = SettingsCubit(
      getSettings: GetSettings(settingsRepo),
      updateSettings: UpdateSettings(settingsRepo),
      clearAllData: ClearAllData(
        settingsRepository: settingsRepo,
        ingredientRepository: _DummyIngredientRepository(),
        notificationScheduler: scheduler,
      ),
      requestNotificationPermission: RequestNotificationPermission(scheduler),
    );
    await settingsCubit.loadSettings();
    insightsCubit = InsightsCubit(
      getInsights: GetInsights(_DummyUsageLogRepo()),
    );
    await insightsCubit.loadInsights();
  });

  tearDown(() async {
    await settingsCubit.close();
    await insightsCubit.close();
  });

  Widget buildTestWidget({ThemeData? theme}) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<SettingsCubit>.value(value: settingsCubit),
        BlocProvider<InsightsCubit>.value(value: insightsCubit),
      ],
      child: MaterialApp(
        theme: theme ?? AppTheme.light(),
        home: const ProfilePage(),
      ),
    );
  }

  testWidgets('renders grouped sections, Light default, IconBadges, and no Log Out / Not signed in',
      (tester) async {
    await tester.pumpWidget(buildTestWidget());
    await tester.pumpAndSettle();

    expect(find.text('Local profile, data stays on this phone'), findsOneWidget);
    expect(find.text('FOOD AND COOKING'), findsOneWidget);
    expect(find.text('HOUSEHOLD'), findsOneWidget);
    expect(find.text('VOICE AND LANGUAGE'), findsOneWidget);
    expect(find.text('ALERTS AND DISPLAY'), findsOneWidget);
    expect(find.text('DATA AND PRIVACY'), findsOneWidget);
    expect(find.text('AI AND CONNECTION'), findsOneWidget);
    expect(find.text('ABOUT'), findsOneWidget);
    expect(find.text('2 people, 2 servings'), findsOneWidget);
    expect(find.text('Light'), findsWidgets);

    // No sign-in or log out wording anywhere
    expect(find.text('Log Out'), findsNothing);
    expect(find.text('Not signed in'), findsNothing);
    expect(find.text('Guest Chef'), findsNothing);

    expect(find.byType(IconBadge), findsWidgets);
    expect(find.byType(SettingsTile), findsWidgets);
  });

  testWidgets('renders cleanly at 320dp, 360dp, 411dp with textScale 1.0, 1.2 & 2.0, dark mode, no ellipsis, and inline trailing at 360dp',
      (tester) async {
    for (final width in [320.0, 360.0, 411.0]) {
      for (final scale in [1.0, 1.2, 2.0]) {
        tester.view.physicalSize = Size(width, 640);
        tester.view.devicePixelRatio = 1.0;
        tester.platformDispatcher.textScaleFactorTestValue = scale;

        await tester.pumpWidget(buildTestWidget(theme: AppTheme.dark()));
        await tester.pumpAndSettle();

        expect(find.text('Add your name'), findsWidgets);
        expect(find.text('Read-aloud speed'), findsOneWidget);
        expect(find.text('Skill and spice'), findsOneWidget);
        expect(find.text('Cooking guide language'), findsOneWidget);
        expect(find.text('Household and portions'), findsOneWidget);
        expect(tester.takeException(), isNull,
            reason: 'Profile overflow at width=$width scale=$scale');

        final texts = tester.widgetList<Text>(
          find.descendant(
            of: find.byType(ProfilePage),
            matching: find.byType(Text),
          ),
        );
        for (final t in texts) {
          expect(t.overflow, isNot(TextOverflow.ellipsis),
              reason: 'Unexpected ellipsis on "${t.data}"');
        }

        if (width >= 360 && scale <= 1.2) {
          // Verify Diet title and its value pill ('None') sit inline on the same row
          final dietRect = tester.getRect(find.text('Diet'));
          final valueRect = tester.getRect(find.text('None').first);
          expect(valueRect.left, greaterThan(dietRect.right),
              reason: 'Diet value pill should be inline on the right at width=$width scale=$scale');
          expect((dietRect.center.dy - valueRect.center.dy).abs(), lessThan(30),
              reason: 'Diet value pill should be vertically aligned on the same row');
        }
      }
    }

    tester.view.reset();
    tester.platformDispatcher.clearTextScaleFactorTestValue();
  });

  testWidgets('picker sheets update and persist settings', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(buildTestWidget());
    await tester.pumpAndSettle();

    // 1. Diet picker
    await tester.scrollUntilVisible(find.text('Diet'), 200);
    await tester.tap(find.text('Diet'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Vegan'));
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(settingsRepo.preferences.diet, DietTag.vegan);

    // 2. Cuisine picker
    await tester.scrollUntilVisible(find.text('Cuisine'), 200);
    await tester.tap(find.text('Cuisine'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('South Indian'));
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(settingsRepo.preferences.cuisine, CuisineTag.southIndian);

    // 3. Allergies picker
    await tester.scrollUntilVisible(find.text('Allergies'), 200);
    await tester.tap(find.text('Allergies'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Peanuts'));
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(settingsRepo.preferences.allergens, contains('Peanuts'));

    // 4. Skill and spice picker
    await tester.scrollUntilVisible(find.text('Skill and spice'), 200);
    await tester.tap(find.text('Skill and spice'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Expert'));
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(settingsRepo.preferences.cookingSkill, CookingSkill.expert);

    // 5. Household and portions picker
    await tester.scrollUntilVisible(find.text('Household and portions'), 200);
    await tester.tap(find.text('Household and portions'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.add_circle_outline_rounded).first);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(settingsRepo.preferences.householdSize, 3);

    // 6. App language picker
    await tester.scrollUntilVisible(find.text('App language').last, 200);
    await tester.tap(find.text('App language').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('தமிழ்'));
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(settingsRepo.preferences.appLanguage, AppLanguage.ta);

    // 7. Voice input picker
    await tester.scrollUntilVisible(find.text('Voice input').last, 200);
    await tester.tap(find.text('Voice input').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hindi'));
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(settingsRepo.preferences.voiceInputLanguage, VoiceInputLanguage.hindi);

    // 8. Cooking guide language picker
    await tester.scrollUntilVisible(find.text('Cooking guide language'), 200);
    await tester.tap(find.text('Cooking guide language'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tanglish'));
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(settingsRepo.preferences.guideLanguage, GuideLanguage.tanglish);

    // 9. Read-aloud speed picker
    await tester.scrollUntilVisible(find.text('Read-aloud speed'), 200);
    await tester.tap(find.text('Read-aloud speed'));
    await tester.pumpAndSettle();
    expect(find.text('Test voice'), findsOneWidget);
    await tester.tap(find.text('Test voice'));
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    // 10. Appearance picker
    await tester.scrollUntilVisible(find.text('Appearance').last, 200);
    await tester.tap(find.text('Appearance').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dark'));
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(settingsRepo.preferences.themeMode, ThemeMode.dark);
    expect(settingsRepo.preferences.themeUserChosen, isTrue);

    // 11. Currency picker
    await tester.scrollUntilVisible(find.text('Currency'), 200);
    await tester.tap(find.text('Currency'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('\$'));
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(settingsRepo.preferences.currencySymbol, '\$');
  });
}
