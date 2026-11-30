import 'dart:convert';
import 'dart:io';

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
import 'package:rescue_recipe/features/settings/presentation/pages/voice_language_sub_page.dart';
import 'package:rescue_recipe/l10n/app_localizations.dart';

import '../features/ingredients/inventory_cubit_test.dart';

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

void main() {
  group('U2 Localization ARB & Safety Contracts', () {
    test('Every key in app_en.arb exists in app_ta.arb and app_hi.arb with matching placeholders', () {
      final enMap = jsonDecode(File('lib/l10n/app_en.arb').readAsStringSync()) as Map<String, dynamic>;
      final taMap = jsonDecode(File('lib/l10n/app_ta.arb').readAsStringSync()) as Map<String, dynamic>;
      final hiMap = jsonDecode(File('lib/l10n/app_hi.arb').readAsStringSync()) as Map<String, dynamic>;

      final enKeys = enMap.keys.where((k) => !k.startsWith('@')).toSet();
      final taKeys = taMap.keys.where((k) => !k.startsWith('@')).toSet();
      final hiKeys = hiMap.keys.where((k) => !k.startsWith('@')).toSet();

      expect(taKeys, containsAll(enKeys), reason: 'Missing keys in app_ta.arb: ${enKeys.difference(taKeys)}');
      expect(hiKeys, containsAll(enKeys), reason: 'Missing keys in app_hi.arb: ${enKeys.difference(hiKeys)}');

      final placeholderRegex = RegExp(r'\{([a-zA-Z0-9_]+)(?:,|\})');
      for (final key in enKeys) {
        final enPlaceholders = placeholderRegex
            .allMatches(enMap[key].toString())
            .map((m) => m.group(1)!)
            .toSet();
        final taPlaceholders = placeholderRegex
            .allMatches(taMap[key].toString())
            .map((m) => m.group(1)!)
            .toSet();
        final hiPlaceholders = placeholderRegex
            .allMatches(hiMap[key].toString())
            .map((m) => m.group(1)!)
            .toSet();

        expect(taPlaceholders, enPlaceholders, reason: 'Placeholder mismatch in ta for $key');
        expect(hiPlaceholders, enPlaceholders, reason: 'Placeholder mismatch in hi for $key');
      }
    });

    test('No ARB file claims food is safe or fresh', () {
      final forbidden = RegExp(
        r'\b(safe to eat|food is safe|still safe|guaranteed safe|is fresh|still fresh|completely fresh)\b',
        caseSensitive: false,
      );
      for (final path in ['lib/l10n/app_en.arb', 'lib/l10n/app_ta.arb', 'lib/l10n/app_hi.arb']) {
        final content = File(path).readAsStringSync();
        expect(forbidden.hasMatch(content), isFalse, reason: 'Forbidden safety/freshness claim in $path');
      }
    });

    testWidgets('Language switch updates screen without restart', (tester) async {
      final repo = _FakeSettingsRepo();
      final cubit = SettingsCubit(
        getSettings: GetSettings(repo),
        updateSettings: UpdateSettings(repo),
        clearAllData: ClearAllData(
          ingredientRepository: FakeIngredientRepository(),
          settingsRepository: repo,
        ),
      );
      await cubit.loadSettings();
      addTearDown(cubit.close);

      await tester.pumpWidget(
        BlocProvider<SettingsCubit>.value(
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
                theme: AppTheme.light(locale: locale),
                home: const VoiceLanguageSubPage(),
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('App Language'), findsWidgets);

      await tester.tap(find.text('தமிழ்'));
      await tester.pumpAndSettle();
      expect(find.text('ஆப் மொழி'), findsWidgets);

      await tester.tap(find.text('हिन्दी'));
      await tester.pumpAndSettle();
      expect(find.text('ऐप की भाषा'), findsWidgets);
    });
  });
}
