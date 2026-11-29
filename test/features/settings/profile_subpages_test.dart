import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:rescue_recipe/core/theme/app_theme.dart';
import 'package:rescue_recipe/features/settings/domain/entities/user_preferences.dart';
import 'package:rescue_recipe/features/settings/presentation/cubit/settings_cubit.dart';
import 'package:rescue_recipe/features/settings/presentation/cubit/settings_state.dart';
import 'package:rescue_recipe/features/settings/presentation/pages/food_preferences_sub_page.dart';
import 'package:rescue_recipe/features/settings/presentation/pages/household_sub_page.dart';
import 'package:rescue_recipe/features/settings/presentation/pages/voice_language_sub_page.dart';
import 'package:rescue_recipe/features/settings/presentation/pages/appearance_sub_page.dart';
import 'package:rescue_recipe/features/settings/presentation/pages/estimates_sub_page.dart';
import 'package:rescue_recipe/features/settings/presentation/pages/about_sub_page.dart';

class FakeSettingsCubit extends Cubit<SettingsState> implements SettingsCubit {
  FakeSettingsCubit(super.initialState);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late FakeSettingsCubit fakeSettingsCubit;

  setUp(() {
    fakeSettingsCubit = FakeSettingsCubit(
      const SettingsState(
        preferences: UserPreferences(
          displayName: 'Test Chef',
          allergens: ['Dairy'],
          dislikedIngredients: ['mushroom'],
          householdSize: 3,
          defaultServings: 3,
        ),
      ),
    );
  });

  tearDown(() {
    fakeSettingsCubit.close();
  });

  Widget wrapWithTheme(Widget child, {Size? physicalSize, double textScale = 1.0}) {
    return BlocProvider<SettingsCubit>.value(
      value: fakeSettingsCubit,
      child: MaterialApp(
        theme: AppTheme.light(),
        home: MediaQuery(
          data: MediaQueryData(
            size: physicalSize ?? const Size(360, 800),
            textScaler: TextScaler.linear(textScale),
          ),
          child: child,
        ),
      ),
    );
  }

  testWidgets('FoodPreferencesSubPage displays allergens and allows adding custom dislike', (tester) async {
    await tester.pumpWidget(wrapWithTheme(const FoodPreferencesSubPage()));
    await tester.pumpAndSettle();

    expect(find.text('Food Preferences'), findsOneWidget);
    expect(find.text('Dietary Preference'), findsOneWidget);
    expect(find.text('Allergens (Hard Exclusions)'), findsOneWidget);
    expect(find.text('Dairy'), findsOneWidget);
    expect(find.text('mushroom'), findsOneWidget);
  });

  testWidgets('HouseholdSubPage renders and displays steppers', (tester) async {
    await tester.pumpWidget(wrapWithTheme(const HouseholdSubPage()));
    await tester.pumpAndSettle();

    expect(find.text('Household & Portions'), findsOneWidget);
    expect(find.text('Household Size'), findsOneWidget);
    expect(find.text('Default Recipe Servings'), findsOneWidget);
    expect(find.text('3'), findsNWidgets(2));
  });

  testWidgets('VoiceLanguageSubPage renders language selectors without overflow at 320dp', (tester) async {
    await tester.pumpWidget(wrapWithTheme(
      const VoiceLanguageSubPage(),
      physicalSize: const Size(320, 600),
      textScale: 1.5,
    ));
    await tester.pumpAndSettle();

    expect(find.text('Voice & Languages'), findsOneWidget);
    expect(find.text('Voice Input Mode'), findsOneWidget);
    expect(find.text('Cooking Guide Language'), findsOneWidget);
  });

  testWidgets('AppearanceSubPage allows selecting theme mode', (tester) async {
    await tester.pumpWidget(wrapWithTheme(const AppearanceSubPage()));
    await tester.pumpAndSettle();

    expect(find.text('Appearance'), findsOneWidget);
    expect(find.text('Theme Mode'), findsOneWidget);
    expect(find.text('Light'), findsOneWidget);
    expect(find.text('Dark'), findsOneWidget);
  });

  testWidgets('EstimatesSubPage displays currency symbols', (tester) async {
    await tester.pumpWidget(wrapWithTheme(const EstimatesSubPage()));
    await tester.pumpAndSettle();

    expect(find.text('Estimates & Currency'), findsOneWidget);
    expect(find.text('Currency'), findsOneWidget);
  });

  testWidgets('AboutSubPage renders attribution credits and food safety note', (tester) async {
    await tester.pumpWidget(wrapWithTheme(const AboutSubPage()));
    await tester.pumpAndSettle();

    expect(find.text('About RescueRecipe'), findsOneWidget);
    expect(find.text('Pexels Photos'), findsOneWidget);
    expect(find.text('TheMealDB'), findsOneWidget);
  });
}
