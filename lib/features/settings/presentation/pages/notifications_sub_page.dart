import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_page_scaffold.dart';
import '../../../../core/widgets/settings_tile.dart';
import '../cubit/settings_cubit.dart';

class NotificationsSubPage extends StatelessWidget {
  const NotificationsSubPage({super.key});

  @override
  Widget build(BuildContext context) {
    final prefs = context.watch<SettingsCubit>().state.preferences;
    final cubit = context.read<SettingsCubit>();

    return AppPageScaffold(
      title: 'Notifications & Alerts',
      body: SingleChildScrollView(
        child: Column(
          children: [
            SettingsSection(
              title: 'Expiry Alerts',
              children: [
                SettingsTile(
                  icon: Icons.notifications_active_outlined,
                  title: 'Daily Expiry Reminder',
                  subtitle: 'Daily check of ingredients nearing expiration',
                  trailing: Switch(
                    value: prefs.notificationsEnabled,
                    activeTrackColor: AppColors.orange,
                    onChanged: (val) {
                      cubit.updatePreferences(prefs.copyWith(notificationsEnabled: val));
                    },
                  ),
                ),
                SettingsTile(
                  icon: Icons.schedule_rounded,
                  title: 'Reminder Time',
                  subtitle: '${prefs.notifyHour.toString().padLeft(2, '0')}:${prefs.notifyMinute.toString().padLeft(2, '0')}',
                  trailing: TextButton(
                    onPressed: prefs.notificationsEnabled
                        ? () async {
                            final time = await showTimePicker(
                              context: context,
                              initialTime: TimeOfDay(hour: prefs.notifyHour, minute: prefs.notifyMinute),
                            );
                            if (time != null) {
                              cubit.updatePreferences(prefs.copyWith(
                                notifyHour: time.hour,
                                notifyMinute: time.minute,
                              ));
                            }
                          }
                        : null,
                    child: const Text('Change'),
                  ),
                ),
                SettingsTile(
                  icon: Icons.warning_amber_rounded,
                  title: 'Critical Expiry Alert',
                  subtitle: 'Notify on the morning food expires',
                  trailing: Switch(
                    value: prefs.notifyOnExpiryDay,
                    activeTrackColor: AppColors.orange,
                    onChanged: prefs.notificationsEnabled
                        ? (val) => cubit.updatePreferences(prefs.copyWith(notifyOnExpiryDay: val))
                        : null,
                  ),
                ),
                SettingsTile(
                  icon: Icons.event_available_rounded,
                  title: 'Advance Warning',
                  subtitle: 'Notify 1 day before expiration',
                  trailing: Switch(
                    value: prefs.notifyDayBefore,
                    activeTrackColor: AppColors.orange,
                    onChanged: prefs.notificationsEnabled
                        ? (val) => cubit.updatePreferences(prefs.copyWith(notifyDayBefore: val))
                        : null,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
