import 'package:flutter_test/flutter_test.dart';
import 'package:rescue_recipe/features/recipes/data/datasources/offline_recipe_source.dart';
import 'package:rescue_recipe/features/recipes/domain/entities/diet_tag.dart';
import 'package:rescue_recipe/features/recipes/domain/utils/rescue_first_ranker.dart';
import 'package:rescue_recipe/features/settings/domain/entities/cuisine_tag.dart';
import 'package:rescue_recipe/features/voice/data/datasources/offline_ingredient_parser.dart';

void main() {
  group('R1 - Offline Multilingual Vocabulary and Parsing Tests', () {
    test('Parses English items with quantities and units', () {
      final items = OfflineIngredientParser.parse('3 kg tomatoes and 2 onions');
      expect(items.length, 2);
      expect(items[0].name, 'tomato');
      expect(items[0].quantity, 3.0);
      expect(items[0].unit, 'kg');
      expect(items[1].name, 'onion');
      expect(items[1].quantity, 2.0);
    });

    test('Parses Tamil script items', () {
      final items = OfflineIngredientParser.parse('தக்காளி மற்றும் வெங்காயம்');
      expect(items.length, 2);
      expect(items[0].name, 'tomato');
      expect(items[1].name, 'onion');
    });

    test('Parses Tanglish aliases and word numbers', () {
      final items = OfflineIngredientParser.parse('rendu thakkali and moonu vengayam');
      expect(items.length, 2);
      expect(items[0].name, 'tomato');
      expect(items[0].quantity, 2.0);
      expect(items[1].name, 'onion');
      expect(items[1].quantity, 3.0);
    });

    test('Parses Hindi Devanagari items and word numbers', () {
      final items = OfflineIngredientParser.parse('दो टमाटर और तीन प्याज');
      expect(items.length, 2);
      expect(items[0].name, 'tomato');
      expect(items[0].quantity, 2.0);
      expect(items[1].name, 'onion');
      expect(items[1].quantity, 3.0);
    });

    test('Parses Hinglish phonetic items with expiry phrases', () {
      final items = OfflineIngredientParser.parse('palak expiring tomorrow and aam');
      expect(items.length, 2);
      expect(items[0].name, 'spinach');
      expect(items[0].expiryPhrase, 'tomorrow');
      expect(items[1].name, 'mango');
    });

    test('Parses conversational filler prefixes in Tamil and Hindi cleanly', () {
      final itemsTa = OfflineIngredientParser.parse('enkitta irukku 2 urulai');
      expect(itemsTa.length, 1);
      expect(itemsTa[0].name, 'potato');
      expect(itemsTa[0].quantity, 2.0);

      final itemsHi = OfflineIngredientParser.parse('mere paas hai ek aloo');
      expect(itemsHi.length, 1);
      expect(itemsHi[0].name, 'potato');
      expect(itemsHi[0].quantity, 1.0);
    });
  });

  group('R1 - Pure Dart Instant Recipes Ranking', () {
    test('RescueFirstRanker immediately returns ranked recipes for confirmed inventory', () {
      final ranked = RescueFirstRanker.rank(
        recipes: OfflineRecipeSource.recipes,
        inventory: const [],
        dietPreference: DietTag.vegan,
        cuisinePreference: CuisineTag.any,
      );
      expect(ranked, isNotEmpty);
      expect(ranked.first.recipe.title, isNotEmpty);
    });
  });
}
