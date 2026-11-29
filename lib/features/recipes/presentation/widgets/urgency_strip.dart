import 'package:flutter/material.dart';

import '../../../../core/domain/ingredient_emoji.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../ingredients/domain/entities/ingredient.dart';

/// "Use first" strip replacing the bulky radar with compact horizontal chips (emoji + name + time text).
class UrgencyStrip extends StatelessWidget {
  const UrgencyStrip({
    super.key,
    required this.expiringItems,
    required this.activeFocusIngredient,
    required this.onTapItem,
  });

  final List<Ingredient> expiringItems;
  final String? activeFocusIngredient;
  final ValueChanged<String> onTapItem;

  @override
  Widget build(BuildContext context) {
    if (expiringItems.isEmpty) return const SizedBox.shrink();

    final today = DateTime.now();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 2),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  'Use first',
                  style: context.text.labelMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: AppColors.orange,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Flexible(
                child: Text(
                  'Tap to prioritize',
                  style: context.text.bodySmall?.copyWith(
                    color: context.colors.onSurfaceVariant,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        SizedBox(
          height: 38,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
            scrollDirection: Axis.horizontal,
            itemCount: expiringItems.length,
            separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.xs),
            itemBuilder: (context, index) {
              final item = expiringItems[index];
              final isFocused = activeFocusIngredient != null &&
                  activeFocusIngredient!.toLowerCase() == item.name.toLowerCase();

              final days = item.daysLeft(today: today);
              final timeText = days == null
                  ? 'No date'
                  : days < 0
                      ? 'Expired'
                      : days == 0
                          ? 'Today'
                          : days == 1
                              ? 'Tomorrow'
                              : '${days}d left';

              final emoji = IngredientEmoji.forIngredient(item.name);

              return _CompactUseFirstChip(
                emoji: emoji,
                name: item.displayName,
                timeText: timeText,
                isCritical: days != null && days <= 1,
                isFocused: isFocused,
                onTap: () => onTapItem(item.name),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _CompactUseFirstChip extends StatelessWidget {
  const _CompactUseFirstChip({
    required this.emoji,
    required this.name,
    required this.timeText,
    required this.isCritical,
    required this.isFocused,
    required this.onTap,
  });

  final String emoji;
  final String name;
  final String timeText;
  final bool isCritical;
  final bool isFocused;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final chipColor = isFocused
        ? AppColors.orange.withValues(alpha: 0.18)
        : (isCritical
            ? AppColors.critical.withValues(alpha: 0.08)
            : theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.45));

    final borderColor = isFocused
        ? AppColors.orange
        : (isCritical
            ? AppColors.critical.withValues(alpha: 0.3)
            : theme.dividerColor.withValues(alpha: 0.2));

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.pill),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: chipColor,
          borderRadius: BorderRadius.circular(AppRadius.pill),
          border: Border.all(color: borderColor, width: isFocused ? 1.5 : 1),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(emoji, style: context.text.bodyMedium),
            const SizedBox(width: 5),
            Text(
              name,
              style: context.text.labelSmall?.copyWith(
                fontWeight: FontWeight.bold,
                color: isFocused ? AppColors.orange : theme.colorScheme.onSurface,
              ),
            ),
            const SizedBox(width: 4),
            Text(
              '• $timeText',
              style: AppTypography.cardMicro.copyWith(
                color: isCritical ? AppColors.critical : AppColors.inkSoft,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
