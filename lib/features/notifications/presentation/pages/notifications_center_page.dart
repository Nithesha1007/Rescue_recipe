import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_page_scaffold.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../ingredients/presentation/cubit/inventory_cubit.dart';
import '../../../ingredients/presentation/cubit/inventory_state.dart';
import '../../../shell/presentation/cubit/navigation_cubit.dart';

enum NotificationCategory {
  expiringSoon('Expiring Soon', Icons.warning_amber_rounded, AppColors.orange),
  expired('Expired', Icons.error_outline_rounded, AppColors.critical),
  cooking('Cooking', Icons.soup_kitchen_rounded, AppColors.low),
  shopping('Shopping', Icons.shopping_cart_outlined, AppColors.confettiBlue),
  weeklyReport('Weekly Report', Icons.insights_rounded, AppColors.confettiPurple);

  final String label;
  final IconData icon;
  final Color color;
  const NotificationCategory(this.label, this.icon, this.color);
}

class AppNotificationItem {
  final String id;
  final String title;
  final String body;
  final NotificationCategory category;
  final DateTime timestamp;
  final bool isRead;
  final VoidCallback? onTap;

  const AppNotificationItem({
    required this.id,
    required this.title,
    required this.body,
    required this.category,
    required this.timestamp,
    this.isRead = false,
    this.onTap,
  });
}

class NotificationsCenterPage extends StatelessWidget {
  const NotificationsCenterPage({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;

    return BlocBuilder<InventoryCubit, InventoryState>(
      builder: (context, invState) {
        final List<AppNotificationItem> notifications = [];
        final now = DateTime.now();

        if (invState is InventoryLoaded) {
          for (final item in invState.items) {
            final days = item.daysLeft(today: now);
            if (days != null && days <= 0) {
              notifications.add(
                AppNotificationItem(
                  id: 'exp_${item.id}',
                  title: '${item.displayName} is expired',
                  body: 'Look, smell, and taste to decide if edible or discard.',
                  category: NotificationCategory.expired,
                  timestamp: now.subtract(const Duration(hours: 2)),
                  onTap: () {
                    context.read<NavigationCubit>().select(NavTab.kitchen);
                    Navigator.pop(context);
                  },
                ),
              );
            } else if (days != null && days <= 2) {
              notifications.add(
                AppNotificationItem(
                  id: 'soon_${item.id}',
                  title: '${item.displayName} expires in $days ${days == 1 ? "day" : "days"}',
                  body: 'Tap to find rescue recipes to cook this today.',
                  category: NotificationCategory.expiringSoon,
                  timestamp: now.subtract(const Duration(hours: 4)),
                  onTap: () {
                    context.read<NavigationCubit>().select(NavTab.recipes);
                    Navigator.pop(context);
                  },
                ),
              );
            }
          }
        }

        // Add a helpful sample weekly report notification
        notifications.add(
          AppNotificationItem(
            id: 'weekly_rep',
            title: 'Weekly Food Rescue Summary',
            body: 'You kept fresh ingredients active and built your streak! Tap to view insights.',
            category: NotificationCategory.weeklyReport,
            timestamp: now.subtract(const Duration(days: 1)),
            onTap: () {
              context.read<NavigationCubit>().select(NavTab.insights);
              Navigator.pop(context);
            },
          ),
        );

        return AppPageScaffold(
          title: 'Notifications',
          subtitle: 'Expiring alerts, cooking reminders, and reports',
          scrollable: false,
          body: notifications.isEmpty
              ? const EmptyState(
                  icon: Icons.notifications_none_rounded,
                  title: 'No notifications',
                  message: 'You have no pending alerts or expiry warnings right now.',
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  itemCount: notifications.length,
                  separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.sm),
                  itemBuilder: (ctx, idx) {
                    final n = notifications[idx];
                    return InkWell(
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      onTap: n.onTap,
                      child: AppCard(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: n.category.color.withValues(alpha: 0.15),
                              ),
                              child: Icon(n.category.icon, color: n.category.color, size: 20),
                            ),
                            const SizedBox(width: AppSpacing.md),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Expanded(
                                        child: Text(
                                          n.title,
                                          style: text.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      Text(
                                        n.category.label,
                                        style: text.labelSmall?.copyWith(color: n.category.color, fontWeight: FontWeight.bold),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    n.body,
                                    style: text.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        );
      },
    );
  }
}
