import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:hive/hive.dart';
import 'package:http/http.dart' as http;
import '../../../../core/config/app_config.dart';
import '../../../../core/domain/ingredient_vocabulary.dart';
import '../../../../core/utils/debug_logger.dart';
import '../../data/datasources/offline_recipe_source.dart';
import '../../domain/services/media_resolver.dart';

class MediaResolverImpl implements MediaResolver {
  MediaResolverImpl({
    required AppConfig config,
    http.Client? client,
    Box<String>? cacheBox,
    AssetBundle? assetBundle,
  })  : _config = config,
        _client = client ?? http.Client(),
        _cacheBox = cacheBox,
        _assetBundle = assetBundle;

  final AppConfig _config;
  final http.Client _client;
  final Box<String>? _cacheBox;
  final AssetBundle? _assetBundle;
  final Set<String> _assignedUrls = {};

  static const Set<String> _genericWords = {
    'food', 'dinner', 'meal', 'plate', 'thali', 'bowl', 'cuisine', 'dish',
    'recipe', 'quick', 'easy', 'simple', 'homestyle', 'spiced', 'rustic',
    'style', 'with', 'and', 'the', 'for', 'indian', 'south', 'north',
    'fresh', 'homemade', 'traditional',
  };

  static const List<String> _rejectAltWords = [
    'illustration', 'vector', 'drawing', 'logo', 'text', 'cartoon', 'clipart',
    'person', 'face', 'portrait', 'building', 'animal', 'car', 'clothing',
  ];

  static const List<String> _foodKeywords = [
    'dish', 'food', 'soup', 'curry', 'sauce', 'rice', 'bread', 'salad', 'snack',
    'chutney', 'pasta', 'cuisine', 'condiment', 'stew', 'fritter', 'beverage',
    'drink', 'dessert', 'sweet', 'pancake', 'noodle', 'vegetable', 'meat',
    'lentil', 'dal', 'roti', 'flatbread', 'pie', 'scramble', 'stir fry', 'hash'
  ];

  static const List<String> _ingredientKeywords = [
    'vegetable', 'fruit', 'spice', 'herb', 'grain', 'dairy', 'egg', 'meat',
    'fish', 'pulse', 'legume', 'food', 'plant', 'ingredient', 'flour', 'oil',
    'cheese', 'seed', 'condiment'
  ];

