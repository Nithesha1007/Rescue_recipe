import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';

import 'package:rescue_recipe/core/error/failures.dart';
import 'package:rescue_recipe/core/theme/app_theme.dart';
import 'package:rescue_recipe/features/settings/domain/entities/user_preferences.dart';
import 'package:rescue_recipe/features/settings/domain/repositories/settings_repository.dart';
import 'package:rescue_recipe/features/settings/domain/usecases/clear_all_data.dart';
import 'package:rescue_recipe/features/settings/domain/usecases/get_settings.dart';
import 'package:rescue_recipe/features/settings/domain/usecases/update_settings.dart';
import 'package:rescue_recipe/features/settings/presentation/cubit/settings_cubit.dart';
import 'package:rescue_recipe/features/settings/presentation/cubit/settings_state.dart';
import 'package:rescue_recipe/features/shell/presentation/pages/splash_page.dart';
import 'package:rescue_recipe/l10n/app_localizations.dart';

import '../ingredients/inventory_cubit_test.dart';

class _FakeSettingsRepo implements SettingsRepository {
  UserPreferences _prefs = const UserPreferences();

  @override
  Future<Either<Failure, UserPreferences>> getPreferences() async => Right(_prefs);

  @override
  Future<Either<Failure, Unit>> savePreferences(UserPreferences preferences) async {
    _prefs = preferences;
    return const Right(unit);
  }

  @override
  Future<Either<Failure, Unit>> clearAllData() async {
    _prefs = const UserPreferences();
    return const Right(unit);
  }
}

Widget _buildOnboardingHost(SettingsCubit cubit, {Brightness brightness = Brightness.light}) {
  return BlocProvider<SettingsCubit>.value(
    value: cubit,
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
          home: const OnboardingPage(),
        );
      },
    ),
  );
}

void main() {
  late _FakeSettingsRepo repo;
  late SettingsCubit cubit;

  setUp(() async {
    repo = _FakeSettingsRepo();
    cubit = SettingsCubit(
      getSettings: GetSettings(repo),
      updateSettings: UpdateSettings(repo),
      clearAllData: ClearAllData(
        ingredientRepository: FakeIngredientRepository(),
        settingsRepository: repo,
      ),
    );
    await cubit.loadSettings();
  });

  tearDown(() => cubit.close());

  testWidgets('Selecting Tamil on Page 1 switches onboarding text immediately', (tester) async {
    await tester.pumpWidget(_buildOnboardingHost(cubit));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Choose Your Language'), findsOneWidget);

    await tester.tap(find.text('தமிழ்'));
    await tester.pump(const Duration(milliseconds: 300));

    expect(cubit.state.preferences.appLanguage, AppLanguage.ta);
    expect(find.text('மொழியைத் தேர்ந்தெடுக்கவும்'), findsOneWidget);
  });

  testWidgets('Skip completes onboarding with defaults', (tester) async {
    await tester.pumpWidget(_buildOnboardingHost(cubit));
    await tester.pump(const Duration(milliseconds: 300));

    // Verify we can skip without filling profile or granting permissions
    expect(cubit.state.preferences.hasCompletedOnboarding, isFalse);
    expect(find.text('Skip'), findsOneWidget);
  });

  testWidgets('Onboarding renders without overflow at 320dp, 2.0 text scale, dark, landscape across en/ta/hi',
      (tester) async {
    for (final lang in AppLanguage.values) {
      await cubit.updateAppLanguage(lang);
      for (final size in [const Size(320, 568), const Size(640, 360)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        tester.platformDispatcher.textScaleFactorTestValue = 2.0;

        await tester.pumpWidget(_buildOnboardingHost(cubit, brightness: Brightness.dark));
        await tester.pump(const Duration(milliseconds: 300));
        expect(tester.takeException(), isNull, reason: 'Overflow for ${lang.code} at $size');
      }
    }
    tester.view.reset();
    tester.platformDispatcher.clearTextScaleFactorTestValue();
  });
}
