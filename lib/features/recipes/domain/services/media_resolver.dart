import 'package:equatable/equatable.dart';

enum MediaSourceType {
  asset,
  cache,
  pexels,
  pixabay,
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
    this.width,
    this.height,
    this.isAiGenerated = false,
    this.isRepresentative = false,
  });

  final String url;
  final MediaSourceType sourceType;
  final String? photographer;
  final String? photographerUrl;
  final String? altText;
  final int? width;
  final int? height;
  final bool isAiGenerated;
  final bool isRepresentative;

  /// Attribution credit string for Recipe Detail page only.
  String? get creditText {
    if (isAiGenerated) {
      return 'AI-generated image';
    }
    if (sourceType == MediaSourceType.pexels &&
        photographer != null &&
        photographer!.isNotEmpty) {
      return 'Photo by $photographer on Pexels';
    }
    if (sourceType == MediaSourceType.pixabay) {
      return 'Images from Pixabay';
    }
    if (sourceType == MediaSourceType.theMealDb) {
      return 'Photo via TheMealDB';
    }
    if (isRepresentative) {
      return 'Representative photo';
    }
    return null;
  }

  /// Short pill label for the bottom-right corner of the card photo.
  String? get shortPillLabel {
    if (isAiGenerated) return 'AI-generated';
    if (sourceType == MediaSourceType.pexels) return 'Pexels';
    if (sourceType == MediaSourceType.pixabay) return 'Pixabay';
    if (sourceType == MediaSourceType.theMealDb) return 'TheMealDB';
    if (isRepresentative) return 'Representative';
    return null;
  }

  @override
  List<Object?> get props => [
        url,
        sourceType,
        photographer,
        photographerUrl,
        altText,
        width,
        height,
        isAiGenerated,
        isRepresentative,
      ];
}

abstract class MediaResolver {
  /// Resolves recipe photo through the V1 priority chain:
  /// 1. Bundled asset `assets/recipes/<recipeId>.jpg`
  /// 2. Versioned Hive/disk cache keyed by `recipeId`
  /// 3. Pexels API (scored landscape candidates, large2x/large)
  /// 4. Pixabay API (if PIXABAY_API_KEY is configured, same scoring)
  /// 5. TheMealDB API (token overlap >= 0.6)
  /// 6. AI food photo (fallback only when allowAiIllustration is true)
  /// 7. null (triggers DishArt fallback)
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
  });

  /// Cycles to the next scored candidate (or null for DishArt) and persists it.
  Future<MediaResolutionResult?> cycleRecipePhoto({
    required String recipeId,
    required String recipeTitle,
    String? imageQuery,
    String? cuisine,
    String? mainIngredient,
    List<String> aliases = const <String>[],
    bool allowAiIllustration = true,
  });

  /// Blacklists [badUrl] for [recipeId] and resolves the next candidate.
  Future<MediaResolutionResult?> reportWrongPhoto({
    required String recipeId,
    required String badUrl,
    required String recipeTitle,
    String? imageQuery,
    String? cuisine,
    String? mainIngredient,
    List<String> aliases = const <String>[],
    bool allowAiIllustration = true,
  });

  /// Clears all cached photo entries and blacklists.
  Future<void> clearPhotoCache();

  /// Resolves an ingredient thumbnail photo via MediaResolver in ingredient mode with keyword gate.
  Future<MediaResolutionResult?> resolveIngredientMedia({
    required String ingredientName,
  });

  /// Prefetches and caches photos for the 12 bundled recipes in the background.
  Future<void> prefetchBundledRecipePhotos();
}
