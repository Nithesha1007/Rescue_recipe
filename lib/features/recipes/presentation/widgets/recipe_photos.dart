import '../../../../core/di/injection.dart';
import '../../domain/entities/recipe.dart';
import '../../domain/services/media_resolver.dart';

class RecipePhoto {
  const RecipePhoto({
    required this.url,
    this.credit,
    this.shortPill,
    this.photographerUrl,
    this.isAsset = false,
  });

  final String url;
  final String? credit;
  final String? shortPill;
  final String? photographerUrl;
  final bool isAsset;
}

/// Shared recipe photo lookup across Rescue, Recipe ideas, Saved, Home, and Recipe Detail.
class RecipePhotoLoader {
  RecipePhotoLoader._();

  static final Map<String, RecipePhoto?> _done = {};
  static final Map<String, Future<RecipePhoto?>> _running = {};
  static final Set<String> _assignedUrls = {};

  static void resetSession() {
    _done.clear();
    _running.clear();
    _assignedUrls.clear();
  }

  static Future<RecipePhoto?> load(
    Recipe recipe, {
    bool allowAiIllustration = true,
  }) {
    if (recipe.imageUrl != null && recipe.imageUrl!.isNotEmpty) {
      return Future.value(RecipePhoto(url: recipe.imageUrl!));
    }

    if (_done.containsKey(recipe.id)) {
      return Future.value(_done[recipe.id]);
    }

    return _running.putIfAbsent(recipe.id, () async {
      try {
        final photo = await _resolve(
          recipe,
          allowAiIllustration: allowAiIllustration,
        );
        if (photo != null) {
          _done[recipe.id] = photo;
        }
        return photo;
      } catch (_) {
        return null;
      } finally {
        _running.remove(recipe.id);
      }
    });
  }

  static Future<RecipePhoto?> cyclePhoto(
    Recipe recipe, {
    bool allowAiIllustration = true,
  }) async {
    if (!sl.isRegistered<MediaResolver>()) return null;
    final res = await sl<MediaResolver>().cycleRecipePhoto(
      recipeId: recipe.id,
      recipeTitle: recipe.title,
      imageQuery: recipe.imageQuery,
      cuisine: recipe.cuisine,
      mainIngredient: _mainIngredient(recipe),
      aliases: recipe.aliases,
      allowAiIllustration: allowAiIllustration,
    );
    final photo = _toPhoto(res);
    _done[recipe.id] = photo;
    return photo;
  }

  static Future<RecipePhoto?> reportWrongPhoto(
    Recipe recipe,
    String badUrl, {
    bool allowAiIllustration = true,
  }) async {
    if (!sl.isRegistered<MediaResolver>()) return null;
    _assignedUrls.remove(badUrl);
    final res = await sl<MediaResolver>().reportWrongPhoto(
      recipeId: recipe.id,
      badUrl: badUrl,
      recipeTitle: recipe.title,
      imageQuery: recipe.imageQuery,
      cuisine: recipe.cuisine,
      mainIngredient: _mainIngredient(recipe),
      aliases: recipe.aliases,
      allowAiIllustration: allowAiIllustration,
    );
    final photo = _toPhoto(res);
    _done[recipe.id] = photo;
    return photo;
  }

  /// Prefetches the top 6 recipes sequentially at low priority without blocking UI.
  static Future<void> prefetchTop(
    List<Recipe> recipes, {
    bool allowAiIllustration = false,
  }) async {
    for (final r in recipes.take(6)) {
      try {
        await load(r, allowAiIllustration: allowAiIllustration);
      } catch (_) {}
    }
  }

  static String? _mainIngredient(Recipe recipe) {
    for (final ing in recipe.ingredients) {
      if (!ing.isPantryStaple) return ing.name;
    }
    return null;
  }

  static List<String> _mainIngredients(Recipe recipe) {
    return recipe.ingredients
        .where((i) => !i.isPantryStaple)
        .take(3)
        .map((i) => i.name)
        .toList();
  }

  static Future<RecipePhoto?> _resolve(
    Recipe recipe, {
    required bool allowAiIllustration,
  }) async {
    if (!sl.isRegistered<MediaResolver>()) return null;
    final mains = _mainIngredients(recipe);
    final res = await sl<MediaResolver>().resolveRecipeMedia(
      recipeId: recipe.id,
      recipeTitle: recipe.title,
      imageQuery: recipe.imageQuery,
      imagePrompt: recipe.imagePrompt,
      cuisine: recipe.cuisine,
      mainIngredient: mains.isNotEmpty ? mains.first : null,
      mainIngredients: mains,
      aliases: recipe.aliases,
      allowAiIllustration: allowAiIllustration,
      usedUrls: _assignedUrls,
    );
    final photo = _toPhoto(res);
    if (photo != null && !photo.isAsset) {
      _assignedUrls.add(photo.url);
    }
    return photo;
  }

  static RecipePhoto? _toPhoto(MediaResolutionResult? res) {
    if (res == null || res.url.isEmpty) return null;
    return RecipePhoto(
      url: res.url,
      credit: res.creditText,
      shortPill: res.shortPillLabel,
      photographerUrl: res.photographerUrl,
      isAsset: res.sourceType == MediaSourceType.asset,
    );
  }
}
