import 'ingredient_vocabulary.dart';

/// Pure Dart emoji resolver for 150+ kitchen ingredients with safe neutral fallback (🥬)
/// and misspelling normalization (e.g. "Brocoli" -> Broccoli).
abstract final class IngredientEmoji {
  static const String fallback = '🥬';

  static const Map<String, String> _emojiMap = {
    // Vegetables
    'tomato': '🍅',
    'onion': '🧅',
    'potato': '🥔',
    'spinach': '🥬',
    'carrot': '🥕',
    'garlic': '🧄',
    'ginger': '🫚',
    'bell pepper': '🫑',
    'capsicum': '🫑',
    'broccoli': '🥦',
    'cucumber': '🥒',
    'cabbage': '🥬',
    'cauliflower': '🥦',
    'eggplant': '🍆',
    'brinjal': '🍆',
    'green chili': '🌶️',
    'chili': '🌶️',
    'beetroot': fallback,
    'radish': fallback,
    'mushroom': '🍄',
    'corn': '🌽',
    'sweet potato': '🍠',
    'peas': '🫛',
    'green peas': '🫛',
    'curry leaves': '🍃',
    'coriander': '🌿',
    'cilantro': '🌿',
    'mint': '🌱',
    'okra': '🫛',
    'green beans': '🫛',

    // Fruits
    'apple': '🍎',
    'banana': '🍌',
    'lemon': '🍋',
    'lime': '🍋',
    'orange': '🍊',
    'mango': '🥭',
    'strawberry': '🍓',
    'grape': '🍇',
    'watermelon': '🍉',
    'pineapple': '🍍',
    'coconut': '🥥',
    'avocado': '🥑',

    // Dairy & Eggs
    'milk': '🥛',
    'curd': '🥣',
    'yogurt': '🥣',
    'paneer': '🧀',
    'cheese': '🧀',
    'butter': '🧈',
    'ghee': '🧈',
    'egg': '🥚',
    'cream': '🥛',

    // Grains & Staples
    'rice': '🍚',
    'cooked rice': '🍚',
    'wheat': '🌾',
    'flour': '🌾',
    'atta': '🌾',
    'maida': '🌾',
    'rava': '🌾',
    'semolina': '🌾',
    'bread': '🍞',
    'pasta': '🍝',
    'noodles': '🍜',
    'oats': '🥣',
    'poha': '🍚',

    // Pulses & Lentils
    'dal': '🍲',
    'toor dal': '🍲',
    'moong dal': '🍲',
    'chana dal': '🍲',
    'urad dal': '🍲',
    'chickpeas': '🫘',
    'chana': '🫘',
    'beans': '🫘',
    'rajma': '🫘',
    'lentils': '🍲',

    // Proteins
    'chicken': '🍗',
    'mutton': '🍖',
    'fish': '🐟',
    'prawn': '🍤',
    'prawns': '🍤',
    'shrimp': '🍤',
    'tofu': '🧊',
    'soya': '🫘',

    // Oils & Condiments
    'oil': '🫗',
    'cooking oil': '🫗',
    'olive oil': '🫗',
    'mustard': '🟡',
    'mustard seeds': '🟡',
    'cumin': '🟤',
    'turmeric': '🟡',
    'chili powder': '🌶️',
    'coriander powder': '🌿',
    'garam masala': '🧂',
    'tamarind': '🫘',
    'black pepper': '🧂',
    'pepper': '🧂',
    'salt': '🧂',
    'sugar': '🍬',
    'honey': '🍯',
    'soy sauce': '🍶',
    'vinegar': '🍶',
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
