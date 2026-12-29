import 'ingredient_vocabulary.dart';

/// Pure Dart emoji resolver for 150+ kitchen ingredients with safe neutral fallback (🥬)
/// and misspelling normalization (e.g. "Brocoli" -> Broccoli).
abstract final class IngredientEmoji {
  static const String fallback = '🥬';

  static const Map<String, String> _emojiMap = {
    // Vegetables (only items with unique, matching emojis; mismatches use assets/ingredients/<id>.png)
    'tomato': '🍅',
    'onion': '🧅',
    'potato': '🥔',
    'carrot': '🥕',
    'garlic': '🧄',
    'ginger': '🫚',
    'bell pepper': '🫑',
    'capsicum': '🫑',
    'broccoli': '🥦',
    'cucumber': '🥒',
    'eggplant': '🍆',
    'brinjal': '🍆',
    'green chili': '🌶️',
    'chili': '🌶️',
    'mushroom': '🍄',
    'corn': '🌽',
    'sweet potato': '🍠',
    'peas': '🫛',
    'green peas': '🫛',
    'curry leaves': '🍃',
    'coriander': '🌿',
    'cilantro': '🌿',
    'mint': '🌱',

    // Fruits
    'apple': '🍎',
    'banana': '🍌',
    'lemon': '🍋',
    'lime': '🍋',
    'orange': '🍊',
    'mango': '🥭',
    'grapes': '🍇',
    'pineapple': '🍍',
    'strawberry': '🍓',
    'kiwi': '🥝',
    'grape': '🍇',
    'watermelon': '🍉',
    'coconut': '🥥',
    'avocado': '🥑',

    // Dairy & Eggs (unique matches only)
    'milk': '🥛',
    'cheese': '🧀',
    'butter': '🧈',
    'egg': '🥚',

    // Grains & Staples (unique matches only)
    'rice': '🍚',
    'cooked rice': '🍚',
    'wheat': '🌾',
    'bread': '🍞',
    'pasta': '🍝',
    'noodles': '🍜',
    'oats': '🥣',

    // Pulses & Lentils (unique matches only)
    'beans': '🫘',

    // Proteins
    'chicken': '🍗',
    'mutton': '🍖',
    'fish': '🐟',
    'crab': '🦀',
    'squid': '🦑',
    'prawn': '🍤',
    'prawns': '🍤',
    'shrimp': '🍤',

    // Oils & Condiments (unique matches only; powders & oil use assets/ingredients/<id>.png)
    'salt': '🧂',
    'honey': '🍯',
  };

  /// Returns an emoji representation for the ingredient.
  /// Normalizes misspellings and aliases (e.g. "Brocoli" -> "broccoli" -> 🥦).
  static String forIngredient(String name) {
    if (name.trim().isEmpty) return fallback;

    var cleaned = name.trim().toLowerCase();

    // Misspelling normalization
    if (cleaned == 'brocoli' || cleaned == 'brocolli' || cleaned == 'brocili') {
      cleaned = 'broccoli';
    } else if (cleaned == 'tomoto' || cleaned == 'tometo') {
      cleaned = 'tomato';
    } else if (cleaned == 'poteto' || cleaned == 'patato') {
      cleaned = 'potato';
    }

    // Try direct map
    if (_emojiMap.containsKey(cleaned)) {
      return _emojiMap[cleaned]!;
    }

    // Try canonical resolution
    final canonical = IngredientVocabulary.resolve(cleaned);
    if (_emojiMap.containsKey(canonical)) {
      return _emojiMap[canonical]!;
    }

    // Partial substring match
    for (final entry in _emojiMap.entries) {
      if (cleaned.contains(entry.key) || entry.key.contains(cleaned)) {
        return entry.value;
      }
    }

    return fallback;
  }

  /// Alias for backward compatibility
  static String get(String name) => forIngredient(name);
}
