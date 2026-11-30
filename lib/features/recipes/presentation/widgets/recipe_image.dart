import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../core/theme/app_theme.dart';
import '../../domain/entities/recipe.dart';
import '../../domain/services/media_resolver.dart';
import 'dish_art.dart';

/// Renders a real food photo with a DishArt fallback.
///
/// By default wraps content in an `AspectRatio(16/9)` widget so it can be
/// dropped anywhere without an explicit height constraint.
///
/// Pass `fillParent: true` when the parent already supplies tight height+width
/// constraints (e.g. `SizedBox.expand` inside a `Stack`) – this skips the
/// AspectRatio so the image fills the full parent area without distorting the
/// card layout.
class RecipeImage extends StatelessWidget {
  final Recipe recipe;
  final MediaResolutionResult? mediaResult;
  final String? photoUrl;
  final double? height;
  final double? width;
  final BorderRadius? borderRadius;
  final bool enableHero;
  final bool showCreditBadge;

  /// When true, the widget fills its parent's constraints exactly
  /// (no AspectRatio wrapper). Use inside a sized Stack / SizedBox.expand.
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
    this.fillParent = false,
  });

  @override
  Widget build(BuildContext context) {
    final radius = borderRadius ?? BorderRadius.circular(AppRadius.lg);
    final photo = photoUrl ?? mediaResult?.url;
    final creditText = mediaResult?.creditText;

    // Build the image layer: real photo with shimmer placeholder, DishArt only
    // as last-resort fallback (no photo URL and no network).
    final imageLayer = photo != null && photo.isNotEmpty
        ? ClipRRect(
            borderRadius: radius,
            child: CachedNetworkImage(
              imageUrl: photo,
              fit: BoxFit.cover,
              fadeInDuration: AppDurations.normal,
              placeholder: (context, url) => _ShimmerPlaceholder(radius: radius),
              errorWidget: (context, url, error) => DishArt(
                recipe: recipe,
                borderRadius: radius,
                height: height ?? 140,
                width: width,
              ),
            ),
          )
        : ClipRRect(
            borderRadius: radius,
            child: DishArt(
              recipe: recipe,
              borderRadius: radius,
              height: height ?? 140,
              width: width,
            ),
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

    // When fillParent=true, skip the AspectRatio wrapper so parent size wins.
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

// ── Shimmer placeholder ───────────────────────────────────────────────────────
class _ShimmerPlaceholder extends StatefulWidget {
  const _ShimmerPlaceholder({required this.radius});
  final BorderRadius radius;

  @override
  State<_ShimmerPlaceholder> createState() => _ShimmerPlaceholderState();
}

class _ShimmerPlaceholderState extends State<_ShimmerPlaceholder>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  )..repeat();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, _) => ClipRRect(
        borderRadius: widget.radius,
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: const Alignment(-1.5, 0),
              end: const Alignment(1.5, 0),
              colors: [
                AppColors.cream,
                AppColors.cream.withValues(alpha: 0.5),
                AppColors.cream,
              ],
              stops: [
                (_ctrl.value - 0.3).clamp(0.0, 1.0),
                _ctrl.value.clamp(0.0, 1.0),
                (_ctrl.value + 0.3).clamp(0.0, 1.0),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
