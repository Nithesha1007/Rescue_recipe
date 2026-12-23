import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:rescue_recipe/core/config/app_config.dart';
import 'package:rescue_recipe/core/theme/app_theme.dart';
import 'package:rescue_recipe/features/recipes/data/datasources/offline_recipe_source.dart';
import 'package:rescue_recipe/features/recipes/data/services/media_resolver_impl.dart';
import 'package:rescue_recipe/features/recipes/domain/entities/diet_tag.dart';
import 'package:rescue_recipe/features/recipes/domain/services/media_resolver.dart';
import 'package:rescue_recipe/features/recipes/domain/utils/rescue_first_ranker.dart';
import 'package:rescue_recipe/features/recipes/presentation/pages/rescue_recipe_card.dart';
import 'package:rescue_recipe/features/recipes/presentation/widgets/dish_art.dart';
import 'package:rescue_recipe/features/recipes/presentation/widgets/rescue_mission_hero_card.dart';
import 'package:rescue_recipe/l10n/app_localizations.dart';

class _FakeRecipeAssetBundle extends CachingAssetBundle {
  _FakeRecipeAssetBundle(this.existingAssets);
  final Set<String> existingAssets;

  @override
  Future<ByteData> load(String key) async {
    if (existingAssets.contains(key)) {
      return ByteData.sublistView(Uint8List.fromList([1, 2, 3, 4]));
    }
    throw FlutterError('Asset not found: $key');
  }
}

void main() {
  group('U5 & U3 MediaResolver Chain Tests', () {
    test('Pexels hit returns photo and credit when alt passes relevance gate', () async {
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

      final result = await resolver.resolveRecipeMedia(
        recipeId: 'r_soup',
        recipeTitle: 'Tomato Soup',
      );
      expect(result, isNotNull);
      expect(result!.sourceType, MediaSourceType.pexels);
      expect(result.creditText, 'Photo: Asha / Pexels');
    });

    test('Relevance gate rejects generic alt text and illustration/vector/text', () {
      expect(
        MediaResolverImpl.isRelevantAlt(
          'Indian thali plate dinner meal bowl',
          dishTitle: 'Potato Onion Hash',
          mainIngredient: 'potato',
        ),
        isFalse,
      );
      expect(
        MediaResolverImpl.isRelevantAlt(
          'Potato hash illustration vector',
          dishTitle: 'Potato Onion Hash',
          mainIngredient: 'potato',
        ),
        isFalse,
      );
      expect(
        MediaResolverImpl.isRelevantAlt(
          'Crispy skillet potato onion hash',
          dishTitle: 'Potato Onion Hash',
          mainIngredient: 'potato',
        ),
        isTrue,
      );
    });

    test('Two recipes never share a URL in the same pool', () async {
      final client = MockClient((request) async {
        if (request.url.host == 'api.pexels.com') {
          return http.Response(
            jsonEncode({
              'photos': [
                {
                  'alt': 'Potato dish',
                  'photographer': 'Chef 1',
                  'src': {'medium': 'https://images.pexels.com/shared_potato.jpg'},
                },
                {
                  'alt': 'Spiced potato poriyal',
                  'photographer': 'Chef 2',
                  'src': {'medium': 'https://images.pexels.com/poriyal_unique.jpg'},
                },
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
      final usedUrls = <String>{};

      final first = await resolver.resolveRecipeMedia(
        recipeId: 'offline_2',
        recipeTitle: 'Potato Onion Hash',
        mainIngredient: 'potato',
        usedUrls: usedUrls,
      );
      final second = await resolver.resolveRecipeMedia(
        recipeId: 'offline_7',
        recipeTitle: 'Spiced Potato Poriyal',
        mainIngredient: 'potato',
        usedUrls: usedUrls,
      );

      expect(first?.url, 'https://images.pexels.com/shared_potato.jpg');
      expect(second?.url, 'https://images.pexels.com/poriyal_unique.jpg');
      expect(first?.url, isNot(equals(second?.url)));
    });

    test('Asset-first loading returns bundled assets/recipes/<recipeId>.jpg before network', () async {
      var networkCalled = false;
      final client = MockClient((_) async {
        networkCalled = true;
        return http.Response('Not found', 404);
      });

      final resolver = MediaResolverImpl(
        config: const AppConfig(geminiApiKey: '', geminiModel: 'gemini-1.5-flash', pexelsApiKey: 'test_key'),
        client: client,
        assetBundle: _FakeRecipeAssetBundle({'assets/recipes/offline_2.jpg'}),
      );

      final result = await resolver.resolveRecipeMedia(
        recipeId: 'offline_2',
        recipeTitle: 'Potato Onion Hash',
      );

      expect(networkCalled, isFalse);
      expect(result?.sourceType, MediaSourceType.asset);
      expect(result?.url, 'asset:assets/recipes/offline_2.jpg');
    });

    test('Cache key is scoped per recipeId so two recipes do not collide', () async {
      final dir = await Directory.systemTemp.createTemp('rr_media_cache_');
      Hive.init(dir.path);
      final box = await Hive.openBox<String>('media_cache_test');
      addTearDown(() async {
        await box.close();
        await Hive.close();
        if (dir.existsSync()) dir.deleteSync(recursive: true);
      });

      var callCount = 0;
      final client = MockClient((request) async {
        callCount++;
        return http.Response(
          jsonEncode({
            'photos': [
              {
                'alt': 'Potato dish $callCount',
                'photographer': 'Asha',
                'src': {'medium': 'https://images.pexels.com/photo_$callCount.jpg'},
              }
            ],
          }),
          200,
        );
      });

      final resolver = MediaResolverImpl(
        config: const AppConfig(geminiApiKey: '', geminiModel: 'gemini-1.5-flash', pexelsApiKey: 'test_key'),
        client: client,
        cacheBox: box,
      );

      await resolver.resolveRecipeMedia(
        recipeId: 'offline_2',
        recipeTitle: 'Potato Dish',
      );
      await resolver.resolveRecipeMedia(
        recipeId: 'offline_7',
        recipeTitle: 'Potato Dish',
      );

      expect(box.keys.any((k) => k.toString().contains('offline_2')), isTrue);
      expect(box.keys.any((k) => k.toString().contains('offline_7')), isTrue);
      expect(box.length, 2);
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

  testWidgets('RescueRecipeCard Art and Photo variants render cleanly at 320dp and textScale 1.2',
      (tester) async {
    tester.view.physicalSize = const Size(320, 760);
    tester.view.devicePixelRatio = 1.0;
    tester.platformDispatcher.textScaleFactorTestValue = 1.2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    final ranked = RescueFirstRanker.rank(
      recipes: [OfflineRecipeSource.recipes[1]], // Potato Onion Hash
      inventory: const [],
      dietPreference: DietTag.none,
    ).first;

    // 1. Art variant (photoUrl == null)
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: RescueRecipeCard(
              ranked: ranked,
              photoUrl: null,
              badgeLabel: 'Cook now',
              onView: () {},
              onStartCooking: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(DishArt), findsOneWidget);
    expect(find.text('Illustration'), findsOneWidget);
    expect(find.text('View recipe'), findsOneWidget);
    expect(find.text('Start cooking'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // 2. Photo variant with credit caption in dark mode
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: RescueRecipeCard(
              ranked: ranked,
              photoUrl: 'https://images.pexels.com/potato_hash.jpg',
              photoCredit: 'Photo: Asha / Pexels',
              badgeLabel: 'Best match',
              onView: () {},
              onStartCooking: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Photo: Asha / Pexels'), findsOneWidget);
    expect(tester.takeException(), isNull);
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
