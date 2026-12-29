import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import 'app_card.dart';
import 'icon_badge.dart';

class SettingsSection extends StatelessWidget {
  const SettingsSection({
    super.key,
    this.title,
    this.uppercase = false,
    required this.children,
  });

  final String? title;
  final bool uppercase;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final hairline = context.tokens.hairline;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title != null) ...[
            Padding(
              padding: const EdgeInsets.only(
                left: AppSpacing.xs,
                bottom: AppSpacing.sm,
                top: AppSpacing.xs,
              ),
              child: Row(
                children: [
                  Container(
                    width: 14,
                    height: 3,
                    decoration: BoxDecoration(
                      color: AppColors.orange,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      uppercase ? title!.toUpperCase() : title!,
                      style: text.labelMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (int i = 0; i < children.length; i++) ...[
                  children[i],
                  if (i < children.length - 1)
                    Divider(
                      height: AppSizes.divider,
                      thickness: AppSizes.divider,
                      indent: 68,
                      endIndent: AppSpacing.md,
                      color: hairline,
                    ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class SettingsTile extends StatelessWidget {
  const SettingsTile({
    super.key,
    this.icon,
    required this.title,
    this.subtitle,
    this.value,
    this.trailing,
    this.bottomControl,
    this.onTap,
  });

  final IconData? icon;
  final String title;
  final String? subtitle;
  final String? value;
  final Widget? trailing;
  final Widget? bottomControl;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);

    return LayoutBuilder(
      builder: (context, constraints) {
        final bool isLongValue = value != null && value!.length > 14;
        final bool dropTrailingBelow =
            (trailing != null || value != null || onTap != null) &&
                (constraints.maxWidth < 280 ||
                    textScale > 1.3 ||
                    (isLongValue && constraints.maxWidth < 360));
        final double maxPillWidth = dropTrailingBelow
            ? (constraints.maxWidth - 88).clamp(64.0, 260.0)
            : (constraints.maxWidth * 0.42).clamp(64.0, 180.0);

        final Widget? resolvedTrailing = trailing ??
            (value != null || onTap != null
                ? Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (value != null)
                        Flexible(
                          child: ConstrainedBox(
                            constraints: BoxConstraints(maxWidth: maxPillWidth),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.sm,
                                vertical: AppSpacing.xs,
                              ),
                              decoration: BoxDecoration(
                                color: scheme.surfaceContainerHigh,
                                borderRadius: BorderRadius.circular(AppRadius.pill),
                                border: Border.all(color: context.tokens.hairline),
                              ),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  value!,
                                  maxLines: 1,
                                  style: text.labelMedium?.copyWith(
                                    color: scheme.onSurface,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      if (onTap != null) ...[
                        if (value != null) const SizedBox(width: AppSpacing.xs),
                        Icon(
                          Icons.chevron_right_rounded,
                          size: AppSizes.iconSm,
                          color: scheme.onSurfaceVariant,
                        ),
                      ],
                    ],
                  )
                : null);

        final Widget textContent = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              title,
              style: text.titleSmall?.copyWith(
                fontWeight: FontWeight.w600,
                color: scheme.onSurface,
              ),
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 2),
              Text(
                subtitle!,
                style: text.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        );

        final Widget rowBody;
        if (dropTrailingBelow) {
          rowBody = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  if (icon != null) ...[
                    IconBadge(icon: icon!),
                    const SizedBox(width: AppSpacing.md),
                  ],
                  Expanded(child: textContent),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Padding(
                padding: EdgeInsets.only(left: icon != null ? 52 : 0),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: resolvedTrailing,
                ),
              ),
            ],
          );
        } else {
          rowBody = Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (icon != null) ...[
                IconBadge(icon: icon!),
                const SizedBox(width: AppSpacing.md),
              ],
              Expanded(child: textContent),
              if (resolvedTrailing != null) ...[
                const SizedBox(width: AppSpacing.sm),
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: resolvedTrailing,
                ),
              ],
            ],
          );
        }

        final Widget content = ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 60),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.md,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                rowBody,
                if (bottomControl != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  bottomControl!,
                ],
              ],
            ),
          ),
        );

        if (onTap != null) {
          return InkWell(
            onTap: onTap,
            child: content,
          );
        }

        return content;
      },
    );
  }
}