  @override
  Future<MediaResolutionResult?> resolveRecipeMedia({
    String? recipeId,
    required String recipeTitle,
    String? imageQuery,
    String? cuisine,
    String? mainIngredient,
    bool allowAiIllustration = false,
    Set<String>? usedUrls,
  }) async {
    final poolUrls = usedUrls ?? _assignedUrls;

    // 1. Bundled asset first: assets/recipes/<recipeId>.jpg
    if (recipeId != null && recipeId.trim().isNotEmpty) {
      final assetPath = 'assets/recipes/${recipeId.trim()}.jpg';
      try {
        await (_assetBundle ?? rootBundle).load(assetPath);
        return MediaResolutionResult(
          url: 'asset:$assetPath',
          sourceType: MediaSourceType.asset,
          altText: recipeTitle,
        );
      } catch (_) {}
    }

    final cleanedTitle = _cleanTitle(recipeTitle);
    final cuisineLower = cuisine?.trim().toLowerCase() ?? '';
    final isUsefulCuisine = cuisineLower.isNotEmpty &&
        cuisineLower != 'continental' &&
        cuisineLower != 'quick snacks';

    final candidates = <String>[
      if (cleanedTitle.isNotEmpty && isUsefulCuisine)
        '$cleanedTitle ${cuisine!.trim()}',
      if (cleanedTitle.isNotEmpty) cleanedTitle,
      if (imageQuery != null && imageQuery.trim().isNotEmpty) imageQuery.trim(),
      if (recipeTitle.trim().isNotEmpty) recipeTitle.trim(),
      if (mainIngredient != null && mainIngredient.trim().isNotEmpty)
        '${mainIngredient.trim()} $cleanedTitle'.trim(),
    ].fold<List<String>>([], (acc, q) {
      if (!acc.any((e) => e.toLowerCase() == q.toLowerCase())) acc.add(q);
      return acc;
    });

    final keyId = (recipeId != null && recipeId.trim().isNotEmpty)
        ? '${recipeId.trim()}_'
        : '';
    final cacheKey = 'recipe_$keyId${_normalizeKey(recipeTitle)}';

    // 2. Check Cache (per recipeId + normalized title)
    final cached = _getFromCache(cacheKey);
    if (cached != null) {
      if (cached.url.isEmpty) {
        return null;
      }
      if (!poolUrls.contains(cached.url)) {
        poolUrls.add(cached.url);
        return cached;
      }
    }

    bool anyNetworkError = false;

    for (final q in candidates) {
      // 3. Pexels API (strict relevance gate + pool uniqueness)
      if (_config.hasPexelsKey) {
        try {
          final pexelsResult = await _searchPexels(
            q,
            dishTitle: recipeTitle,
            mainIngredient: mainIngredient,
            usedUrls: poolUrls,
          );
          if (pexelsResult != null) {
            poolUrls.add(pexelsResult.url);
            _saveToCache(cacheKey, pexelsResult);
            return pexelsResult;
          }
        } catch (e) {
          anyNetworkError = true;
          DebugLogger.general('[MediaResolverTrace] stage=pexels query="$q" status=error reason="$e"');
        }
      }

      // 4. TheMealDB API (closeness gate + uniqueness)
      try {
        final mealDbResult = await _searchTheMealDb(q, usedUrls: poolUrls);
        if (mealDbResult != null) {
          poolUrls.add(mealDbResult.url);
          _saveToCache(cacheKey, mealDbResult);
          return mealDbResult;
        }
      } catch (e) {
        anyNetworkError = true;
        DebugLogger.general('[MediaResolverTrace] stage=theMealDb query="$q" status=error reason="$e"');
      }

      // 5. Wikipedia REST Summary API (food keyword gate + uniqueness)
      try {
        final wikiResult = await _searchWikipedia(
          q,
          dishTitle: recipeTitle,
          mainIngredient: mainIngredient,
          usedUrls: poolUrls,
        );
        if (wikiResult != null) {
          poolUrls.add(wikiResult.url);
          _saveToCache(cacheKey, wikiResult);
          return wikiResult;
        }
      } catch (e) {
        anyNetworkError = true;
        DebugLogger.general('[MediaResolverTrace] stage=wikipedia query="$q" status=error reason="$e"');
      }
    }

    // 6. AI Illustration (Optional, off by default)
    if (allowAiIllustration && _config.hasGeminiKey) {
      try {
        final aiResult = await _generateAiIllustration(
          cleanedTitle.isNotEmpty ? cleanedTitle : recipeTitle,
        );
        if (aiResult != null) {
          _saveToCache(cacheKey, aiResult);
          return aiResult;
        }
      } catch (e) {
        anyNetworkError = true;
      }
    }

    if (!anyNetworkError) {
      _saveNegativeCache(cacheKey);
    }
    return null;
  }

  @override
  Future<MediaResolutionResult?> resolveIngredientMedia({
    required String ingredientName,
  }) async {
    final cleanName = ingredientName.trim().toLowerCase();
    final cacheKey = 'ingredient_$cleanName';

    final cached = _getFromCache(cacheKey);
    if (cached != null) {
      if (cached.url.isEmpty) return null;
      return cached;
    }

    // 1. Pexels landscape photo (when PEXELS_API_KEY is configured)
    if (_config.hasPexelsKey) {
      try {
        final pexelsResult = await _searchPexelsIngredient(cleanName);
        if (pexelsResult != null) {
          _saveToCache(cacheKey, pexelsResult);
          return pexelsResult;
        }
      } catch (e) {
        DebugLogger.general('Pexels ingredient error: $e');
      }
    }

    // 2. Wikipedia for ingredient with ingredient-specific keyword gate
    try {
      final wikiResult = await _searchWikipediaIngredient(cleanName);
      if (wikiResult != null) {
        _saveToCache(cacheKey, wikiResult);
        return wikiResult;
      }
    } catch (e) {
      DebugLogger.general('Wikipedia ingredient error: $e');
    }

    // 3. TheMealDB ingredient search
    try {
      final mealDbUrl = 'https://www.themealdb.com/images/ingredients/${Uri.encodeComponent(cleanName)}.png';
      final head = await _client.head(Uri.parse(mealDbUrl)).timeout(const Duration(seconds: 4));
      if (head.statusCode == 200) {
        final res = MediaResolutionResult(
          url: mealDbUrl,
          sourceType: MediaSourceType.theMealDb,
        );
        _saveToCache(cacheKey, res);
        return res;
      }
    } catch (_) {}

    _saveNegativeCache(cacheKey);
    return null;
  }

