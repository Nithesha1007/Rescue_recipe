import 'dart:convert';
import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/theme/app_theme.dart';
import '../../domain/entities/recipe.dart';
import '../../domain/services/media_resolver.dart';
import 'dish_art.dart';

/// Renders a real food photo with a DishArt fallback while loading and on error.
/// Supports `asset:`, `file:`, `data:` URIs, and HTTPS URLs with memCacheWidth,
/// FilterQuality.high, and post-decode resolution validation.
class RecipeImage extends StatelessWidget {
  final Recipe recipe;
  final MediaResolutionResult? mediaResult;
  final String? photoUrl;
  final double? height;
  final double? width;
  final BorderRadius? borderRadius;
  final bool enableHero;
  final bool showCreditBadge;
  final bool showIllustrationTag;
  final bool fillParent;

  const RecipeImage({
    super.key,
    required this.recipe,
    this.mediaResult,
    this.photoUrl,
    this.height,
    this.width,
    this.borderRadius,
    this.enableHero = true,
    this.showCreditBadge = false,
    this.showIllustrationTag = false,
    this.fillParent = false,
  });

  @override
  Widget build(BuildContext context) {
    final radius = borderRadius ?? BorderRadius.circular(AppRadius.lg);
    final photo = photoUrl ?? mediaResult?.url;
    final creditText = mediaResult?.creditText;

    final Widget shimmerBox = RecipeImageShimmer(
      height: height ?? 140,
      width: width,
      borderRadius: radius,
    );

    final Widget fallbackArt = DishArt(
      recipe: recipe,
      borderRadius: radius,
      height: height ?? 140,
      width: width,
      showIllustrationTag: showIllustrationTag,
    );

    final Widget imageLayer = LayoutBuilder(
      builder: (context, constraints) {
        final dpr = MediaQuery.devicePixelRatioOf(context);
        final cardWidth = constraints.maxWidth.isFinite && constraints.maxWidth > 0
            ? constraints.maxWidth
            : 360.0;
        final targetCacheWidth = (cardWidth * dpr).round().clamp(160, 1600);

        if (photo == null || photo.isEmpty) {
          return ClipRRect(borderRadius: radius, child: fallbackArt);
        }
        if (photo.startsWith('asset:')) {
          return ClipRRect(
            borderRadius: radius,
            child: Image.asset(
              photo.substring(6),
              fit: BoxFit.cover,
              alignment: Alignment.center,
              filterQuality: FilterQuality.high,
              errorBuilder: (_, __, ___) => fallbackArt,
            ),
          );
        }
        if (photo.startsWith('file:')) {
          return ClipRRect(
            borderRadius: radius,
            child: Image.file(
              File(photo.substring(5)),
              fit: BoxFit.cover,
              alignment: Alignment.center,
              filterQuality: FilterQuality.high,
              errorBuilder: (_, __, ___) => fallbackArt,
            ),
          );
        }
        if (photo.startsWith('data:image/')) {
          final comma = photo.indexOf(',');
          if (comma > 0) {
            try {
              final bytes = base64Decode(photo.substring(comma + 1));
              return ClipRRect(
                borderRadius: radius,
                child: Image.memory(
                  bytes,
                  fit: BoxFit.cover,
                  alignment: Alignment.center,
                  filterQuality: FilterQuality.high,
                  errorBuilder: (_, __, ___) => fallbackArt,
                ),
              );
            } catch (_) {}
          }
          return ClipRRect(borderRadius: radius, child: fallbackArt);
        }

        return ClipRRect(
          borderRadius: radius,
          child: CachedNetworkImage(
            imageUrl: photo,
            fit: BoxFit.cover,
            alignment: Alignment.center,
            filterQuality: FilterQuality.high,
            memCacheWidth: targetCacheWidth,
            fadeInDuration: const Duration(milliseconds: 250),
            placeholder: (_, __) => shimmerBox,
            errorWidget: (_, __, ___) => fallbackArt,
            imageBuilder: (context, imageProvider) => _ResolutionCheckedImage(
              provider: imageProvider,
              minWidthPx: cardWidth >= 200 ? cardWidth * 0.9 : 0,
              fallback: fallbackArt,
            ),
          ),
        );
      },
    );

    final stack = Stack(
      fit: StackFit.expand,
      children: [
        imageLayer,
        if (showCreditBadge && creditText != null)
          Positioned(
            bottom: AppSpacing.xs,
            right: AppSpacing.xs,
            child: GestureDetector(
              onTap: () {
                final pUrl = mediaResult?.photographerUrl;
                if (pUrl != null && pUrl.isNotEmpty) {
                  launchUrl(Uri.parse(pUrl),
                      mode: LaunchMode.externalApplication);
                }
              },
              child: Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xs, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.black45,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Text(
                  creditText,
                  style: AppTypography.cardMicro.copyWith(
                    color: AppColors.white,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),
          ),
      ],
    );

    Widget content =
        fillParent ? stack : AspectRatio(aspectRatio: 16 / 9, child: stack);

    if (enableHero) {
      content = Hero(
        tag: 'recipe_image_${recipe.id}',
        child: content,
      );
    }

    return content;
  }
}

class _ResolutionCheckedImage extends StatefulWidget {
  const _ResolutionCheckedImage({
    required this.provider,
    required this.minWidthPx,
    required this.fallback,
  });

  final ImageProvider provider;
  final double minWidthPx;
  final Widget fallback;

  @override
  State<_ResolutionCheckedImage> createState() =>
      _ResolutionCheckedImageState();
}

class _ResolutionCheckedImageState extends State<_ResolutionCheckedImage> {
  ImageStream? _stream;
  ImageStreamListener? _listener;
  bool _tooSmall = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _resolveSize();
  }

  @override
  void didUpdateWidget(covariant _ResolutionCheckedImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.provider != widget.provider) {
      _tooSmall = false;
      _resolveSize();
    }
  }

