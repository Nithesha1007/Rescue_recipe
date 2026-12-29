import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import 'responsive_builder.dart';

/// Unified page scaffold across all top-level tabs and screens.
/// Enforces identical left-margin alignment (20 compact, 28 medium, 40 expanded),
/// Fraunces headline typography, safe area clearance, and consistent layout grid.
class AppPageScaffold extends StatelessWidget {
  const AppPageScaffold({
    super.key,
    this.title,
    this.titleWidget,
    this.subtitle,
    this.actions,
    this.headerLeading,
    this.floatingActionButton,
    this.bottomSheet,
    this.scrollable = false,
    this.pinHeader = true,
    this.padding,
    required this.body,
  });

  final String? title;
  final Widget? titleWidget;
  final String? subtitle;
  final List<Widget>? actions;
  final Widget? headerLeading;
  final Widget? floatingActionButton;
  final Widget? bottomSheet;
  final bool scrollable;
  final bool pinHeader;
  final EdgeInsetsGeometry? padding;
  final Widget body;

  static double horizontalPadding(double width) {
    if (width < 600) return AppSpacing.pageGutter;
    if (width < 840) return AppSpacing.xl;
    return AppSpacing.xxl;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final width = MediaQuery.sizeOf(context).width;

    // Responsive horizontal page padding: 20 compact (<600), 28 medium (600-840), 40 expanded (>840)
    final double pageHorizontalPadding = horizontalPadding(width);

    final hasHeader = title != null || titleWidget != null || subtitle != null || actions != null;

    final scheme = theme.colorScheme;
    final Color titleColor = scheme.brightness == Brightness.dark
        ? scheme.onSurface
        : scheme.secondary;

    final Widget header = hasHeader
        ? Padding(
            padding: EdgeInsets.only(
              left: pageHorizontalPadding,
              right: pageHorizontalPadding,
              top: AppSpacing.lg,
              bottom: AppSpacing.md,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                if (headerLeading != null) ...[
                  headerLeading!,
                  const SizedBox(width: AppSpacing.sm),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (titleWidget != null)
                        titleWidget!
                      else if (title != null)
                        Text(
                          title!,
                          style: theme.textTheme.headlineMedium?.copyWith(
                            fontFamily: AppTypography.headingFont,
                            fontWeight: FontWeight.w700,
                            color: titleColor,
                          ),
                        ),
                      if (subtitle != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          subtitle!,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (actions != null) ...actions!,
              ],
            ),
          )
        : const SizedBox.shrink();

    final defaultPadding = EdgeInsets.symmetric(
      horizontal: pageHorizontalPadding,
      vertical: AppSpacing.sm,
    );

    final Widget scrollableOrStaticBody = scrollable
        ? SingleChildScrollView(
            padding: padding ?? defaultPadding,
            child: !pinHeader && hasHeader
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(
                          top: AppSpacing.sm,
                          bottom: AppSpacing.md,
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            if (headerLeading != null) ...[
                              headerLeading!,
                              const SizedBox(width: AppSpacing.sm),
                            ],
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (titleWidget != null)
                                    titleWidget!
                                  else if (title != null)
                                    Text(
                                      title!,
                                      style: theme.textTheme.headlineMedium?.copyWith(
                                        fontFamily: AppTypography.headingFont,
                                        fontWeight: FontWeight.w700,
                                        color: titleColor,
                                      ),
                                    ),
                                  if (subtitle != null) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      subtitle!,
                                      style: theme.textTheme.bodyMedium?.copyWith(
                                        color: scheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            if (actions != null) ...actions!,
                          ],
                        ),
                      ),
                      body,
                    ],
                  )
                : body,
          )
        : Padding(
            padding: padding ?? defaultPadding,
            child: body,
          );

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (hasHeader && (pinHeader || !scrollable)) header,
        Expanded(
          child: Stack(
            children: [
              Positioned.fill(child: scrollableOrStaticBody),
              if (hasHeader && (pinHeader || !scrollable))
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  height: AppSpacing.lg,
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            scheme.surface,
                            scheme.surface.withValues(alpha: 0.0),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );

    return Scaffold(
      body: SafeArea(
        child: ContentContainer(
          child: content,
        ),
      ),
      floatingActionButton: floatingActionButton,
      bottomSheet: bottomSheet,
    );
  }
}