  Future<MediaResolutionResult?> _searchPexelsIngredient(String ingredientName) async {
    final canonical = IngredientVocabulary.resolve(ingredientName).toLowerCase();
    final aliases = <String>{
      ingredientName.toLowerCase(),
      canonical,
    }.where((s) => s.isNotEmpty).toList();

    const rejectedAltTokens = [
      'illustration',
      'vector',
      'icon',
      'cartoon',
      'package',
      'text',
    ];

    final url = Uri.parse(
      'https://api.pexels.com/v1/search?query=${Uri.encodeComponent('$canonical vegetable food')}&orientation=landscape&per_page=5',
    );
    final response = await _client.get(
      url,
      headers: {'Authorization': _config.pexelsApiKey},
    ).timeout(const Duration(seconds: 5));

    if (response.statusCode != 200) return null;
    final json = jsonDecode(response.body) as Map<String, dynamic>;
    final photos = json['photos'] as List<dynamic>?;
    if (photos == null || photos.isEmpty) return null;

    for (final p in photos) {
      final width = (p['width'] as num?)?.toInt() ?? 0;
      if (width < 800) continue;
      final alt = (p['alt'] as String?)?.toLowerCase() ?? '';
      if (rejectedAltTokens.any((t) => alt.contains(t))) continue;
      if (!aliases.any((a) => alt.contains(a))) continue;

      final src = p['src'] as Map<String, dynamic>?;
      final photoUrl = src?['large'] as String? ?? src?['medium'] as String?;
      if (photoUrl != null && photoUrl.isNotEmpty) {
        return MediaResolutionResult(
          url: photoUrl,
          sourceType: MediaSourceType.pexels,
          photographer: p['photographer'] as String? ?? '',
          photographerUrl: p['photographer_url'] as String? ?? '',
          altText: alt,
        );
      }
    }
    return null;
  }

  @override
  Future<void> prefetchBundledRecipePhotos() async {
    for (final r in OfflineRecipeSource.recipes) {
      try {
        await resolveRecipeMedia(recipeTitle: r.title, imageQuery: r.imageQuery);
      } catch (_) {}
    }
  }

  // --- Helpers ---

  Future<MediaResolutionResult?> _searchPexels(
    String query, {
    required String dishTitle,
    String? mainIngredient,
    required Set<String> usedUrls,
  }) async {
    final url = Uri.parse(
      'https://api.pexels.com/v1/search?query=${Uri.encodeComponent(query)}&orientation=landscape&per_page=8',
    );
    final response = await _client.get(
      url,
      headers: {'Authorization': _config.pexelsApiKey},
    ).timeout(const Duration(seconds: 5));

    if (response.statusCode == 200) {
      final json = jsonDecode(response.body) as Map<String, dynamic>;
      final photos = json['photos'] as List<dynamic>?;
      if (photos != null && photos.isNotEmpty) {
        for (final p in photos) {
          final alt = (p['alt'] as String?)?.toLowerCase() ?? '';
          final photographer = p['photographer'] as String? ?? '';
          final photographerUrl = p['photographer_url'] as String? ?? '';
          final src = p['src'] as Map<String, dynamic>?;
          final mediumUrl = src?['medium'] as String? ?? src?['large'] as String?;

          if (mediumUrl != null &&
              !usedUrls.contains(mediumUrl) &&
              isRelevantAlt(alt, dishTitle: dishTitle, mainIngredient: mainIngredient)) {
            return MediaResolutionResult(
              url: mediumUrl,
              sourceType: MediaSourceType.pexels,
              photographer: photographer,
              photographerUrl: photographerUrl,
              altText: alt,
            );
          }
        }
      }
    }
    return null;
  }