  void _resolveSize() {
    if (widget.minWidthPx <= 0) return;
    _stream?.removeListener(_listener!);
    final stream = widget.provider.resolve(createLocalImageConfiguration(context));
    _listener = ImageStreamListener((info, _) {
      if (!mounted) return;
      if (info.image.width < widget.minWidthPx && !_tooSmall) {
        setState(() => _tooSmall = true);
      }
    });
    _stream = stream;
    stream.addListener(_listener!);
  }

  @override
  void dispose() {
    if (_listener != null) {
      _stream?.removeListener(_listener!);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_tooSmall) return widget.fallback;
    return Image(
      image: widget.provider,
      fit: BoxFit.cover,
      alignment: Alignment.center,
      filterQuality: FilterQuality.high,
    );
  }
}


class RecipeImageShimmer extends StatefulWidget {
  const RecipeImageShimmer({
    super.key,
    this.height = 170,
    this.width,
    this.borderRadius,
  });

  final double height;
  final double? width;
  final BorderRadius? borderRadius;

  @override
  State<RecipeImageShimmer> createState() => _RecipeImageShimmerState();
}

class _RecipeImageShimmerState extends State<RecipeImageShimmer>
    with SingleTickerProviderStateMixin {
  AnimationController? _ctrl;
  int _loops = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disableAnim = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (disableAnim) {
      _ctrl?.dispose();
      _ctrl = null;
    } else if (_ctrl == null) {
      _ctrl = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 1200),
      )..addStatusListener((status) {
          if (status == AnimationStatus.completed && _loops < 1 && mounted) {
            _loops++;
            _ctrl?.forward(from: 0);
          }
        });
      _ctrl!.forward();
    }
  }

  @override
  void dispose() {
    _ctrl?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final base = scheme.surfaceContainerHigh;
    final highlight = scheme.surfaceContainerLowest;

    return ClipRRect(
      borderRadius: widget.borderRadius ?? BorderRadius.zero,
      child: SizedBox(
        height: widget.height,
        width: widget.width ?? double.infinity,
        child: _ctrl == null
            ? ColoredBox(color: base)
            : AnimatedBuilder(
                animation: _ctrl!,
                builder: (context, _) {
                  final pos = -1.0 + (_ctrl!.value * 3.0);
                  return DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment(pos - 1, 0),
                        end: Alignment(pos + 1, 0),
                        colors: [base, highlight, base],
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }
}
