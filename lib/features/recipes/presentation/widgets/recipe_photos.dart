import '../../../../core/di/injection.dart';
import '../../domain/entities/recipe.dart';
import '../../domain/services/dish_image_resolver.dart';
import '../../domain/services/media_resolver.dart';

class RecipePhoto {
  const RecipePhoto({required this.url, this.credit});
  final String url;
  final String? credit;
}

/// One shared photo lookup for all recipe screens.
/// - de-duplicates requests per recipe
/// - tries several search queries (title without adjectives, last word, main ingredient)
class RecipePhotoLoader {
  RecipePhotoLoader._();

  static final Map<String, RecipePhoto> _done = {};
  static final Map<String, Future<RecipePhoto?>> _running = {};
  static final Map<String, DateTime> _failedAt = {};

  static const _adjectives = {
    'quick', 'easy', 'simple', 'spiced', 'rustic', 'instant', 'classic',
    'special', 'healthy', 'homestyle', 'style', 'fresh', 'light', 'basic',
  };

  static Future<RecipePhoto?> load(Recipe recipe) {
    final cached = _done[recipe.id];
    if (cached != null) return Future.value(cached);

    final failed = _failedAt[recipe.id];
    if (failed != null && DateTime.now().difference(failed).inMinutes < 2) {
      return Future.value(null);
    }

    return _running.putIfAbsent(recipe.id, () async {
      try {
        final photo = await _resolve(recipe);
        if (photo != null) {
          _done[recipe.id] = photo;
          _failedAt.remove(recipe.id);
        } else {
          _failedAt[recipe.id] = DateTime.now();
        }
        return photo;
      } finally {
        _running.remove(recipe.id);
      }
    });
  }

  static Future<RecipePhoto?> _resolve(Recipe recipe) async {
    String? mainIngredient;
    for (final ing in recipe.ingredients) {
      if (!ing.isPantryStaple) {
        mainIngredient = ing.name;
        break;
      }
    }

    final simplified = _simplify(recipe.title);
    final words = simplified.split(' ').where((w) => w.isNotEmpty).toList();
    final lastWord = words.isNotEmpty ? words.last : '';

    final candidates = <String>[];
    void add(String? q) {
      if (q == null) return;
      final t = q.trim();
      if (t.isEmpty) return;
      if (candidates.any((c) => c.toLowerCase() == t.toLowerCase())) return;
      candidates.add(t);
    }

    add(recipe.imageQuery);
    add(recipe.title);
    add(simplified);
    if (lastWord.length > 3) add(lastWord);
    if (mainIngredient != null) add('$mainIngredient dish');

    for (final q in candidates.take(4)) {
      if (sl.isRegistered<MediaResolver>()) {
        try {
          final res = await sl<MediaResolver>().resolveRecipeMedia(
            recipeTitle: q,
            imageQuery: q,
            cuisine: recipe.cuisine,
            mainIngredient: mainIngredient,
          );
          final url = res?.url;
          if (url != null && url.isNotEmpty) {
            return RecipePhoto(url: url, credit: res?.creditText);
          }
        } catch (_) {}
      }
      if (sl.isRegistered<DishImageResolver>()) {
        try {
          final url = await sl<DishImageResolver>().resolvePhotoUrl(
            imageQuery: q,
            title: q,
            cuisine: recipe.cuisine,
            mainIngredient: mainIngredient,
          );
          if (url != null && url.isNotEmpty) {
            return RecipePhoto(url: url);
          }
        } catch (_) {}
      }
    }
    return null;
  }

  static String _simplify(String title) {
    final words = title
        .split(RegExp(r'\s+'))
        .where((w) => !_adjectives.contains(w.toLowerCase()))
        .toList();
    return words.join(' ');
  }
}