  /// Checks whether [alt] contains at least one significant token from
  /// [dishTitle] or [mainIngredient] (excluding generic/stop words) and
  /// contains none of the rejected illustration/non-food tokens.
  static bool isRelevantAlt(
    String alt, {
    required String dishTitle,
    String? mainIngredient,
  }) {
    final lowerAlt = alt.toLowerCase();
    if (_rejectAltWords.any((w) => lowerAlt.contains(w))) {
      return false;
    }
    final tokens = <String>{
      ...dishTitle.toLowerCase().split(RegExp(r'[^a-z0-9]+')),
      if (mainIngredient != null)
        ...mainIngredient.toLowerCase().split(RegExp(r'[^a-z0-9]+')),
    }.where((t) => t.length >= 3 && !_genericWords.contains(t)).toList();

    if (tokens.isEmpty) return false;
    return tokens.any((t) => lowerAlt.contains(t));
  }

  String _normalizeKey(String title) =>
      title.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_');

  Future<MediaResolutionResult?> _searchTheMealDb(
    String query, {
    required Set<String> usedUrls,
  }) async {
    final url = Uri.parse(
      'https://www.themealdb.com/api/json/v1/1/search.php?s=${Uri.encodeComponent(query)}',
    );
    final response = await _client.get(url).timeout(const Duration(seconds: 5));
    if (response.statusCode == 200) {
      final json = jsonDecode(response.body) as Map<String, dynamic>;
      final meals = json['meals'] as List<dynamic>?;
      if (meals != null && meals.isNotEmpty) {
        for (final rawMeal in meals) {
          final meal = rawMeal as Map<String, dynamic>;
          final strMeal = (meal['strMeal'] as String?)?.toLowerCase() ?? '';
          final thumb = meal['strMealThumb'] as String?;
          if (thumb == null || thumb.isEmpty || usedUrls.contains(thumb)) {
            continue;
          }

          final queryTokens = query
              .toLowerCase()
              .split(RegExp(r'\s+'))
              .where((t) => t.length > 2 && !_genericWords.contains(t));
          final matches = queryTokens.any((t) => strMeal.contains(t));
          if (matches) {
            return MediaResolutionResult(
              url: thumb,
              sourceType: MediaSourceType.theMealDb,
              altText: meal['strMeal'] as String?,
            );
          }
        }
      }
    }
    return null;
  }

  Future<MediaResolutionResult?> _searchWikipedia(
    String query, {
    required String dishTitle,
    String? mainIngredient,
    required Set<String> usedUrls,
  }) async {
    final url = Uri.parse(
      'https://en.wikipedia.org/api/rest_v1/page/summary/${Uri.encodeComponent(query)}',
    );
    final response = await _client.get(
      url,
      headers: {'User-Agent': 'RescueRecipe/1.0 (contact@rescuerecipe.app)'},
    ).timeout(const Duration(seconds: 5));

    if (response.statusCode == 200) {
      final json = jsonDecode(response.body) as Map<String, dynamic>;
      final title = (json['title'] as String?)?.toLowerCase() ?? '';
      final description = (json['description'] as String?)?.toLowerCase() ?? '';
      final extract = (json['extract'] as String?)?.toLowerCase() ?? '';
      final thumbnail = json['thumbnail'] as Map<String, dynamic>?;
      final source = thumbnail?['source'] as String?;

      final combined = '$title $description $extract';
      final hasFoodKeyword = _foodKeywords.any((kw) => combined.contains(kw));
      final matchesDish = isRelevantAlt(
        '$title $description',
        dishTitle: dishTitle,
        mainIngredient: mainIngredient,
      );

      if (source != null &&
          source.isNotEmpty &&
          !usedUrls.contains(source) &&
          hasFoodKeyword &&
          matchesDish) {
        return MediaResolutionResult(
          url: source,
          sourceType: MediaSourceType.wikipedia,
          altText: json['title'] as String?,
        );
      }
    }
    return null;
  }

