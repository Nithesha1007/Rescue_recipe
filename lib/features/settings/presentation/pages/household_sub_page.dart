import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/widgets/app_page_scaffold.dart';
import '../../../../core/widgets/settings_tile.dart';
import '../cubit/settings_cubit.dart';

class HouseholdSubPage extends StatelessWidget {
  const HouseholdSubPage({super.key});

  @override
  Widget build(BuildContext context) {
    final prefs = context.watch<SettingsCubit>().state.preferences;
    final cubit = context.read<SettingsCubit>();
    final theme = Theme.of(context);

    return AppPageScaffold(
      title: 'Household & Portions',
      body: SingleChildScrollView(
        child: Column(
          children: [
            SettingsSection(
              title: 'Portion Settings',
              children: [
                SettingsTile(
                  icon: Icons.people_outline_rounded,
                  title: 'Household Size',
                  subtitle: 'Number of people in your household',
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.remove_circle_outline_rounded),
                        onPressed: prefs.householdSize > 1
                            ? () => cubit.updatePreferences(prefs.copyWith(householdSize: prefs.householdSize - 1))
                            : null,
                      ),
                      Text('${prefs.householdSize}', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                      IconButton(
                        icon: const Icon(Icons.add_circle_outline_rounded),
                        onPressed: prefs.householdSize < 12
                            ? () => cubit.updatePreferences(prefs.copyWith(householdSize: prefs.householdSize + 1))
                            : null,
                      ),
                    ],
                  ),
                ),
                SettingsTile(
                  icon: Icons.flatware_rounded,
                  title: 'Default Recipe Servings',
                  subtitle: 'Recipes will default to this serving size',
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.remove_circle_outline_rounded),
                        onPressed: prefs.defaultServings > 1
                            ? () => cubit.updatePreferences(prefs.copyWith(defaultServings: prefs.defaultServings - 1))
                            : null,
                      ),
                      Text('${prefs.defaultServings}', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                      IconButton(
                        icon: const Icon(Icons.add_circle_outline_rounded),
                        onPressed: prefs.defaultServings < 12
                            ? () => cubit.updatePreferences(prefs.copyWith(defaultServings: prefs.defaultServings + 1))
                            : null,
                      ),
                    ],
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
