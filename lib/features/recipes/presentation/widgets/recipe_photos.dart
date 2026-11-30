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
/// - tries several search queries (title without adjectives, last word, main ingredient, indian food)
/// - provides instant curated real food photos for bundled recipes and a generic real food fallback
class RecipePhotoLoader {
  RecipePhotoLoader._();

  static final Map<String, RecipePhoto> _done = {};
  static final Map<String, Future<RecipePhoto?>> _running = {};
  static final Map<String, DateTime> _failedAt = {};

  static const _adjectives = {
    'quick', 'easy', 'simple', 'spiced', 'rustic', 'instant', 'classic',
    'special', 'healthy', 'homestyle', 'style', 'fresh', 'light', 'basic',
  };

  /// High quality real food photos curated for standard / bundled recipes
  static const Map<String, String> curatedPhotos = {
    'offline_1': 'https://images.unsplash.com/photo-1525351484163-7529414344d8?auto=format&fit=crop&w=800&q=80',
    'offline_2': 'https://images.unsplash.com/photo-1546833999-b9f581a1996d?auto=format&fit=crop&w=800&q=80',
    'offline_3': 'https://images.unsplash.com/photo-1589301760014-d929f3979dbc?auto=format&fit=crop&w=800&q=80',
    'offline_4': 'https://images.unsplash.com/photo-1585937421612-70a008356fbe?auto=format&fit=crop&w=800&q=80',
    'offline_5': 'https://images.unsplash.com/photo-1512058564366-18510be2db19?auto=format&fit=crop&w=800&q=80',
    'offline_6': 'https://images.unsplash.com/photo-1603133872878-684f208fb84b?auto=format&fit=crop&w=800&q=80',
    'offline_7': 'https://images.unsplash.com/photo-1540420773420-3366772f4999?auto=format&fit=crop&w=800&q=80',
    'offline_8': 'https://images.unsplash.com/photo-1546833999-b9f581a1996d?auto=format&fit=crop&w=800&q=80',
    'offline_9': 'https://images.unsplash.com/photo-1546069901-ba9599a7e63c?auto=format&fit=crop&w=800&q=80',
    'offline_10': 'https://images.unsplash.com/photo-1525351484163-7529414344d8?auto=format&fit=crop&w=800&q=80',
    'offline_11': 'https://images.unsplash.com/photo-1621996346565-e3d5d628178a?auto=format&fit=crop&w=800&q=80',
    'offline_12': 'https://images.unsplash.com/photo-1484723091739-00821c437a35?auto=format&fit=crop&w=800&q=80',
  };

  /// High quality generic real food fallback image
  static const String genericFoodFallback =
      'https://images.unsplash.com/photo-1498837167922-ddd27525d352?auto=format&fit=crop&w=800&q=80';

  static Future<RecipePhoto?> load(Recipe recipe) {
    // 1. Direct recipe imageUrl
    if (recipe.imageUrl != null && recipe.imageUrl!.isNotEmpty) {
      return Future.value(RecipePhoto(url: recipe.imageUrl!));
    }

    // 2. Curated mapping
    final curated = curatedPhotos[recipe.id];
    if (curated != null) {
      return Future.value(RecipePhoto(url: curated));
    }

    final cached = _done[recipe.id];
    if (cached != null) return Future.value(cached);

    final failed = _failedAt[recipe.id];
    if (failed != null && DateTime.now().difference(failed).inMinutes < 2) {
      return Future.value(const RecipePhoto(url: genericFoodFallback));
    }

    return _running.putIfAbsent(recipe.id, () async {
      try {
        final photo = await _resolve(recipe);
        final finalPhoto = photo ?? const RecipePhoto(url: genericFoodFallback);
        _done[recipe.id] = finalPhoto;
        _failedAt.remove(recipe.id);
        return finalPhoto;
      } catch (_) {
        const fallback = RecipePhoto(url: genericFoodFallback);
        _done[recipe.id] = fallback;
        return fallback;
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
    add('${recipe.title} indian food');
    add(recipe.title);
    add(simplified);
    if (lastWord.length > 3) add('$lastWord indian food');
    if (mainIngredient != null) add('$mainIngredient dish');

    for (final q in candidates.take(5)) {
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
    return const RecipePhoto(url: genericFoodFallback);
  }

  static String _simplify(String title) {
    final words = title
        .split(RegExp(r'\s+'))
        .where((w) => !_adjectives.contains(w.toLowerCase()))
        .toList();
    return words.join(' ');
  }
}
