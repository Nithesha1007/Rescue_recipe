import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:rescue_recipe/core/config/app_config.dart';
import 'package:rescue_recipe/core/theme/app_theme.dart';
import 'package:rescue_recipe/features/recipes/data/datasources/offline_recipe_source.dart';
import 'package:rescue_recipe/features/recipes/data/services/media_resolver_impl.dart';
import 'package:rescue_recipe/features/recipes/domain/entities/diet_tag.dart';
import 'package:rescue_recipe/features/recipes/domain/services/media_resolver.dart';
import 'package:rescue_recipe/features/recipes/domain/utils/rescue_first_ranker.dart';
import 'package:rescue_recipe/features/recipes/presentation/widgets/rescue_mission_hero_card.dart';
import 'package:rescue_recipe/l10n/app_localizations.dart';

void main() {
  group('U5 MediaResolver Chain Tests', () {
    test('Pexels hit returns photo and credit when key is configured', () async {
      final client = MockClient((request) async {
        if (request.url.host == 'api.pexels.com') {
          return http.Response(
            jsonEncode({
              'photos': [
                {
                  'alt': 'Warm tomato soup bowl',
                  'photographer': 'Asha',
                  'photographer_url': 'https://pexels.com/@asha',
                  'src': {'medium': 'https://images.pexels.com/tomato_soup.jpg'},
                }
              ],
            }),
            200,
          );
        }
        return http.Response('Not found', 404);
      });

      final resolver = MediaResolverImpl(
        config: const AppConfig(geminiApiKey: '', geminiModel: 'gemini-1.5-flash', pexelsApiKey: 'test_key'),
        client: client,
      );

      final result = await resolver.resolveRecipeMedia(recipeTitle: 'Tomato Soup');
      expect(result, isNotNull);
      expect(result!.sourceType, MediaSourceType.pexels);
      expect(result.creditText, 'Photo by Asha on Pexels');
    });

    test('TheMealDB mismatch is rejected and Wikipedia non-food is rejected', () async {
      final client = MockClient((request) async {
        if (request.url.host == 'www.themealdb.com') {
          return http.Response(
            jsonEncode({
              'meals': [
                {
                  'strMeal': 'Chocolate Brownie',
                  'strMealThumb': 'https://themealdb.com/brownie.jpg',
                }
              ],
            }),
            200,
          );
        }
        if (request.url.host == 'en.wikipedia.org') {
          return http.Response(
            jsonEncode({
              'title': 'Mercury',
              'description': 'Chemical element and planet',
              'extract': 'Mercury is a heavy metal.',
              'thumbnail': {'source': 'https://wiki.org/mercury.jpg'},
            }),
            200,
          );
        }
        return http.Response('Not found', 404);
      });

      final resolver = MediaResolverImpl(
        config: const AppConfig(geminiApiKey: '', geminiModel: 'gemini-1.5-flash'),
        client: client,
      );

      final result = await resolver.resolveRecipeMedia(recipeTitle: 'Tomato Rasam');
      expect(result, isNull);
    });

    test('Offline / network exception returns null placeholder gracefully', () async {
      final client = MockClient((_) async => throw Exception('No network'));
      final resolver = MediaResolverImpl(
        config: const AppConfig(geminiApiKey: '', geminiModel: 'gemini-1.5-flash'),
        client: client,
      );

      final result = await resolver.resolveRecipeMedia(recipeTitle: 'Tomato Soup');
      expect(result, isNull);
    });
  });

  testWidgets('RescueMissionHeroCard renders side-by-side buttons at 320dp & 2.0 text scale across en/ta/hi',
      (tester) async {
    final ranked = RescueFirstRanker.rank(
      recipes: [OfflineRecipeSource.recipes.first],
      inventory: const [],
      dietPreference: DietTag.none,
    ).first;

    for (final locale in AppLocalizations.supportedLocales) {
      tester.view.physicalSize = const Size(320, 700);
      tester.view.devicePixelRatio = 1.0;
      tester.platformDispatcher.textScaleFactorTestValue = 2.0;

      await tester.pumpWidget(
        MaterialApp(
          locale: locale,
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          theme: AppTheme.dark(locale: locale),
          home: Scaffold(
            body: SingleChildScrollView(
              child: RescueMissionHeroCard(
                rankedRecipe: ranked,
                photoUrl: null,
                onViewRecipe: () {},
                onStartCooking: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'Overflow for ${locale.languageCode}');
    }
    tester.view.reset();
    tester.platformDispatcher.clearTextScaleFactorTestValue();
  });
}
