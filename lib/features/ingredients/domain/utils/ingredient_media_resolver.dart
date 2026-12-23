import 'dart:ui' as ui;

import 'package:flutter/services.dart';

import '../../../../core/di/injection.dart';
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

  static String slugFor(String ingredientName) {
    final canonical = IngredientVocabulary.resolve(ingredientName).trim().toLowerCase();
    return canonical.replaceAll(RegExp(r'\s+'), '_');
  }

  static Future<String?> findBundledCutoutAsset(
    String ingredientName, {
    AssetBundle? bundle,
  }) async {
    final slug = slugFor(ingredientName);
    if (slug.isEmpty) return null;
    final path = 'assets/ingredients/$slug.webp';
    try {
      await (bundle ?? rootBundle).load(path);
      return path;
    } catch (_) {
      return null;
    }
  }

  static Future<IngredientMediaResult> resolve(
    String ingredientName, {
    AssetBundle? bundle,
    MediaResolver? mediaResolver,
  }) async {
    // 1. Bundled cutout asset
    final asset = await findBundledCutoutAsset(ingredientName, bundle: bundle);
    if (asset != null) {
      return IngredientMediaResult(
        kind: IngredientMediaKind.alphaCutout,
        assetPath: asset,
      );
    }

    // 2. Cache -> Pexels -> Wikipedia -> TheMealDB via MediaResolver
    final resolver =
        mediaResolver ?? (sl.isRegistered<MediaResolver>() ? sl<MediaResolver>() : null);
    if (resolver != null) {
      try {
        final res = await resolver.resolveIngredientMedia(
          ingredientName: ingredientName,
        );
        if (res != null && res.url.isNotEmpty) {
          return IngredientMediaResult(
            kind: IngredientMediaKind.photo,
            networkUrl: res.url,
            creditText: res.creditText,
          );
        }
      } catch (_) {}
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
