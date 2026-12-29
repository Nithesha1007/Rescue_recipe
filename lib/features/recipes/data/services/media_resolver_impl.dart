import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:hive/hive.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/domain/ingredient_vocabulary.dart';
import '../../../../core/utils/debug_logger.dart';
import '../../../ingredients/domain/utils/ingredient_catalog.dart';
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
  final Map<String, List<MediaResolutionResult>> _candidatePools = {};
  Future<void> _aiQueue = Future<void>.value();

  static const String _cachePrefix = 'recipe_v6_';
  static const String _blacklistPrefix = 'blacklist_v6_';

  static const Set<String> _genericWords = {
    'food', 'meal', 'dinner', 'lunch', 'plate', 'bowl', 'delicious',
    'cuisine', 'restaurant', 'table', 'dish', 'recipe', 'quick', 'easy',
    'simple', 'homestyle', 'spiced', 'rustic', 'style', 'with', 'and',
    'the', 'for', 'indian', 'south', 'north', 'fresh', 'homemade',
    'traditional',
  };

  static const List<String> _rejectAltWords = [
    'person', 'people', 'woman', 'man', 'hands', 'chef', 'market',
    'grocery', 'shelf', 'raw', 'ingredients on table', 'illustration',
    'vector', 'drawing', 'logo', 'text', 'menu', 'package', 'cartoon',
    'clipart', 'portrait', 'building', 'animal', 'car', 'clothing',
  ];

  static const List<String> _dishMismatchWords = [
    'burger', 'slider', 'sliders', 'pizza', 'cake', 'cupcake', 'cookie',
    'smoothie', 'cocktail', 'sandwich', 'donut', 'muffin', 'ice cream',
  ];

  static const List<String> _bonusAltWords = [
    'served', 'cooked', 'plated', 'dish', 'curry', 'stir fry', 'soup',
    'skillet', 'pan', 'roasted', 'fried', 'masala', 'chutney', 'hash',
    'rice', 'pasta', 'scramble',
  ];

  @override
  Future<MediaResolutionResult?> resolveRecipeMedia({
    String? recipeId,
    required String recipeTitle,
    String? imageQuery,
    String? imagePrompt,
    String? cuisine,
    String? mainIngredient,
    List<String> mainIngredients = const <String>[],
    List<String> aliases = const <String>[],
    bool allowAiIllustration = true,
    Set<String>? usedUrls,
  }) async {
    final poolUrls = usedUrls ?? _assignedUrls;
    final bundle = _assetBundle ?? rootBundle;
    final cleanId = recipeId?.trim() ?? '';
    final dishSlug = _normalizeKey(recipeTitle);
    final cacheId = cleanId.isNotEmpty ? cleanId : dishSlug;
    final cacheKey = '$_cachePrefix$cacheId';
    final blacklist = _getBlacklist(cacheId);

    // 1. Use ONLY bundled assets/recipes/<recipe_id>.jpg.
    // Never use an ingredient, plant, raw item, or unrelated web photo for a dish.
    if (cleanId.isNotEmpty) {
      final assetPath = 'assets/recipes/$cleanId.jpg';
      try {
        await bundle.load(assetPath);
        DebugLogger.general(
          '[MediaResolverTrace] recipe="$recipeTitle" source=asset url="asset:$assetPath"',
        );
        return MediaResolutionResult(
          url: 'asset:$assetPath',
          sourceType: MediaSourceType.asset,
          altText: recipeTitle,
        );
      } catch (_) {}
    }

    // 2. Missing dish photo -> clean illustrated placeholder with dish name.
    DebugLogger.general(
      '[MediaResolverTrace] recipe="$recipeTitle" source=art url=null',
    );
    return null;
  }

  @override
  Future<MediaResolutionResult?> cycleRecipePhoto({
    required String recipeId,
    required String recipeTitle,
    String? imageQuery,
    String? cuisine,
    String? mainIngredient,
    List<String> aliases = const <String>[],
    bool allowAiIllustration = true,
  }) async {
    final cacheId = recipeId.trim().isNotEmpty
        ? recipeId.trim()
        : _normalizeKey(recipeTitle);
    final cacheKey = '$_cachePrefix$cacheId';
    final current = _getFromCache(cacheKey);
    final blacklist = _getBlacklist(cacheId);

    var pool = _candidatePools[cacheId];
    if (pool == null || pool.isEmpty) {
      await resolveRecipeMedia(
        recipeId: recipeId,
        recipeTitle: recipeTitle,
        imageQuery: imageQuery,
        cuisine: cuisine,
        mainIngredient: mainIngredient,
        aliases: aliases,
        allowAiIllustration: false,
        usedUrls: <String>{},
      );
      pool = _candidatePools[cacheId];
    }

    if (pool == null || pool.isEmpty) {
      // No stock candidates -> toggle between DishArt and AI if enabled
      return null;
    }

    final available =
        pool.where((c) => !blacklist.contains(c.url)).toList();
    if (available.isEmpty) {
      _saveToCache(
        cacheKey,
        const MediaResolutionResult(url: '', sourceType: MediaSourceType.dishArt),
      );
      return null;
    }

    if (current == null || current.sourceType == MediaSourceType.dishArt) {
      final first = available.first;
      _saveToCache(cacheKey, first);
      return first;
    }

    final idx = available.indexWhere((c) => c.url == current.url);
    if (idx == -1 || idx + 1 >= available.length) {
      // Cycle to DishArt at the end of candidates
      _saveToCache(
        cacheKey,
        const MediaResolutionResult(url: '', sourceType: MediaSourceType.dishArt),
      );
      return null;
    }

    final next = available[idx + 1];
    _saveToCache(cacheKey, next);
    return next;
  }

  @override
  Future<MediaResolutionResult?> reportWrongPhoto({
    required String recipeId,
    required String badUrl,
    required String recipeTitle,
    String? imageQuery,
    String? cuisine,
    String? mainIngredient,
    List<String> aliases = const <String>[],
    bool allowAiIllustration = true,
  }) async {
    final cacheId = recipeId.trim().isNotEmpty
        ? recipeId.trim()
        : _normalizeKey(recipeTitle);
    final cacheKey = '$_cachePrefix$cacheId';
    _addToBlacklist(cacheId, badUrl);
    _assignedUrls.remove(badUrl);
    _cacheBox?.delete(cacheKey);
    _candidatePools[cacheId]?.removeWhere((c) => c.url == badUrl);

    return resolveRecipeMedia(
      recipeId: recipeId,
      recipeTitle: recipeTitle,
      imageQuery: imageQuery,
      cuisine: cuisine,
      mainIngredient: mainIngredient,
      aliases: aliases,
      allowAiIllustration: allowAiIllustration,
    );
  }

  @override
  Future<void> clearPhotoCache() async {
    _assignedUrls.clear();
    _candidatePools.clear();
    if (_cacheBox == null) return;
    final keys = _cacheBox.keys.toList();
    for (final k in keys) {
      if (k is String &&
          (k.startsWith(_cachePrefix) ||
              k.startsWith(_blacklistPrefix) ||
              k.startsWith('recipe_') ||
              k.startsWith('ingredient_'))) {
        await _cacheBox.delete(k);
      }
    }
  }

  @override
  Future<void> prefetchBundledRecipePhotos() async {
    for (final r in OfflineRecipeSource.recipes.take(6)) {
      try {
        String? mainIng;
        for (final ing in r.ingredients) {
          if (!ing.isPantryStaple) {
            mainIng = ing.name;
            break;
          }
        }
        await resolveRecipeMedia(
          recipeId: r.id,
          recipeTitle: r.title,
          imageQuery: r.imageQuery,
          cuisine: r.cuisine,
          mainIngredient: mainIng,
          aliases: r.aliases,
          allowAiIllustration: false,
        );
      } catch (_) {}
    }
  }

  @override
  Future<MediaResolutionResult?> resolveIngredientMedia({
    required String ingredientName,
  }) async {
    final cleanInput = ingredientName.trim().toLowerCase();
    final englishName =
        IngredientVocabulary.resolve(cleanInput).trim().toLowerCase();
    final slug = englishName.replaceAll(RegExp(r'\s+'), '_');

    // 1. Local asset
    if (slug.isNotEmpty) {
      final bundle = _assetBundle ?? rootBundle;
      for (final assetPath in [
        'assets/ingredients/$slug.jpg',
        'assets/ingredients/$slug.png',
        'assets/ingredients/$slug.webp',
        'assets/images/ingredients/$slug.jpg',
        'assets/images/ingredients/$slug.png',
        'assets/images/ingredients/$slug.webp',
      ]) {
        try {
          await bundle.load(assetPath);
          DebugLogger.general(
            '[MediaResolverTrace] ingredient="$englishName" step=local_asset url="asset:$assetPath"',
          );
          return MediaResolutionResult(
            url: 'asset:$assetPath',
            sourceType: MediaSourceType.asset,
            altText: englishName,
          );
        } catch (_) {}
      }
    }

    // 2. Cached image
    final cacheKey = 'ingredient_v2_$slug';
    final cached = _getFromCache(cacheKey);
    if (cached != null && cached.url.isNotEmpty) {
      final fileOk = !cached.url.startsWith('file:') ||
          File(cached.url.substring(5)).existsSync();
      if (fileOk) {
        DebugLogger.general(
          '[MediaResolverTrace] ingredient="$englishName" step=cached_image url="${cached.url}"',
        );
        return cached;
      }
    }

    // 3. Pixabay search (always English name + vegetable/fruit by category, download & cache)
    if (_config.hasPixabayKey) {
      final category = IngredientCatalog.getCategory(englishName);
      final query = switch (category) {
        IngredientCategory.vegetables => '$englishName vegetable',
        IngredientCategory.fruits => '$englishName fruit',
        _ => englishName,
      };
      try {
        final hits = await _searchPixabayIngredient(
          query,
          englishName: englishName,
        );
        if (hits.isNotEmpty) {
          final downloaded =
              await _downloadAndCacheLocally(hits.first, 'ing_$slug');
          _saveToCache(cacheKey, downloaded);
          DebugLogger.general(
            '[MediaResolverTrace] ingredient="$englishName" step=pixabay_downloaded query="$query" url="${downloaded.url}"',
          );
          return downloaded;
        }
      } catch (e) {
        DebugLogger.general(
          '[MediaResolverTrace] ingredient="$englishName" step=pixabay query="$query" error="$e"',
        );
      }
    } else {
      DebugLogger.general(
        '[MediaResolverTrace] ingredient="$englishName" step=pixabay skipped="PIXABAY_API_KEY missing"',
      );
    }

    // 4. Fallback to old emoji -> neutral food icon in IngredientVisual
    DebugLogger.general(
      '[MediaResolverTrace] ingredient="$englishName" step=fallback_emoji_or_icon',
    );
    return null;
  }

  String _redactPixabayUrl(Uri url) =>
      url.toString().replaceAll(RegExp(r'key=[^&]+'), 'key=***');

  Future<List<MediaResolutionResult>> _searchPixabayIngredient(
    String query, {
    required String englishName,
  }) async {
    final url = Uri.parse(
      'https://pixabay.com/api/?key=${Uri.encodeComponent(_config.pixabayApiKey)}&q=${Uri.encodeComponent(query)}&image_type=photo&category=food&orientation=horizontal&per_page=10&safesearch=true',
    );
    DebugLogger.general(
      '[MediaResolverTrace] ingredient="$englishName" pixabayRequest="${_redactPixabayUrl(url)}"',
    );
    final response = await _client.get(url).timeout(const Duration(seconds: 6));
    DebugLogger.general(
      '[MediaResolverTrace] ingredient="$englishName" pixabayStatus=${response.statusCode}',
    );
    if (response.statusCode != 200) {
      DebugLogger.general(
        '[MediaResolverTrace] ingredient="$englishName" pixabayError="HTTP ${response.statusCode}: ${response.body}"',
      );
      return const [];
    }
    final json = jsonDecode(response.body) as Map<String, dynamic>;
    final hits = json['hits'] as List<dynamic>?;
    if (hits == null || hits.isEmpty) return const [];

    final tokens = englishName
        .split(RegExp(r'\s+'))
        .where((t) => t.length >= 3)
        .toList();
    for (final h in hits) {
      final photoUrl =
          (h['webformatURL'] as String?) ?? (h['largeImageURL'] as String?);
      if (photoUrl == null || photoUrl.isEmpty) continue;
      final tags = ((h['tags'] as String?) ?? '').toLowerCase();
      if (_rejectAltWords.any((w) => tags.contains(w))) continue;
      if (tokens.isNotEmpty && !tokens.any((t) => tags.contains(t))) {
        continue;
      }
      return [
        MediaResolutionResult(
          url: photoUrl,
          sourceType: MediaSourceType.pixabay,
          photographer: h['user'] as String? ?? '',
          photographerUrl: h['pageURL'] as String? ?? '',
          altText: tags,
          width: (h['imageWidth'] as num?)?.toInt(),
          height: (h['imageHeight'] as num?)?.toInt(),
        ),
      ];
    }
    return const [];
  }

  // ───────────────────────── SCORING & SEARCH ─────────────────────────

  /// Allowed queries only: imageQuery, full title, title without adjectives
  /// (quick, easy, spiced, rustic, simple, instant, classic).
  /// Never uses last-word-only or `<main ingredient> dish` queries.
  List<String> _buildStockQueries({
    required String recipeTitle,
    String? imageQuery,
    List<String> aliases = const <String>[],
  }) {
    final withoutAdj = _cleanTitle(recipeTitle);
    final list = <String>[
      if (imageQuery != null && imageQuery.trim().isNotEmpty) imageQuery.trim(),
      if (recipeTitle.trim().isNotEmpty) recipeTitle.trim(),
      if (withoutAdj.isNotEmpty) withoutAdj,
      ...aliases.where((a) => a.trim().isNotEmpty).map((a) => a.trim()),
    ];

    final deduped = <String>[];
    for (final q in list) {
      if (!deduped.any((e) => e.toLowerCase() == q.toLowerCase())) {
        deduped.add(q);
      }
    }
    return deduped;
  }

  /// Scores a stock photo candidate (Pexels / Pixabay).
  /// Requires width >= 1200, landscape ratio (width > height), and main dish
  /// word(s) from the title in alt text. Returns <= 0 when rejected.
  static int scoreStockCandidate({
    required String alt,
    required String dishTitle,
    String? mainIngredient,
    List<String> aliases = const <String>[],
    int? width,
    int? height,
    bool isLarge2x = false,
  }) {
    if (width != null && width < 1200) return 0;
    if (width != null && height != null && height > 0) {
      if (width <= height) return 0;
      final ratio = width / height;
      if (ratio < 1.3 || ratio > 1.9) return 0;
    }

    final lowerAlt = alt.toLowerCase();
    final lowerDish = dishTitle.toLowerCase();
    for (final bad in _rejectAltWords) {
      if (lowerAlt.contains(bad)) return 0;
    }
    for (final mismatch in _dishMismatchWords) {
      if (lowerAlt.contains(mismatch) && !lowerDish.contains(mismatch)) {
        return 0;
      }
    }

    final titleTokens = <String>{
      ...lowerDish.split(RegExp(r'[^a-z0-9]+')),
      for (final a in aliases) ...a.toLowerCase().split(RegExp(r'[^a-z0-9]+')),
    }.where((t) => t.length >= 3 && !_genericWords.contains(t)).toList();

    if (titleTokens.isEmpty) return 0;
    final matchedTokens = titleTokens.where((t) => lowerAlt.contains(t)).length;
    if (matchedTokens == 0) return 0;

    int score = matchedTokens * 3;
    for (final bonus in _bonusAltWords) {
      if (lowerAlt.contains(bonus)) score += 2;
    }
    if ((width ?? 0) >= 1600) score += 1;
    return score;
  }

  /// Backward-compatible gate helper.
  static bool isRelevantAlt(
    String alt, {
    required String dishTitle,
    String? mainIngredient,
  }) {
    return scoreStockCandidate(
          alt: alt,
          dishTitle: dishTitle,
          mainIngredient: mainIngredient,
        ) >
        0;
  }

  /// Token similarity check for TheMealDB meal names (>= 0.8).
  static bool matchesTheMealDbTitle(
    String mealTitle, {
    required String dishTitle,
    List<String> aliases = const <String>[],
  }) {
    final lowerMeal = mealTitle.toLowerCase();
    final mealTokens = lowerMeal
        .split(RegExp(r'[^a-z0-9]+'))
        .where((t) => t.length >= 3 && !_genericWords.contains(t))
        .toSet();
    if (mealTokens.isEmpty) return false;

    for (final target in [dishTitle, ...aliases]) {
      final targetTokens = target
          .toLowerCase()
          .split(RegExp(r'[^a-z0-9]+'))
          .where((t) => t.length >= 3 && !_genericWords.contains(t))
          .toSet();
      if (targetTokens.isEmpty) continue;
      final hits = targetTokens.where(mealTokens.contains).length;
      final maxLen = mealTokens.length > targetTokens.length
          ? mealTokens.length
          : targetTokens.length;
      final similarity = hits / maxLen;
      if (similarity >= 0.8) return true;
    }
    return false;
  }

  Future<List<MediaResolutionResult>> _searchPexelsScored(
    String query, {
    required String dishTitle,
    String? mainIngredient,
    List<String> aliases = const <String>[],
    required Set<String> usedUrls,
    required Set<String> blacklist,
  }) async {
    final url = Uri.parse(
      'https://api.pexels.com/v1/search?query=${Uri.encodeComponent(query)}&orientation=landscape&per_page=15',
    );
    final response = await _client.get(
      url,
      headers: {'Authorization': _config.pexelsApiKey},
    ).timeout(const Duration(seconds: 6));

    if (response.statusCode != 200) return const [];
    final json = jsonDecode(response.body) as Map<String, dynamic>;
    final photos = json['photos'] as List<dynamic>?;
    if (photos == null || photos.isEmpty) return const [];

    final scored = <(int score, MediaResolutionResult res)>[];
    for (final p in photos) {
      final src = p['src'] as Map<String, dynamic>?;
      final large2x = src?['large2x'] as String?;
      final large = src?['large'] as String?;
      final photoUrl = (large2x != null && large2x.isNotEmpty) ? large2x : large;
      if (photoUrl == null ||
          photoUrl.isEmpty ||
          usedUrls.contains(photoUrl) ||
          blacklist.contains(photoUrl)) {
        continue;
      }

      final alt = (p['alt'] as String?) ?? '';
      final width = (p['width'] as num?)?.toInt();
      final height = (p['height'] as num?)?.toInt();
      final s = scoreStockCandidate(
        alt: alt,
        dishTitle: dishTitle,
        mainIngredient: mainIngredient,
        aliases: aliases,
        width: width,
        height: height,
        isLarge2x: large2x != null && large2x.isNotEmpty,
      );
      if (s > 0) {
        scored.add((
          s,
          MediaResolutionResult(
            url: photoUrl,
            sourceType: MediaSourceType.pexels,
            photographer: p['photographer'] as String? ?? '',
            photographerUrl: p['photographer_url'] as String? ?? '',
            altText: alt,
            width: width,
            height: height,
          ),
        ));
      }
    }

    scored.sort((a, b) => b.$1.compareTo(a.$1));
    return scored.map((e) => e.$2).toList();
  }

  Future<MediaResolutionResult> _downloadAndCacheLocally(
    MediaResolutionResult candidate,
    String cacheId,
  ) async {
    try {
      final res = await _client
          .get(Uri.parse(candidate.url))
          .timeout(const Duration(seconds: 8));
      if (res.statusCode == 200 && res.bodyBytes.isNotEmpty) {
        final dir = await getApplicationDocumentsDirectory();
        final outDir = Directory('${dir.path}/recipe_photos');
        if (!await outDir.exists()) {
          await outDir.create(recursive: true);
        }
        final safeId = cacheId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
        final file = File('${outDir.path}/$safeId.jpg');
        await file.writeAsBytes(res.bodyBytes, flush: true);
        return MediaResolutionResult(
          url: 'file:${file.path}',
          sourceType: candidate.sourceType,
          photographer: candidate.photographer,
          photographerUrl: candidate.photographerUrl,
          altText: candidate.altText,
          width: candidate.width,
          height: candidate.height,
        );
      }
    } catch (_) {}
    return candidate;
  }

  Future<List<MediaResolutionResult>> _searchPixabayScored(
    String query, {
    required String dishTitle,
    String? mainIngredient,
    List<String> aliases = const <String>[],
    required Set<String> usedUrls,
    required Set<String> blacklist,
  }) async {
    final url = Uri.parse(
      'https://pixabay.com/api/?key=${Uri.encodeComponent(_config.pixabayApiKey)}&q=${Uri.encodeComponent(query)}&image_type=photo&category=food&orientation=horizontal&per_page=15&safesearch=true',
    );
    DebugLogger.general(
      '[MediaResolverTrace] recipe="$dishTitle" pixabayRequest="${_redactPixabayUrl(url)}"',
    );
    final response = await _client.get(url).timeout(const Duration(seconds: 6));
    DebugLogger.general(
      '[MediaResolverTrace] recipe="$dishTitle" pixabayStatus=${response.statusCode}',
    );
    if (response.statusCode != 200) {
      DebugLogger.general(
        '[MediaResolverTrace] recipe="$dishTitle" pixabayError="HTTP ${response.statusCode}: ${response.body}"',
      );
      return const [];
    }
    final json = jsonDecode(response.body) as Map<String, dynamic>;
    final hits = json['hits'] as List<dynamic>?;
    if (hits == null || hits.isEmpty) return const [];

    final scored = <(int score, MediaResolutionResult res)>[];
    for (final h in hits) {
      final photoUrl = (h['largeImageURL'] as String?) ?? (h['webformatURL'] as String?);
      if (photoUrl == null ||
          photoUrl.isEmpty ||
          usedUrls.contains(photoUrl) ||
          blacklist.contains(photoUrl)) {
        continue;
      }
      final tags = (h['tags'] as String?) ?? '';
      final width = (h['imageWidth'] as num?)?.toInt();
      final height = (h['imageHeight'] as num?)?.toInt();
      final s = scoreStockCandidate(
        alt: tags,
        dishTitle: dishTitle,
        mainIngredient: mainIngredient,
        aliases: aliases,
        width: width,
        height: height,
        isLarge2x: false,
      );
      if (s > 0) {
        scored.add((
          s,
          MediaResolutionResult(
            url: photoUrl,
            sourceType: MediaSourceType.pixabay,
            photographer: h['user'] as String? ?? '',
            photographerUrl: h['pageURL'] as String? ?? '',
            altText: tags,
            width: width,
            height: height,
          ),
        ));
      }
    }

    scored.sort((a, b) => b.$1.compareTo(a.$1));
    return scored.map((e) => e.$2).toList();
  }

  Future<MediaResolutionResult?> _searchTheMealDb(
    String query, {
    required String dishTitle,
    List<String> aliases = const <String>[],
    required Set<String> usedUrls,
    required Set<String> blacklist,
  }) async {
    final url = Uri.parse(
      'https://www.themealdb.com/api/json/v1/1/search.php?s=${Uri.encodeComponent(query)}',
    );
    final response = await _client.get(url).timeout(const Duration(seconds: 5));
    if (response.statusCode != 200) return null;
    final json = jsonDecode(response.body) as Map<String, dynamic>;
    final meals = json['meals'] as List<dynamic>?;
    if (meals == null || meals.isEmpty) return null;

    for (final rawMeal in meals) {
      final meal = rawMeal as Map<String, dynamic>;
      final strMeal = (meal['strMeal'] as String?) ?? '';
      final thumb = meal['strMealThumb'] as String?;
      if (thumb == null ||
          thumb.isEmpty ||
          usedUrls.contains(thumb) ||
          blacklist.contains(thumb)) {
        continue;
      }
      if (matchesTheMealDbTitle(strMeal, dishTitle: dishTitle, aliases: aliases)) {
        return MediaResolutionResult(
          url: thumb,
          sourceType: MediaSourceType.theMealDb,
          altText: strMeal,
        );
      }
    }
    return null;
  }

  Future<MediaResolutionResult?> _enqueueAiFoodPhoto({
    required String recipeId,
    required String dishName,
    List<String> mainIngredients = const <String>[],
    String? customPrompt,
  }) {
    final completer = Completer<MediaResolutionResult?>();
    _aiQueue = _aiQueue.then((_) async {
      try {
        final res = await _generateAiFoodPhoto(
          recipeId: recipeId,
          dishName: dishName,
          mainIngredients: mainIngredients,
          customPrompt: customPrompt,
        );
        completer.complete(res);
      } catch (e) {
        completer.completeError(e);
      }
    });
    return completer.future;
  }

  String _vesselForDish(String title) {
    final lower = title.toLowerCase();
    if (lower.contains('soup') ||
        lower.contains('rasam') ||
        lower.contains('curry') ||
        lower.contains('chutney') ||
        lower.contains('upma')) {
      return 'ceramic bowl';
    }
    if (lower.contains('scramble') ||
        lower.contains('hash') ||
        lower.contains('stir-fry') ||
        lower.contains('roast') ||
        lower.contains('bhurji')) {
      return 'cast iron pan';
    }
    return 'ceramic plate';
  }

  Future<MediaResolutionResult?> _generateAiFoodPhoto({
    required String recipeId,
    required String dishName,
    List<String> mainIngredients = const <String>[],
    String? customPrompt,
  }) async {
    final model = _config.geminiImageModel;
    final url = Uri.parse(
      'https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent',
    );
    final ingText = mainIngredients.take(3).join(', ');
    final vessel = _vesselForDish(dishName);
    final prompt = (customPrompt != null && customPrompt.trim().isNotEmpty)
        ? '$customPrompt, natural window light, warm tones, shallow depth of field, no text, no people, no logos'
        : 'Overhead food photo of $dishName${ingText.isNotEmpty ? ", $ingText" : ""}, served in a $vessel, natural window light, warm tones, shallow depth of field, no text, no people, no logos';

    final payload = jsonEncode({
      'contents': [
        {
          'parts': [
            {'text': prompt}
          ]
        }
      ],
      'generationConfig': {
        'responseModalities': ['IMAGE'],
      },
    });

    final response = await _client
        .post(
          url,
          headers: {
            'Content-Type': 'application/json',
            'x-goog-api-key': _config.geminiApiKey,
          },
          body: payload,
        )
        .timeout(const Duration(seconds: 30));

    if (response.statusCode != 200) return null;
    final json = jsonDecode(response.body) as Map<String, dynamic>;
    final candidates = json['candidates'] as List<dynamic>?;
    if (candidates == null || candidates.isEmpty) return null;

    final content = candidates.first['content'] as Map<String, dynamic>?;
    final parts = content?['parts'] as List<dynamic>?;
    if (parts == null) return null;

    for (final part in parts) {
      final inline = (part as Map<String, dynamic>)['inlineData']
          as Map<String, dynamic>?;
      final b64 = inline?['data'] as String?;
      if (b64 != null && b64.isNotEmpty) {
        final savedUrl = await _saveAiImageToDisk(recipeId, b64);
        return MediaResolutionResult(
          url: savedUrl,
          sourceType: MediaSourceType.aiIllustration,
          altText: dishName,
          isAiGenerated: true,
        );
      }
    }
    return null;
  }

  Future<String> _saveAiImageToDisk(String recipeId, String b64) async {
    try {
      final bytes = base64Decode(b64);
      Directory dir;
      try {
        dir = await getApplicationDocumentsDirectory();
      } catch (_) {
        dir = Directory.systemTemp;
      }
      final outDir = Directory('${dir.path}/ai_recipe_photos');
      if (!await outDir.exists()) {
        await outDir.create(recursive: true);
      }
      final file = File('${outDir.path}/$recipeId.png');
      await file.writeAsBytes(bytes, flush: true);
      return 'file:${file.path}';
    } catch (_) {
      return 'data:image/png;base64,$b64';
    }
  }

  // ───────────────────────── CACHE & BLACKLIST ─────────────────────────

  String _cleanTitle(String title) {
    return title
        .replaceAll(RegExp(r'\([^)]*\)'), '')
        .replaceAll(
          RegExp(
            r'\b(rescue|leftover|quick|easy|spiced|rustic|simple|instant|classic)\b',
            caseSensitive: false,
          ),
          '',
        )
        .replaceAll(RegExp(r'[^a-zA-Z0-9\s]'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  String _normalizeKey(String title) =>
      title.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_').replaceAll(RegExp(r'^_|_$'), '');

  Set<String> _getBlacklist(String cacheId) {
    if (_cacheBox == null) return <String>{};
    final raw = _cacheBox.get('$_blacklistPrefix$cacheId');
    if (raw == null || raw.isEmpty) return <String>{};
    try {
      return (jsonDecode(raw) as List<dynamic>).cast<String>().toSet();
    } catch (_) {
      return <String>{};
    }
  }

  void _addToBlacklist(String cacheId, String url) {
    if (_cacheBox == null || url.isEmpty) return;
    final set = _getBlacklist(cacheId)..add(url);
    _cacheBox.put('$_blacklistPrefix$cacheId', jsonEncode(set.toList()));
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
        url: (map['url'] as String?) ?? '',
        sourceType: MediaSourceType.values.byName(map['source'] as String),
        photographer: map['photographer'] as String?,
        photographerUrl: map['photographerUrl'] as String?,
        altText: map['altText'] as String?,
        width: (map['width'] as num?)?.toInt(),
        height: (map['height'] as num?)?.toInt(),
        isAiGenerated: map['isAiGenerated'] == true,
        isRepresentative: map['isRepresentative'] == true,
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
      'width': res.width,
      'height': res.height,
      'isAiGenerated': res.isAiGenerated,
      'isRepresentative': res.isRepresentative,
      'expiry': expiry,
    });
    _cacheBox.put(key, data);
  }
}
