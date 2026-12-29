import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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

class _FakeRecipeAssetBundle extends CachingAssetBundle {
  _FakeRecipeAssetBundle(this.paths);
  final Set<String> paths;

  @override
  Future<ByteData> load(String key) async {
    if (paths.contains(key)) {
      return ByteData(8);
    }
    throw FlutterError('Asset not found: $key');
  }
}

void main() {
  group('V1 Recipe Photo Pipeline Tests', () {
    test('Asset-first loading returns bundled assets/recipes/<recipeId>.webp before network', () async {
      var networkCalled = false;
      final client = MockClient((_) async {
        networkCalled = true;
        return http.Response('Not found', 404);
      });

      final resolver = MediaResolverImpl(
        config: const AppConfig(
          geminiApiKey: '',
          geminiModel: 'gemini-1.5-flash',
          pexelsApiKey: 'test_key',
        ),
        client: client,
        assetBundle: _FakeRecipeAssetBundle({'assets/recipes/offline_2.webp'}),
      );

      final result = await resolver.resolveRecipeMedia(
        recipeId: 'offline_2',
        recipeTitle: 'Potato Onion Hash',
      );

      expect(networkCalled, isFalse);
      expect(result?.sourceType, MediaSourceType.asset);
      expect(result?.url, 'asset:assets/recipes/offline_2.webp');
    });

    test('Cache version invalidation drops old Wikipedia-sourced entries', () async {
      final dir = await Directory.systemTemp.createTemp('rr_v1_cache_inv_');
      Hive.init(dir.path);
      final box = await Hive.openBox<String>('media_v1_cache_inv');
      addTearDown(() async {
        await box.close();
        await Hive.close();
        if (dir.existsSync()) dir.deleteSync(recursive: true);
      });

      // Seed legacy v1/v2/v3 Wikipedia entries
      for (final oldKey in [
        'recipe_offline_2_potato_onion_hash',
        'recipe_v2_offline_2_potato_onion_hash',
        'recipe_v3_offline_2_potato_onion_hash',
      ]) {
        await box.put(
          oldKey,
          jsonEncode({
            'url': 'https://upload.wikimedia.org/wrong_pan.jpg',
            'source': MediaSourceType.wikipedia.name,
            'expiry': DateTime.now().add(const Duration(days: 10)).toIso8601String(),
          }),
        );
      }

      final resolver = MediaResolverImpl(
        config: const AppConfig(geminiApiKey: '', geminiModel: 'gemini-1.5-flash'),
        client: MockClient((_) async => http.Response('Not found', 404)),
        cacheBox: box,
        assetBundle: _FakeRecipeAssetBundle({}),
      );

      final result = await resolver.resolveRecipeMedia(
        recipeId: 'offline_2',
        recipeTitle: 'Potato Onion Hash',
        allowAiIllustration: false,
      );
      expect(result, isNull);
    });

    test('Scoring picks high-res plated food photo and rejects person, market, and low-res candidates', () async {
      final client = MockClient((request) async {
        if (request.url.host == 'api.pexels.com') {
          return http.Response(
            jsonEncode({
              'photos': [
                {
                  'alt': 'Woman chef cooking potato hash in market',
                  'width': 1600,
                  'height': 1000,
                  'photographer': 'Chef',
                  'src': {'large2x': 'https://images.pexels.com/person_market.jpg'},
                },
                {
                  'alt': 'Crispy plated potato onion hash',
                  'width': 600,
                  'height': 400,
                  'photographer': 'LowRes',
                  'src': {'large': 'https://images.pexels.com/low_res.jpg'},
                },
                {
                  'alt': 'Crispy plated potato onion hash served in skillet',
                  'width': 1600,
                  'height': 1000,
                  'photographer': 'Asha',
                  'src': {'large2x': 'https://images.pexels.com/good_hash.jpg'},
                },
              ],
            }),
            200,
          );
        }
        return http.Response('Not found', 404);
      });

      final resolver = MediaResolverImpl(
        config: const AppConfig(
          geminiApiKey: '',
          geminiModel: 'gemini-1.5-flash',
          pexelsApiKey: 'test_key',
        ),
        client: client,
        assetBundle: _FakeRecipeAssetBundle({}),
      );

      final result = await resolver.resolveRecipeMedia(
        recipeId: 'offline_2',
        recipeTitle: 'Potato Onion Hash',
        mainIngredient: 'potato',
      );
      expect(result, isNotNull);
      expect(result!.sourceType, MediaSourceType.pexels);
      expect(result.url, 'https://images.pexels.com/good_hash.jpg');
      expect(result.shortPillLabel, 'Pexels');
    });

    test('Generic alt text is rejected', () {
      expect(
        MediaResolverImpl.scoreStockCandidate(
          alt: 'Delicious dinner meal on restaurant table plate bowl',
          dishTitle: 'Potato Onion Hash',
          mainIngredient: 'potato',
          width: 1600,
          height: 1000,
        ),
        equals(0),
      );
    });

    test('Two recipes never share a URL in the same pool', () async {
      final client = MockClient((request) async {
        if (request.url.host == 'api.pexels.com') {
          return http.Response(
            jsonEncode({
              'photos': [
                {
                  'alt': 'Crispy plated potato dish',
                  'width': 1600,
                  'height': 1000,
                  'photographer': 'Chef 1',
                  'src': {'large2x': 'https://images.pexels.com/shared_potato.jpg'},
                },
                {
                  'alt': 'Spiced potato poriyal dish served',
                  'width': 1600,
                  'height': 1000,
                  'photographer': 'Chef 2',
                  'src': {'large2x': 'https://images.pexels.com/poriyal_unique.jpg'},
                },
              ],
            }),
            200,
          );
        }
        return http.Response('Not found', 404);
      });

      final resolver = MediaResolverImpl(
        config: const AppConfig(
          geminiApiKey: '',
          geminiModel: 'gemini-1.5-flash',
          pexelsApiKey: 'test_key',
        ),
        client: client,
        assetBundle: _FakeRecipeAssetBundle({}),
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

    test('Wikipedia is never used for recipe photos', () async {
      var wikiCalled = false;
      final client = MockClient((request) async {
        if (request.url.host == 'en.wikipedia.org') {
          wikiCalled = true;
          return http.Response(
            jsonEncode({
              'title': 'Potato Onion Hash',
              'description': 'Food dish',
              'thumbnail': {'source': 'https://upload.wikimedia.org/wiki_hash.jpg'},
            }),
            200,
          );
        }
        return http.Response('Not found', 404);
      });

      final resolver = MediaResolverImpl(
        config: const AppConfig(geminiApiKey: '', geminiModel: 'gemini-1.5-flash'),
        client: client,
        assetBundle: _FakeRecipeAssetBundle({}),
      );

      final result = await resolver.resolveRecipeMedia(
        recipeId: 'offline_2',
        recipeTitle: 'Potato Onion Hash',
        allowAiIllustration: false,
      );
      expect(wikiCalled, isFalse);
      expect(result, isNull);
    });

    test('Missing stock keys fall through to AI dish photo, then DishArt when AI disabled', () async {
      // Tiny 1x1 PNG base64
      const tinyPngB64 =
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+ip1sAAAAASUVORK5CYII=';

      final client = MockClient((request) async {
        if (request.url.host == 'generativelanguage.googleapis.com') {
          return http.Response(
            jsonEncode({
              'candidates': [
                {
                  'content': {
                    'parts': [
                      {
                        'inlineData': {'mimeType': 'image/png', 'data': tinyPngB64}
                      }
                    ]
                  }
                }
              ]
            }),
            200,
          );
        }
        return http.Response('Not found', 404);
      });

      final resolver = MediaResolverImpl(
        config: const AppConfig(
          geminiApiKey: 'test_gemini',
          geminiModel: 'gemini-1.5-flash',
          geminiImageModel: 'gemini-nano-banana-2.1',
        ),
        client: client,
        assetBundle: _FakeRecipeAssetBundle({}),
      );

      final aiResult = await resolver.resolveRecipeMedia(
        recipeId: 'offline_6',
        recipeTitle: 'Quick Onion Tomato Chutney',
        allowAiIllustration: true,
      );
      expect(aiResult, isNotNull);
      expect(aiResult!.isAiGenerated, isTrue);
      expect(aiResult.creditText, 'AI-generated image');
      expect(aiResult.shortPillLabel, 'AI-generated');

      final artResult = await resolver.resolveRecipeMedia(
        recipeId: 'offline_7',
        recipeTitle: 'Spiced Potato Poriyal',
        allowAiIllustration: false,
      );
      expect(artResult, isNull);
    });

    test('Change photo cycles through scored candidates and DishArt and persists choice', () async {
      final dir = await Directory.systemTemp.createTemp('rr_v1_cycle_');
      Hive.init(dir.path);
      final box = await Hive.openBox<String>('media_v1_cycle');
      addTearDown(() async {
        await box.close();
        await Hive.close();
        if (dir.existsSync()) dir.deleteSync(recursive: true);
      });

      final client = MockClient((request) async {
        if (request.url.host == 'api.pexels.com') {
          return http.Response(
            jsonEncode({
              'photos': [
                {
                  'alt': 'Plated potato onion hash dish',
                  'width': 1600,
                  'height': 1000,
                  'photographer': 'One',
                  'src': {'large2x': 'https://images.pexels.com/hash_1.jpg'},
                },
                {
                  'alt': 'Potato onion hash skillet served',
                  'width': 1500,
                  'height': 1000,
                  'photographer': 'Two',
                  'src': {'large2x': 'https://images.pexels.com/hash_2.jpg'},
                },
              ],
            }),
            200,
          );
        }
        return http.Response('Not found', 404);
      });

      final resolver = MediaResolverImpl(
        config: const AppConfig(
          geminiApiKey: '',
          geminiModel: 'gemini-1.5-flash',
          pexelsApiKey: 'test_key',
        ),
        client: client,
        cacheBox: box,
        assetBundle: _FakeRecipeAssetBundle({}),
      );

      final first = await resolver.resolveRecipeMedia(
        recipeId: 'offline_2',
        recipeTitle: 'Potato Onion Hash',
      );
      expect(first?.url, 'https://images.pexels.com/hash_1.jpg');

      final second = await resolver.cycleRecipePhoto(
        recipeId: 'offline_2',
        recipeTitle: 'Potato Onion Hash',
      );
      expect(second?.url, 'https://images.pexels.com/hash_2.jpg');

      // Persisted choice survives resolveRecipeMedia
      final persisted = await resolver.resolveRecipeMedia(
        recipeId: 'offline_2',
        recipeTitle: 'Potato Onion Hash',
      );
      expect(persisted?.url, 'https://images.pexels.com/hash_2.jpg');

      // Next cycle lands on DishArt (null)
      final art = await resolver.cycleRecipePhoto(
        recipeId: 'offline_2',
        recipeTitle: 'Potato Onion Hash',
      );
      expect(art, isNull);
    });

    test('Pixabay search includes image_type=photo and category=food', () async {
      Uri? pixabayApiUri;
      final client = MockClient((req) async {
        if (req.url.path == '/api/') {
          pixabayApiUri = req.url;
          return http.Response(
            jsonEncode({
              'hits': [
                {
                  'largeImageURL': 'https://pixabay.com/get/potato_hash.jpg',
                  'tags': 'potato onion hash dish',
                  'imageWidth': 1280,
                  'imageHeight': 800,
                  'user': 'chef',
                  'pageURL': 'https://pixabay.com/photos/123/',
                },
              ],
            }),
            200,
          );
        }
        return http.Response.bytes(const [1, 2, 3, 4], 200);
      });

      final resolver = MediaResolverImpl(
        config: const AppConfig(
          geminiApiKey: '',
          geminiModel: 'gemini-1.5-flash',
          pixabayApiKey: 'test_pixabay_key',
        ),
        client: client,
        assetBundle: _FakeRecipeAssetBundle({}),
      );

      final res = await resolver.resolveRecipeMedia(
        recipeId: 'offline_2',
        recipeTitle: 'Potato Onion Hash',
      );

      expect(pixabayApiUri, isNotNull);
      expect(pixabayApiUri!.queryParameters['image_type'], 'photo');
      expect(pixabayApiUri!.queryParameters['category'], 'food');
      expect(res?.sourceType, MediaSourceType.pixabay);
      expect(res?.creditText, 'Images from Pixabay');
    });

    test('resolveIngredientMedia searches "<english name> vegetable" or "<english name> fruit" even for Tamil/Hindi names',
        () async {
      final queries = <String>[];
      final client = MockClient((req) async {
        if (req.url.path == '/api/') {
          final q = req.url.queryParameters['q'] ?? '';
          queries.add(q);
          return http.Response(
            jsonEncode({
              'hits': [
                {
                  'webformatURL': 'https://pixabay.com/get/${q.replaceAll(' ', '_')}.jpg',
                  'tags': q,
                  'imageWidth': 640,
                  'imageHeight': 420,
                  'user': 'chef',
                  'pageURL': 'https://pixabay.com/photos/1/',
                },
              ],
            }),
            200,
          );
        }
        return http.Response.bytes(const [1, 2, 3, 4], 200);
      });

      final resolver = MediaResolverImpl(
        config: const AppConfig(
          geminiApiKey: '',
          geminiModel: 'gemini-1.5-flash',
          pixabayApiKey: 'test_pixabay_key',
        ),
        client: client,
        assetBundle: _FakeRecipeAssetBundle({}),
      );

      // Tamil alias "thakkali" -> English "tomato vegetable"
      await resolver.resolveIngredientMedia(ingredientName: 'thakkali');
      // Fruit -> "apple fruit"
      await resolver.resolveIngredientMedia(ingredientName: 'apple');

      expect(queries, contains('tomato vegetable'));
      expect(queries, contains('apple fruit'));
    });
  });

  testWidgets('RescueRecipeCard renders 16:9 photo, gradient title, chips, View recipe & Start cooking buttons, and Images from Pixabay',
      (tester) async {
    tester.view.physicalSize = const Size(320, 760);
    tester.view.devicePixelRatio = 1.0;
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    final ranked = RescueFirstRanker.rank(
      recipes: [OfflineRecipeSource.recipes[1]], // Potato Onion Hash
      inventory: const [],
      dietPreference: DietTag.none,
    ).first;

    var openedDetail = false;

    // 1. Neutral placeholder when no photo found, with View recipe & Start cooking buttons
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
              onView: () => openedDetail = true,
              onStartCooking: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(DishArt), findsOneWidget);
    expect(find.text('Illustration'), findsNothing);
    expect(find.text('View recipe'), findsOneWidget);
    expect(find.text('Start cooking'), findsOneWidget);
    expect(tester.takeException(), isNull);

    for (final widget in tester.widgetList<Text>(find.byType(Text))) {
      expect(widget.overflow, isNot(TextOverflow.ellipsis),
          reason: 'Text "${widget.data}" must not use ellipsis');
    }

    await tester.tap(find.text('Potato Onion Hash'));
    expect(openedDetail, isTrue);

    // 2. Pixabay credit shown when Pixabay result appears
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: RescueRecipeCard(
              ranked: ranked,
              photoUrl: 'https://pixabay.com/get/potato_hash.jpg',
              photoCredit: 'Images from Pixabay',
              badgeLabel: "Today's rescue mission",
              featured: true,
              onView: () {},
              onStartCooking: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Images from Pixabay'), findsOneWidget);
    expect(find.text('View recipe'), findsOneWidget);
    expect(find.text('Start cooking'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('RescueMissionHeroCard renders side-by-side buttons at 320dp & 2.0 text scale across en/ta/hi',
      (tester) async {
    final ranked = RescueFirstRanker.rank(
      recipes: [OfflineRecipeSource.recipes.first],
      inventory: const [],
      dietPreference: DietTag.none,
    ).first;

    for (final code in ['en', 'ta', 'hi']) {
      tester.view.physicalSize = const Size(320, 760);
      tester.view.devicePixelRatio = 1.0;
      tester.platformDispatcher.textScaleFactorTestValue = 2.0;

      await tester.pumpWidget(
        MaterialApp(
          locale: Locale(code),
          theme: AppTheme.light(locale: Locale(code)),
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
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
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(tester.takeException(), isNull, reason: 'Overflow for locale=$code');
    }

    tester.view.reset();
    tester.platformDispatcher.clearTextScaleFactorTestValue();
  });
}
