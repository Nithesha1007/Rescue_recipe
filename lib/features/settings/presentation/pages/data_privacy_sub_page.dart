import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_page_scaffold.dart';
import '../../../../core/widgets/settings_tile.dart';
import '../../../ingredients/data/datasources/demo_ingredients.dart';
import '../../../ingredients/presentation/cubit/inventory_cubit.dart';
import '../../../ingredients/presentation/cubit/inventory_state.dart';
import '../../../insights/presentation/cubit/insights_cubit.dart';
import '../../../recipes/domain/services/media_resolver.dart';
import '../../../recipes/presentation/widgets/recipe_photos.dart';
import '../cubit/settings_cubit.dart';

class DataPrivacySubPage extends StatelessWidget {
  const DataPrivacySubPage({super.key});

  Future<void> _exportData(BuildContext context) async {
    final inventoryState = context.read<InventoryCubit>().state;
    final inventory = inventoryState is InventoryLoaded ? inventoryState.items : [];
    final insights = context.read<InsightsCubit>().state.summary;
    final prefs = context.read<SettingsCubit>().state.preferences;

    final exportMap = {
      'app': 'RescueRecipe',
      'exportedAt': DateTime.now().toIso8601String(),
      'inventoryCount': inventory.length,
      'inventory': inventory
          .map((i) => {
                'id': i.id,
                'name': i.name,
                'quantity': i.quantity,
                'unit': i.unit,
                'expiryDate': i.expiryDate?.toIso8601String(),
                'storage': i.storage.displayName,
              })
          .toList(),
      'insights': insights != null
          ? {
              'rescuedCount': insights.rescuedCount,
              'usedCount': insights.usedCount,
              'discardedCount': insights.discardedCount,
              'estimatedMoneySaved': insights.estimatedMoneySaved,
              'currentStreak': insights.currentStreak,
              'rescueScore': insights.rescueScore,
            }
          : null,
      'preferences': {
        'diet': prefs.diet.displayName,
        'guideLanguage': prefs.guideLanguage.label,
        'voiceLanguage': prefs.voiceInputLanguage.label,
      },
    };

    final jsonStr = const JsonEncoder.withIndent('  ').convert(exportMap);
    await SharePlus.instance.share(ShareParams(
      text: jsonStr,
      subject: 'RescueRecipe_Backup_${DateTime.now().millisecondsSinceEpoch}.json',
    ));
  }

  void _confirmDeleteAll(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        title: const Text('Delete All Data?'),
        content: const Text(
          'This will erase your kitchen inventory, recipe history, bookmarks, and insights permanently. This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dlgCtx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.critical),
            onPressed: () async {
              Navigator.pop(dlgCtx);
              await context.read<SettingsCubit>().clearAll();
              if (!context.mounted) return;
              await context.read<InventoryCubit>().loadIngredients();
              if (!context.mounted) return;
              await context.read<InsightsCubit>().loadInsights();
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('All data cleared successfully.')),
              );
            },
            child: const Text('Delete Everything'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppPageScaffold(
      title: 'Data & Privacy',
      subtitle: 'Manage your personal kitchen data and privacy',
      scrollable: true,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SettingsSection(
            title: 'Your Data',
            children: [
              SettingsTile(
                icon: Icons.download_rounded,
                title: 'Export Kitchen Data (JSON)',
                subtitle: 'Share or back up your inventory, preferences, and rescue stats.',
                trailing: const Icon(Icons.share_rounded),
                onTap: () => _exportData(context),
              ),
              SettingsTile(
                icon: Icons.auto_awesome_motion_rounded,
                title: 'Load Demo Data',
                subtitle: 'Add sample ingredients to try recipes and alerts.',
                onTap: () async {
                  final inventoryCubit = context.read<InventoryCubit>();
                  final items = DemoIngredients.load();
                  await inventoryCubit.addMany(items);
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Loaded ${items.length} demo ingredients.'),
                    ),
                  );
                },
              ),
              SettingsTile(
                icon: Icons.cleaning_services_outlined,
                title: 'Clear photo cache',
                subtitle: 'Remove cached recipe photos so fresh candidates are fetched.',
                onTap: () async {
                  if (sl.isRegistered<MediaResolver>()) {
                    await sl<MediaResolver>().clearPhotoCache();
                  }
                  RecipePhotoLoader.resetSession();
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Photo cache cleared.')),
                  );
                },
              ),
              SettingsTile(
                icon: Icons.delete_forever_rounded,
                title: 'Delete All Data',
                subtitle: 'Reset app to clean state, erase inventory, and wipe all rescue logs.',
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => _confirmDeleteAll(context),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          const SettingsSection(
            title: 'Plain-Words Privacy Disclosure',
            children: [
              SettingsTile(
                icon: Icons.shield_outlined,
                title: 'On-Device First',
                subtitle: 'All your ingredients, pantry items, and cooking history are saved on your phone in encrypted Hive storage.',
              ),
              SettingsTile(
                icon: Icons.cloud_outlined,
                title: 'AI Audio & Text Processing',
                subtitle: 'When using Auto voice mode, audio is temporarily sent to Gemini to extract ingredients and never stored permanently.',
              ),
              SettingsTile(
                icon: Icons.visibility_off_outlined,
                title: 'No Advertising Tracking',
                subtitle: 'RescueRecipe has zero ads, trackers, third-party analytics SDKs, or data brokers.',
              ),
            ],
          ),
        ],
      ),
    );
  }
}
