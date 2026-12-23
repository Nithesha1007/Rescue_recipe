import '../../../../core/di/injection.dart';
import '../../domain/entities/recipe.dart';
import '../../domain/services/media_resolver.dart';

class RecipePhoto {
  const RecipePhoto({required this.url, this.credit, this.isAsset = false});
  final String url;
  final String? credit;
  final bool isAsset;
}

/// Shared recipe photo lookup across Rescue, Recipe ideas, Saved, and Generate.
/// - Keyed by `recipe.id` (never shares URLs across different recipes)
/// - Checks bundled `assets/recipes/<recipeId>.jpg` first
/// - Enforces pool-level URL uniqueness via [_assignedUrls]
/// - Returns `null` when no photo passes the relevance gate (triggers DishArt)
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

  static Future<RecipePhoto?> load(Recipe recipe) {
    if (recipe.imageUrl != null && recipe.imageUrl!.isNotEmpty) {
      return Future.value(RecipePhoto(url: recipe.imageUrl!));
    }

    if (_done.containsKey(recipe.id)) {
      return Future.value(_done[recipe.id]);
    }

    return _running.putIfAbsent(recipe.id, () async {
      try {
        final photo = await _resolve(recipe);
        _done[recipe.id] = photo;
        return photo;
      } catch (_) {
        return null;
      } finally {
        _running.remove(recipe.id);
      }
    });
  }

  static Future<RecipePhoto?> _resolve(Recipe recipe) async {
    if (!sl.isRegistered<MediaResolver>()) return null;

    String? mainIngredient;
    for (final ing in recipe.ingredients) {
      if (!ing.isPantryStaple) {
        mainIngredient = ing.name;
        break;
      }
    }

    final res = await sl<MediaResolver>().resolveRecipeMedia(
      recipeId: recipe.id,
      recipeTitle: recipe.title,
      imageQuery: recipe.imageQuery,
      cuisine: recipe.cuisine,
      mainIngredient: mainIngredient,
      usedUrls: _assignedUrls,
    );

    if (res == null || res.url.isEmpty) return null;
    if (res.sourceType != MediaSourceType.asset) {
      _assignedUrls.add(res.url);
    }
    return RecipePhoto(
      url: res.url,
      credit: res.creditText,
      isAsset: res.sourceType == MediaSourceType.asset,
    );
  }
}
