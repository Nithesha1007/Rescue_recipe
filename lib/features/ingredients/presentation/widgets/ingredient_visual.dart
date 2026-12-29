import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../../core/domain/ingredient_emoji.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/debug_logger.dart';
import '../../../recipes/domain/services/media_resolver.dart';
import '../../domain/utils/ingredient_catalog.dart';
import '../../domain/utils/ingredient_media_resolver.dart';

/// Unified ingredient visual used across Add Ingredient, "What can I cook today?",
/// Filter sheet, My Kitchen, Home, Insights, Voice Rescue, and Recipe Detail.
///
/// Order via the shared [MediaResolver]:
/// 1. Local asset (`assets/ingredients/<slug>.png` / `.webp`)
/// 2. Cached local image (`file:...`)
/// 3. Pixabay search (downloaded & cached locally)
/// 4. Specific old emoji (if non-generic)
/// 5. Neutral food icon (`Icons.restaurant_rounded`, never a letter placeholder, no grey container)
class IngredientVisual extends StatefulWidget {
  const IngredientVisual({
    super.key,
    required this.name,
    this.size = 44,
    this.radius = AppRadius.md,
    this.showBorder = false,
  });

  final String name;
  final double size;
  final double radius;
  final bool showBorder;

  static String assetPathFor(String name) {
    final slug = IngredientMediaResolver.slugFor(name);
    return 'assets/ingredients/$slug.png';
  }

  static List<String> get requiredAssetPaths {
    final paths = <String>[];
    for (final cat in IngredientCategory.values) {
      for (final item in IngredientCatalog.getIngredientsForCategory(cat)) {
        paths.add(assetPathFor(item));
      }
    }
    return paths;
  }

  @override
  State<IngredientVisual> createState() => _IngredientVisualState();
}

class _IngredientVisualState extends State<IngredientVisual> {
  static final Map<String, MediaResolutionResult?> _sessionCache = {};
  MediaResolutionResult? _resolved;

  @override
  void initState() {
    super.initState();
    _resolve();
  }

  @override
  void didUpdateWidget(covariant IngredientVisual oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.name != widget.name) {
      _resolve();
    }
  }

  Future<void> _resolve() async {
    final slug = IngredientMediaResolver.slugFor(widget.name);
    if (slug.isEmpty) {
      if (_resolved != null) setState(() => _resolved = null);
      return;
    }

    if (_sessionCache.containsKey(slug)) {
      final cached = _sessionCache[slug];
      if (_resolved != cached) setState(() => _resolved = cached);
      return;
    }

    MediaResolutionResult? result;
    final asset = await IngredientMediaResolver.findBundledCutoutAsset(
      widget.name,
    );
    if (asset != null) {
      result = MediaResolutionResult(
        url: 'asset:$asset',
        sourceType: MediaSourceType.asset,
        altText: widget.name,
      );
    }

    _sessionCache[slug] = result;
    if (mounted) {
      setState(() => _resolved = result);
    }
  }

  @override
  Widget build(BuildContext context) {
    final url = _resolved?.url;

    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: Center(
        child: _buildContent(context, url),
      ),
    );
  }

  Widget _buildContent(BuildContext context, String? url) {
    if (url != null && url.isNotEmpty) {
      if (url.startsWith('asset:')) {
        return ClipRRect(
          borderRadius: BorderRadius.circular(widget.radius),
          child: Image.asset(
            url.substring(6),
            width: widget.size,
            height: widget.size,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => _buildEmojiOrNeutralIcon(context),
          ),
        );
      }
      if (url.startsWith('file:')) {
        return ClipRRect(
          borderRadius: BorderRadius.circular(widget.radius),
          child: Image.file(
            File(url.substring(5)),
            width: widget.size,
            height: widget.size,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => _buildEmojiOrNeutralIcon(context),
          ),
        );
      }
      return ClipRRect(
        borderRadius: BorderRadius.circular(widget.radius),
        child: CachedNetworkImage(
          imageUrl: url,
          width: widget.size,
          height: widget.size,
          fit: BoxFit.cover,
          placeholder: (_, __) => _buildEmojiOrNeutralIcon(context),
          errorWidget: (_, __, ___) => _buildEmojiOrNeutralIcon(context),
        ),
      );
    }
    return _buildEmojiOrNeutralIcon(context);
  }

  Widget _buildEmojiOrNeutralIcon(BuildContext context) {
    final emoji = IngredientEmoji.forIngredient(widget.name);
    final isSpecificEmoji = emoji != IngredientEmoji.fallback && emoji.isNotEmpty;

    if (isSpecificEmoji) {
      return SizedBox(
        width: widget.size,
        height: widget.size,
        child: FittedBox(
          fit: BoxFit.contain,
          child: Text(
            emoji,
            style: AppTypography.largeEmoji,
          ),
        ),
      );
    }

    final slug = IngredientMediaResolver.slugFor(widget.name);
    DebugLogger.general(
      '[IngredientVisual] Missing asset "assets/ingredients/$slug.png" for "${widget.name}", using basket fallback',
    );
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: const FittedBox(
        fit: BoxFit.contain,
        child: Text(
          '🧺',
          style: AppTypography.largeEmoji,
        ),
      ),
    );
  }
}
