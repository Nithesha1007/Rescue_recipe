import 'package:equatable/equatable.dart';

enum MediaSourceType {
  asset,
  cache,
  pexels,
  theMealDb,
  wikipedia,
  aiIllustration,
  dishArt,
}

class MediaResolutionResult extends Equatable {
  const MediaResolutionResult({
    required this.url,
    required this.sourceType,
    this.photographer,
    this.photographerUrl,
    this.altText,
    this.isAiGenerated = false,
  });

  final String url;
  final MediaSourceType sourceType;
  final String? photographer;
  final String? photographerUrl;
  final String? altText;
  final bool isAiGenerated;

  /// Pexels attribution credit string as required by Pexels API guidelines.
  String? get creditText {
    if (sourceType == MediaSourceType.pexels &&
        photographer != null &&
        photographer!.isNotEmpty) {
      return 'Photo: $photographer / Pexels';
    }
    if (isAiGenerated) {
      return 'AI-generated illustration';
    }
    if (sourceType == MediaSourceType.theMealDb) {
      return 'Photo via TheMealDB';
    }
    if (sourceType == MediaSourceType.wikipedia) {
      return 'Photo via Wikipedia';
    }
    return null;
  }

  @override
  List<Object?> get props => [
        url,
        sourceType,
        photographer,
        photographerUrl,
        altText,
        isAiGenerated,
      ];
}

abstract class MediaResolver {
  /// Resolves recipe photo through the priority chain:
  /// 1. Bundled asset `assets/recipes/<recipeId>.jpg`
  /// 2. Hive / disk cache keyed by `recipeId + normalizedTitle`
  /// 3. Pexels API (strict dish/ingredient alt relevance + uniqueness)
  /// 4. TheMealDB API (closeness match + uniqueness)
  /// 5. Wikipedia REST summary API (food keyword gate + uniqueness)
  /// 6. Optional Gemini image generation (when setting is enabled)
  /// 7. null (triggers DishArt fallback)
  Future<MediaResolutionResult?> resolveRecipeMedia({
    String? recipeId,
    required String recipeTitle,
    String? imageQuery,
    String? cuisine,
    String? mainIngredient,
    bool allowAiIllustration = false,
    Set<String>? usedUrls,
  });

  /// Resolves an ingredient thumbnail photo via MediaResolver in ingredient mode with keyword gate.
  Future<MediaResolutionResult?> resolveIngredientMedia({
    required String ingredientName,
  });

  /// Prefetches and caches photos for the 12 bundled recipes in the background.
  Future<void> prefetchBundledRecipePhotos();
}
