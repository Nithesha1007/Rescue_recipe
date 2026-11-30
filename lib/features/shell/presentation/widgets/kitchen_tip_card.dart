import 'package:flutter/material.dart';

import '../../../../core/l10n/l10n_extensions.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_card.dart';
import '../../domain/entities/kitchen_tip.dart';

class KitchenTipCard extends StatelessWidget {
  const KitchenTipCard({
    super.key,
    required this.tip,
    required this.onNext,
    required this.onSpeak,
    this.isSpeaking = false,
  });

  final KitchenTip tip;
  final VoidCallback onNext;
  final VoidCallback onSpeak;
  final bool isSpeaking;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;

    return AppCard(
      color: theme.colorScheme.primaryContainer.withValues(alpha: 0.3),
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: AppSizes.homeTipIllustration,
                height: AppSizes.homeTipIllustration,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: theme.colorScheme.primaryContainer,
                  shape: BoxShape.circle,
                ),
                child: Text(tip.emoji, style: AppTypography.displayEmoji),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  tip.title,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: isSpeaking ? l10n.homeTipStop : l10n.homeTipSpeak,
                    onPressed: onSpeak,
                    icon: Icon(
                      isSpeaking
                          ? Icons.stop_circle_outlined
                          : Icons.volume_up_rounded,
                      size: AppSizes.iconSm,
                    ),
                    constraints: const BoxConstraints.tightFor(
                      width: AppSizes.minTap,
                      height: AppSizes.minTap,
                    ),
                    padding: EdgeInsets.zero,
                  ),
                  IconButton(
                    tooltip: l10n.homeNextTip,
                    onPressed: onNext,
                    icon: const Icon(Icons.refresh_rounded,
                        size: AppSizes.iconSm),
                    constraints: const BoxConstraints.tightFor(
                      width: AppSizes.minTap,
                      height: AppSizes.minTap,
                    ),
                    padding: EdgeInsets.zero,
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          LayoutBuilder(
            builder: (context, constraints) {
              final stack =
                  constraints.maxWidth < AppSizes.homeTipStackBreakpoint ||
                      MediaQuery.textScalerOf(context).scale(1) > 1.3;
              final doBlock = _TipInstruction(
                label: l10n.homeTipDo,
                text: tip.doText,
                icon: Icons.check_circle_rounded,
                color: AppColors.low,
              );
              final dontBlock = _TipInstruction(
                label: l10n.homeTipDont,
                text: tip.dontText,
                icon: Icons.cancel_rounded,
                color: AppColors.critical,
              );

              if (stack) {
                return Column(
                  children: [
                    doBlock,
                    const SizedBox(height: AppSpacing.sm),
                    dontBlock,
                  ],
                );
              }

              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: doBlock),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(child: dontBlock),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _TipInstruction extends StatelessWidget {
  const _TipInstruction({
    required this.label,
    required this.text,
    required this.icon,
    required this.color,
  });

  final String label;
  final String text;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: AppSizes.iconSm, color: color),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: color,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(text, style: theme.textTheme.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
