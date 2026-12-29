import 'dart:ui' as ui;

import 'package:flutter/services.dart';

import '../../../../core/domain/ingredient_vocabulary.dart';
import '../../../recipes/domain/services/media_resolver.dart';

enum IngredientMediaKind {
  photo,
  alphaCutout,
  whiteCutout,
  emoji,
}

class IngredientMediaResult {
  const IngredientMediaResult({
    required this.kind,
    this.assetPath,
    this.networkUrl,
    this.creditText,
  });

  final IngredientMediaKind kind;
  final String? assetPath;
  final String? networkUrl;
  final String? creditText;

  bool get isCutout =>
      kind == IngredientMediaKind.alphaCutout ||
      kind == IngredientMediaKind.whiteCutout;
}

/// Resolves ingredient hero media in priority order:
/// 1. Bundled cutout asset `assets/ingredients/<slug>.webp`
/// 2. Cached / Pexels / Wikipedia / TheMealDB via [MediaResolver]
/// 3. Emoji fallback
///
/// Also inspects image corner pixels / alpha to classify cutouts vs photos.
class IngredientMediaResolver {
  const IngredientMediaResolver._();

  /// Explicit ingredient id -> PNG filename map for multi-word, camelCase,
  /// or alias ids so every bundled `assets/ingredients/<id>.png` resolves.
  static const Map<String, String> explicitIdToFile = {
    'cookingoil': 'cooking_oil.png',
    'cooking_oil': 'cooking_oil.png',
    'oil': 'cooking_oil.png',
    'mustardseeds': 'mustard_seeds.png',
    'mustard_seeds': 'mustard_seeds.png',
    'chilipowder': 'chili_powder.png',
    'chili_powder': 'chili_powder.png',
    'corianderpowder': 'coriander_powder.png',
    'coriander_powder': 'coriander_powder.png',
    'garammasala': 'garam_masala.png',
    'garam_masala': 'garam_masala.png',
    'toordal': 'toor_dal.png',
    'toor_dal': 'toor_dal.png',
    'moongdal': 'moong_dal.png',
    'moong_dal': 'moong_dal.png',
    'uraddal': 'urad_dal.png',
    'urad_dal': 'urad_dal.png',
    'chanadal': 'chana_dal.png',
    'chana_dal': 'chana_dal.png',
    'freshcream': 'fresh_cream.png',
    'fresh_cream': 'fresh_cream.png',
    'condensedmilk': 'condensed_milk.png',
    'condensed_milk': 'condensed_milk.png',
    'dryfish': 'dry_fish.png',
    'dry_fish': 'dry_fish.png',
    'chickenliver': 'chicken_liver.png',
    'chicken_liver': 'chicken_liver.png',
    'bellpepper': 'bell_pepper.png',
    'bell_pepper': 'bell_pepper.png',
    'capsicum': 'bell_pepper.png',
    'greenchili': 'green_chili.png',
    'green_chili': 'green_chili.png',
    'sweetpotato': 'sweet_potato.png',
    'sweet_potato': 'sweet_potato.png',
    'greenpeas': 'green_peas.png',
    'green_peas': 'green_peas.png',
  };

  static String slugFor(String ingredientName) {
    final trimmed = ingredientName.trim();
    if (trimmed.isEmpty) return '';
    // Convert camelCase (e.g. toorDal) to snake_case before vocabulary lookup
    final snake = trimmed
        .replaceAllMapped(
          RegExp(r'([a-z])([A-Z])'),
          (m) => '${m[1]}_${m[2]}',
        )
        .toLowerCase();
    final canonical = IngredientVocabulary.resolve(
      snake.replaceAll('_', ' '),
    ).trim().toLowerCase();
    final slug = canonical.replaceAll(RegExp(r'\s+'), '_');
    final mapped = explicitIdToFile[slug] ?? explicitIdToFile[snake];
    if (mapped != null) {
      return mapped.replaceFirst(RegExp(r'\.png$'), '');
    }
    return slug;
  }

  static Future<String?> findBundledCutoutAsset(
    String ingredientName, {
    AssetBundle? bundle,
  }) async {
    final slug = slugFor(ingredientName);
    if (slug.isEmpty) return null;
    final loader = bundle ?? rootBundle;
    for (final path in [
      'assets/ingredients/$slug.png',
      'assets/ingredients/$slug.webp',
      'assets/ingredients/$slug.jpg',
      'assets/images/ingredients/$slug.png',
      'assets/images/ingredients/$slug.webp',
      'assets/images/ingredients/$slug.jpg',
    ]) {
      try {
        await loader.load(path);
        return path;
      } catch (_) {}
    }
    return null;
  }

  static Future<IngredientMediaResult> resolve(
    String ingredientName, {
    AssetBundle? bundle,
    MediaResolver? mediaResolver,
  }) async {
    // 1. Bundled local asset
    final asset = await findBundledCutoutAsset(ingredientName, bundle: bundle);
    if (asset != null) {
      return IngredientMediaResult(
        kind: asset.endsWith('.jpg')
            ? IngredientMediaKind.whiteCutout
            : IngredientMediaKind.alphaCutout,
        assetPath: asset,
      );
    }

    return const IngredientMediaResult(kind: IngredientMediaKind.emoji);
  }

  /// Pure-Dart cutout detector over raw RGBA bytes ([width] * [height] * 4).
  /// Returns [IngredientMediaKind.alphaCutout] if any of the 4 corners has
  /// alpha < 240, [IngredientMediaKind.whiteCutout] if all 4 corners are near
  /// white (RGB >= 235), and [IngredientMediaKind.photo] otherwise.
  static IngredientMediaKind classifyRgbaCorners(
    Uint8List rgba,
    int width,
    int height,
  ) {
    if (width <= 0 || height <= 0 || rgba.length < width * height * 4) {
      return IngredientMediaKind.photo;
    }

    final corners = <(int, int)>[
      (0, 0),
      (width - 1, 0),
      (0, height - 1),
      (width - 1, height - 1),
    ];

    var allNearWhite = true;
    for (final (x, y) in corners) {
      final idx = (y * width + x) * 4;
      final r = rgba[idx];
      final g = rgba[idx + 1];
      final b = rgba[idx + 2];
      final a = rgba[idx + 3];
      if (a < 240) {
        return IngredientMediaKind.alphaCutout;
      }
      if (r < 235 || g < 235 || b < 235) {
        allNearWhite = false;
      }
    }

    return allNearWhite
        ? IngredientMediaKind.whiteCutout
        : IngredientMediaKind.photo;
  }

  static Future<IngredientMediaKind> classifyImage(ui.Image image) async {
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      if (data == null) return IngredientMediaKind.photo;
      return classifyRgbaCorners(
        data.buffer.asUint8List(),
        image.width,
        image.height,
      );
    } catch (_) {
      return IngredientMediaKind.photo;
    }
  }
}
