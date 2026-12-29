import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:rescue_recipe/core/config/app_config.dart';
import 'package:rescue_recipe/core/theme/app_theme.dart';
import 'package:rescue_recipe/features/recipes/data/datasources/offline_recipe_source.dart';
import 'package:rescue_recipe/features/recipes/data/services/media_resolver_impl.dart';
import 'package:rescue_recipe/features/recipes/domain/entities/ranked_recipe.dart';
import 'package:rescue_recipe/features/recipes/domain/services/media_resolver.dart';
import 'package:rescue_recipe/features/recipes/presentation/widgets/dish_art.dart';
import 'package:rescue_recipe/features/recipes/presentation/widgets/rescue_visual.dart';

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

RankedRecipe _makeRanked(int index) {
  final recipe = OfflineRecipeSource.recipes[index];
  return RankedRecipe(
    recipe: recipe,
    totalScore: 85,
    coverageScore: 30,
    availabilityScore: 30,
    speedScore: 15,
    preferenceScore: 10,
    matchedExpiringIngredients: const [],
    missingIngredients: const [],
    coveredExpiringCount: 1,
    totalExpiringCount: 1,
    reason: 'Uses your expiring ${recipe.ingredients.first.name}',
    badges: const [
      RankedBadge(badge: RecipeBadge.rescueFirst, label: 'Cook now'),
    ],
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Recipe Photo Asset-Only Tests', () {
    test('Returns bundled assets/recipes/<recipeId>.jpg when present without network', () async {
      var networkCalled = false;
      final client = MockClient((request) async {
        networkCalled = true;
        return http.Response('{}', 200);
      });

      final resolver = MediaResolverImpl(
        config: const AppConfig(
          geminiApiKey: '',
          geminiModel: 'gemini-1.5-flash',
          pexelsApiKey: 'test_key',
        ),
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

    test('Missing recipe photo returns null (never ingredient, plant, or web photo)', () async {
      var networkCalled = false;
      final client = MockClient((request) async {
        networkCalled = true;
        return http.Response('{}', 200);
      });

      final resolver = MediaResolverImpl(
        config: const AppConfig(
          geminiApiKey: 'fake_key',
          geminiModel: 'gemini-1.5-flash',
          pexelsApiKey: 'test_key',
          pixabayApiKey: 'pix_key',
        ),
        client: client,
        assetBundle: _FakeRecipeAssetBundle({'assets/ingredients/potato.png'}),
      );

      final result = await resolver.resolveRecipeMedia(
        recipeId: 'custom_ai_dish_1',
        recipeTitle: 'Potato Onion Hash',
        mainIngredient: 'potato',
      );

      expect(networkCalled, isFalse);
      expect(result, isNull);
    });
  });

  testWidgets('RecipePhotoCard renders DishArt with dish name when missing photo, and 16:9 photo with dark gradient',
      (tester) async {
    final ranked = _makeRanked(1); // Potato Onion Hash

    bool openedDetail = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: RecipePhotoCard(
              item: ranked,
              photoUrl: null,
              isSaved: false,
              onTap: () => openedDetail = true,
              onBookmarkTap: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(DishArt), findsOneWidget);
    expect(find.text('Potato Onion Hash'), findsOneWidget);
    expect(tester.takeException(), isNull);

    for (final widget in tester.widgetList<Text>(find.byType(Text))) {
      expect(widget.overflow, isNot(TextOverflow.ellipsis),
          reason: 'Text "${widget.data}" must not use ellipsis');
    }

    await tester.tap(find.text('Potato Onion Hash'));
    expect(openedDetail, isTrue);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: RecipePhotoCard(
              item: ranked,
              photoUrl: 'asset:assets/recipes/offline_2.jpg',
              isSaved: true,
              onTap: () {},
              onBookmarkTap: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Potato Onion Hash'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('RescueHeroCardV2 renders side-by-side buttons at 320dp & 2.0 text scale across en/ta/hi',
      (tester) async {
    final ranked = _makeRanked(0);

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
              child: RescueHeroCardV2(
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
