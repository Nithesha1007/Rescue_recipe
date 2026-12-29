import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:rescue_recipe/core/domain/expiry_priority.dart';
import 'package:rescue_recipe/core/error/failures.dart';
import 'package:rescue_recipe/core/theme/app_theme.dart';
import 'package:rescue_recipe/features/cooking/domain/entities/usage_log_entry.dart';
import 'package:rescue_recipe/features/cooking/domain/repositories/usage_log_repository.dart';
import 'package:rescue_recipe/features/ingredients/domain/entities/ingredient.dart';
import 'package:rescue_recipe/features/ingredients/domain/repositories/ingredient_repository.dart';
import 'package:rescue_recipe/features/insights/domain/usecases/clear_usage_history.dart';
import 'package:rescue_recipe/features/insights/domain/usecases/get_insights.dart';
import 'package:rescue_recipe/features/insights/presentation/cubit/insights_cubit.dart';
import 'package:rescue_recipe/features/insights/presentation/pages/insights_page.dart';
import 'package:rescue_recipe/features/settings/domain/entities/user_preferences.dart';
import 'package:rescue_recipe/features/settings/domain/repositories/settings_repository.dart';
import 'package:rescue_recipe/features/settings/domain/usecases/clear_all_data.dart';
import 'package:rescue_recipe/features/settings/domain/usecases/get_settings.dart';
import 'package:rescue_recipe/features/settings/domain/usecases/update_settings.dart';
import 'package:rescue_recipe/features/settings/presentation/cubit/settings_cubit.dart';
import 'package:rescue_recipe/features/shell/presentation/cubit/navigation_cubit.dart';

class MockUsageLogRepository implements UsageLogRepository {
  List<UsageLogEntry> entries = [];

  @override
  FutureEither<void> logUsage(UsageLogEntry entry) async {
    entries.add(entry);
    return const Right(null);
  }

  @override
  FutureEither<List<UsageLogEntry>> getUsageLogs() async => Right(entries);

  @override
  FutureEither<int> getRescuedCount() async =>
      Right(entries.where((e) => e.wasRescued).length);

  @override
  FutureEither<void> clearHistory() async {
    entries.clear();
    return const Right(null);
  }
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

void main() {
  late MockUsageLogRepository repo;
  late MockSettingsRepository settingsRepo;

  setUp(() {
    repo = MockUsageLogRepository();
    settingsRepo = MockSettingsRepository();
  });

  Widget buildTestWidget({ThemeData? theme}) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<NavigationCubit>(
          create: (_) => NavigationCubit(),
        ),
        BlocProvider<SettingsCubit>(
          create: (_) => SettingsCubit(
            getSettings: GetSettings(settingsRepo),
            updateSettings: UpdateSettings(settingsRepo),
            clearAllData: ClearAllData(
              settingsRepository: settingsRepo,
              ingredientRepository: _DummyIngredientRepository(),
            ),
          ),
        ),
        BlocProvider<InsightsCubit>(
          create: (_) => InsightsCubit(
            getInsights: GetInsights(repo),
            clearUsageHistory: ClearUsageHistory(repo),
          )..loadInsights(),
        ),
      ],
      child: MaterialApp(
        theme: theme ?? AppTheme.light(),
        home: const InsightsPage(),
      ),
    );
  }

  testWidgets('Empty state renders slim hero, How it works, ghost chart, and locked badges across 320 & 360, scale 1.0 & 1.2, dark',
      (tester) async {
    for (final width in [320.0, 360.0]) {
      for (final scale in [1.0, 1.2, 2.0]) {
        tester.view.physicalSize = Size(width, 640);
        tester.view.devicePixelRatio = 1.0;
        tester.platformDispatcher.textScaleFactorTestValue = scale;

        await tester.pumpWidget(buildTestWidget(theme: AppTheme.dark()));
        await tester.pumpAndSettle();

        expect(find.text('Your impact starts here'), findsOneWidget);
        expect(find.text('Go to My Kitchen'), findsOneWidget);
        expect(find.text('How it works'), findsOneWidget);
        expect(find.text('Preview'), findsOneWidget);
        expect(find.text('Achievements'), findsOneWidget);
        expect(tester.takeException(), isNull,
            reason: 'Empty state overflow at width=$width scale=$scale');
      }
    }
    tester.view.reset();
    tester.platformDispatcher.clearTextScaleFactorTestValue();
  });

  testWidgets('Loaded state renders bento grid, streak, level ladder, achievements carousel, and no ellipsis across 320 & 360, scale 1.0, 1.2 & 2.0, dark',
      (tester) async {
    repo.entries = [
      UsageLogEntry(
        id: '1',
        ingredientName: 'Milk',
        quantity: 1,
        unit: 'l',
        action: UsageAction.used,
        priorityAtUsage: ExpiryPriority.critical,
        timestamp: DateTime.now(),
      ),
      UsageLogEntry(
        id: '2',
        ingredientName: 'Tomato',
        quantity: 2,
        unit: 'piece',
        action: UsageAction.used,
        priorityAtUsage: ExpiryPriority.high,
        timestamp: DateTime.now(),
      ),
    ];

    for (final width in [320.0, 360.0]) {
      for (final scale in [1.0, 1.2, 2.0]) {
        tester.view.physicalSize = Size(width, 640);
        tester.view.devicePixelRatio = 1.0;
        tester.platformDispatcher.textScaleFactorTestValue = scale;

        await tester.pumpWidget(buildTestWidget(theme: AppTheme.dark()));
        await tester.pumpAndSettle();

        expect(find.text('Rescued'), findsOneWidget);
        expect(find.text('Used'), findsOneWidget);
        expect(find.text('Discarded'), findsOneWidget);
        expect(find.text('Saved (est.)'), findsOneWidget);
        expect(find.text('Streak'), findsOneWidget);
        expect(find.text('Mon'), findsOneWidget);
        expect(find.text('Sun'), findsOneWidget);
        expect(find.text('Level ladder'), findsOneWidget);
        expect(find.text('Illustrative'), findsOneWidget);
        expect(find.text('Rescue Score'), findsNothing);
        expect(find.text('Weekly activity'), findsOneWidget);
        expect(find.text('Savings are estimates'), findsOneWidget);
        expect(find.text('Share impact card'), findsOneWidget);

        // No TextOverflow.ellipsis anywhere inside InsightsPage
        final texts = tester.widgetList<Text>(
          find.descendant(
            of: find.byType(InsightsPage),
            matching: find.byType(Text),
          ),
        );
        for (final t in texts) {
          expect(t.overflow, isNot(TextOverflow.ellipsis),
              reason: 'Unexpected ellipsis on "${t.data}"');
        }

        expect(tester.takeException(), isNull,
            reason: 'Loaded state overflow at width=$width scale=$scale');
      }
    }

    // Expand Weekly activity and toggle chart/table
    await tester.ensureVisible(find.text('Weekly activity'));
    await tester.tap(find.text('Weekly activity'));
    await tester.pumpAndSettle();
    expect(find.text('Show as table'), findsOneWidget);

    tester.view.reset();
    tester.platformDispatcher.clearTextScaleFactorTestValue();
  });
}