  Future<MediaResolutionResult?> _searchWikipediaIngredient(String query) async {
    final url = Uri.parse(
      'https://en.wikipedia.org/api/rest_v1/page/summary/${Uri.encodeComponent(query)}',
    );
    final response = await _client.get(
      url,
      headers: {'User-Agent': 'RescueRecipe/1.0 (contact@rescuerecipe.app)'},
    ).timeout(const Duration(seconds: 5));

    if (response.statusCode == 200) {
      final json = jsonDecode(response.body) as Map<String, dynamic>;
      final description = (json['description'] as String?)?.toLowerCase() ?? '';
      final extract = (json['extract'] as String?)?.toLowerCase() ?? '';
      final thumbnail = json['thumbnail'] as Map<String, dynamic>?;
      final source = thumbnail?['source'] as String?;

      final combined = '$description $extract';
      final hasIngredientKeyword = _ingredientKeywords.any((kw) => combined.contains(kw));

      if (source != null && source.isNotEmpty && hasIngredientKeyword) {
        return MediaResolutionResult(
          url: source,
          sourceType: MediaSourceType.wikipedia,
          altText: json['title'] as String?,
        );
      }
    }
    return null;
  }

  Future<MediaResolutionResult?> _generateAiIllustration(String dishName) async {
    // Uses Google Imagen 3 API endpoint: imagen-3.0-generate-002
    final url = Uri.parse(
      'https://generativelanguage.googleapis.com/v1beta/models/imagen-3.0-generate-002:predict',
    );
    final payload = jsonEncode({
      'instances': [
        {
          'prompt': 'A warm studio food photograph of $dishName on a ceramic plate, soft natural lighting'
        }
      ],
      'parameters': {
        'sampleCount': 1,
        'aspectRatio': '16:9',
      }
    });

    final response = await _client.post(
      url,
      headers: {
        'Content-Type': 'application/json',
        'x-goog-api-key': _config.geminiApiKey,
      },
      body: payload,
    ).timeout(const Duration(seconds: 15));

    if (response.statusCode == 200) {
      final json = jsonDecode(response.body) as Map<String, dynamic>;
      final predictions = json['predictions'] as List<dynamic>?;
      if (predictions != null && predictions.isNotEmpty) {
        final first = predictions.first as Map<String, dynamic>;
        final b64 = first['bytesBase64Encoded'] as String?;
        if (b64 != null && b64.isNotEmpty) {
          final dataUri = 'data:image/png;base64,$b64';
          return MediaResolutionResult(
            url: dataUri,
            sourceType: MediaSourceType.aiIllustration,
            isAiGenerated: true,
          );
        }
      }
    }
    return null;
  }

  String _cleanTitle(String title) {
    return title
        .replaceAll(RegExp(r'\([^)]*\)'), '')
        .replaceAll(RegExp(r'\b(rescue|leftover|quick|easy)\b', caseSensitive: false), '')
        .replaceAll(RegExp(r'[^a-zA-Z0-9\s]'), '')
        .trim();
  }

  MediaResolutionResult? _getFromCache(String key) {
    if (_cacheBox == null) return null;
    final cachedJson = _cacheBox.get(key);
    if (cachedJson == null) return null;
    try {
      final map = jsonDecode(cachedJson) as Map<String, dynamic>;
      final expiry = DateTime.parse(map['expiry'] as String);
      if (DateTime.now().isAfter(expiry)) {
        _cacheBox.delete(key);
        return null;
      }
      return MediaResolutionResult(
        url: map['url'] as String,
        sourceType: MediaSourceType.values.byName(map['source'] as String),
        photographer: map['photographer'] as String?,
        photographerUrl: map['photographerUrl'] as String?,
        altText: map['altText'] as String?,
        isAiGenerated: map['isAiGenerated'] == true,
      );
    } catch (_) {
      return null;
    }
  }

  void _saveToCache(String key, MediaResolutionResult res) {
    if (_cacheBox == null) return;
    final expiry = DateTime.now().add(const Duration(days: 30)).toIso8601String();
    final data = jsonEncode({
      'url': res.url,
      'source': res.sourceType.name,
      'photographer': res.photographer,
      'photographerUrl': res.photographerUrl,
      'altText': res.altText,
      'isAiGenerated': res.isAiGenerated,
      'expiry': expiry,
    });
    _cacheBox.put(key, data);
  }

  void _saveNegativeCache(String key) {
    if (_cacheBox == null) return;
    final expiry = DateTime.now().add(const Duration(days: 30)).toIso8601String();
    final data = jsonEncode({
      'url': '',
      'source': MediaSourceType.dishArt.name,
      'expiry': expiry,
    });
    _cacheBox.put(key, data);
  }
}
