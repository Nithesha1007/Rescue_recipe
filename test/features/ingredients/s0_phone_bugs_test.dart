import 'package:flutter_test/flutter_test.dart';
import 'package:rescue_recipe/core/domain/ingredient_emoji.dart';
import 'package:rescue_recipe/core/domain/ingredient_vocabulary.dart';
import 'package:rescue_recipe/features/ingredients/domain/entities/ingredient.dart';

void main() {
  group('S0 Phone Bug Fixes Verification', () {
    test('Broccoli emoji resolves properly with typos and normalized name', () {
      expect(IngredientEmoji.forIngredient('broccoli'), '🥦');
      expect(IngredientEmoji.forIngredient('Brocoli'), '🥦');
      expect(IngredientEmoji.forIngredient('brocolli'), '🥦');
    });

    test('Safe neutral fallback emoji is 🥬 instead of 🧺', () {
      expect(IngredientEmoji.fallback, '🥬');
      expect(IngredientEmoji.forIngredient('unheard_random_thing_xyz'), '🥬');
    });

    test('Ingredient.quantityLabel always displays a unit', () {
      final item = Ingredient(
        id: '1',
        name: 'tomato',
        quantity: 2,
        addedAt: DateTime.now(),
      );
      expect(item.quantityLabel, '2 pcs');

      final rice = Ingredient(
        id: '2',
        name: 'rice',
        quantity: 1,
        addedAt: DateTime.now(),
      );
      expect(rice.quantityLabel, '1 kg');
    });

    test('Tamil script and Devanagari vocabulary resolve to canonical names', () {
      expect(IngredientVocabulary.resolve('தக்காளி'), 'tomato');
      expect(IngredientVocabulary.resolve('வெங்காயம்'), 'onion');
      expect(IngredientVocabulary.resolve('பூண்டு'), 'garlic');
      expect(IngredientVocabulary.resolve('टमाटर'), 'tomato');
      expect(IngredientVocabulary.resolve('प्याज'), 'onion');
      expect(IngredientVocabulary.resolve('आलू'), 'potato');
    });
  });
}
