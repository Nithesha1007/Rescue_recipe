import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_page_scaffold.dart';
import '../../../../core/widgets/settings_tile.dart';
import '../cubit/settings_cubit.dart';
import '../cubit/settings_state.dart';

class AppearanceSubPage extends StatelessWidget {
  const AppearanceSubPage({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppPageScaffold(
      title: 'Appearance',
      subtitle: 'Customize theme and display options',
      scrollable: true,
      body: BlocBuilder<SettingsCubit, SettingsState>(
        builder: (context, state) {
          final prefs = state.preferences;
          final cubit = context.read<SettingsCubit>();

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppCard(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Theme Mode', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Choose between Light, Dark, or System theme',
                      style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.sm,
                      children: ThemeMode.values.map((mode) {
                        final isSel = prefs.themeMode == mode;
                        final label = switch (mode) {
                          ThemeMode.system => 'System Default',
                          ThemeMode.light => 'Light',
                          ThemeMode.dark => 'Dark',
                        };
                        final icon = switch (mode) {
                          ThemeMode.system => Icons.brightness_auto_rounded,
                          ThemeMode.light => Icons.light_mode_rounded,
                          ThemeMode.dark => Icons.dark_mode_rounded,
                        };

                        return ChoiceChip(
                          avatar: Icon(icon, size: 18, color: isSel ? theme.colorScheme.onPrimary : null),
                          label: Text(label),
                          selected: isSel,
                          selectedColor: AppColors.orange,
                          labelStyle: TextStyle(
                            color: isSel ? theme.colorScheme.onPrimary : null,
                            fontWeight: isSel ? FontWeight.bold : null,
                          ),
                          onSelected: (sel) {
                            if (sel) cubit.setThemeMode(mode);
                          },
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              const SettingsSection(
                title: 'Display Information',
                children: [
                  SettingsTile(
                    icon: Icons.contrast_rounded,
                    title: 'High Contrast Palette',
                    subtitle: 'Designed for WCAG AA compliance with warm rescue tones.',
                  ),
                  SettingsTile(
                    icon: Icons.text_fields_rounded,
                    title: 'Adaptive Layout',
                    subtitle: 'Supports up to 200% text scale and narrow screens without clipping.',
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}
