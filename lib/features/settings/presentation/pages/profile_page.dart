import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_page_scaffold.dart';
import '../../../../core/widgets/expiry_disclaimer.dart';
import '../../../../core/widgets/settings_tile.dart';
import '../../../insights/domain/entities/insights_summary.dart';
import '../../../insights/presentation/cubit/insights_cubit.dart';
import '../../../recipes/domain/entities/diet_tag.dart';
import '../../domain/entities/user_preferences.dart';
import '../cubit/settings_cubit.dart';
import '../cubit/settings_state.dart';
import 'about_sub_page.dart';
import 'ai_connection_sub_page.dart';
import 'appearance_sub_page.dart';
import 'data_privacy_sub_page.dart';
import 'estimates_sub_page.dart';
import 'food_preferences_sub_page.dart';
import 'help_support_sub_page.dart';
import 'household_sub_page.dart';
import 'notifications_sub_page.dart';
import 'voice_language_sub_page.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  static const List<String> _avatarChoices = [
    '👨‍🍳',
    '👩‍🍳',
    '🧑‍🍳',
    '🥘',
    '🍲',
    '🥑',
    '🍅',
    '🌱',
    '🥗',
    '🍛',
  ];

  void _showEditProfileSheet(BuildContext context, UserPreferences prefs) {
    final nameController = TextEditingController(text: prefs.displayName);
    String selectedEmoji = prefs.avatarEmoji;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final theme = Theme.of(ctx);
            final text = theme.textTheme;

            return Container(
              padding: EdgeInsets.only(
                left: AppSpacing.lg,
                right: AppSpacing.lg,
                top: AppSpacing.lg,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + AppSpacing.xl,
              ),
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: theme.colorScheme.outlineVariant,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      'Edit Profile',
                      style: text.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    Center(
                      child: Container(
                        width: 80,
                        height: 80,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.orange.withValues(alpha: 0.15),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          selectedEmoji,
                          style: AppTypography.heroEmoji,
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text('Choose Avatar', style: text.labelMedium),
                    const SizedBox(height: AppSpacing.xs),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.sm,
                      alignment: WrapAlignment.center,
                      children: _avatarChoices.map((emoji) {
                        final isSel = emoji == selectedEmoji;
                        return GestureDetector(
                          onTap: () => setSheetState(() => selectedEmoji = emoji),
                          child: Container(
                            padding: const EdgeInsets.all(AppSpacing.xs),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: isSel ? AppColors.orange : theme.colorScheme.outlineVariant,
                                width: isSel ? 2 : 1,
                              ),
                              color: isSel ? AppColors.orange.withValues(alpha: 0.1) : null,
                            ),
                            child: Text(emoji, style: AppTypography.pickerEmoji),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    TextField(
                      controller: nameController,
                      decoration: const InputDecoration(
                        labelText: 'Your Name',
                        hintText: 'Enter your name',
                        prefixIcon: Icon(Icons.person_outline_rounded),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    AppButton(
                      label: 'Save Profile',
                      icon: Icons.check_rounded,
                      onPressed: () {
                        final newName = nameController.text.trim();
                        context.read<SettingsCubit>().updatePreferences(prefs.copyWith(
                              displayName: newName.isNotEmpty ? newName : 'Food Rescuer',
                              avatarEmoji: selectedEmoji,
                            ));
                        Navigator.pop(sheetCtx);
                      },
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  double _calculateProfileCompletion(UserPreferences prefs) {
    int total = 6;
    int completed = 0;

    if (prefs.displayName.isNotEmpty && prefs.displayName != 'Food Rescuer') completed++;
    if (prefs.diet != DietTag.none) completed++;
    if (prefs.preferredCuisines.isNotEmpty) completed++;
    if (prefs.allergens.isNotEmpty || prefs.dislikedIngredients.isNotEmpty) completed++;
    if (prefs.householdSize > 0) completed++;
    if (prefs.cookingSkill != CookingSkill.beginner) completed++;

    return (completed / total).clamp(0.2, 1.0);
  }

  String _getNextMissingItem(UserPreferences prefs) {
    if (prefs.displayName.isEmpty || prefs.displayName == 'Food Rescuer') {
      return 'Set your display name';
    }
    if (prefs.diet == DietTag.none) {
      return 'Add dietary restriction';
    }
    if (prefs.preferredCuisines.isEmpty) {
      return 'Pick favorite cuisines';
    }
    if (prefs.allergens.isEmpty && prefs.dislikedIngredients.isEmpty) {
      return 'Add allergens or dislikes';
    }
    if (prefs.cookingSkill == CookingSkill.beginner) {
      return 'Set your cooking skill';
    }
    return 'Profile complete!';
  }

  @override
  Widget build(BuildContext context) {
    return AppPageScaffold(
      title: 'Profile & Settings',
      subtitle: 'Customize your food rescue assistant',
      scrollable: true,
      body: BlocBuilder<SettingsCubit, SettingsState>(
        builder: (context, state) {
          final prefs = state.preferences;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildHeader(context, prefs),
              const SizedBox(height: AppSpacing.lg),
              _buildMenuSection(context, prefs),
              const SizedBox(height: AppSpacing.xl),
              const ExpiryDisclaimer(),
              const SizedBox(height: AppSpacing.xxl),
            ],
          );
        },
      ),
    );
  }

  Widget _buildHeader(BuildContext context, UserPreferences prefs) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    InsightsSummary? insights;
    try {
      insights = context.watch<InsightsCubit>().state.summary;
    } catch (_) {
      // In case InsightsCubit is not above ProfilePage
    }
    final completion = _calculateProfileCompletion(prefs);
    final nextMissing = _getNextMissingItem(prefs);
    final levelName = insights?.levelName ?? 'Seedling';

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              GestureDetector(
                onTap: () => _showEditProfileSheet(context, prefs),
                child: Container(
                  width: 60,
                  height: 60,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.orange.withValues(alpha: 0.15),
                    border: Border.all(color: AppColors.orange.withValues(alpha: 0.4), width: 2),
                  ),
                  alignment: Alignment.center,
                  child: Text(prefs.avatarEmoji, style: AppTypography.avatarEmoji),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            prefs.displayName,
                            style: text.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.edit_outlined, size: 18),
                          tooltip: 'Edit Profile',
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                          onPressed: () => _showEditProfileSheet(context, prefs),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppColors.orange.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                      ),
                      child: Text(
                        'Level: $levelName (Illustrative)',
                        style: text.labelSmall?.copyWith(
                          color: AppColors.orange,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),

          // 3 Quick Stats
          Container(
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Row(
              children: [
                Expanded(child: _buildQuickStat(context, '${insights?.rescuedCount ?? 0}', 'Rescued', AppColors.low)),
                Container(width: 1, height: 28, color: theme.colorScheme.outlineVariant),
                Expanded(child: _buildQuickStat(context, '${insights?.currentStreak ?? 0} d', 'Streak', AppColors.orange)),
                Container(width: 1, height: 28, color: theme.colorScheme.outlineVariant),
                Expanded(child: _buildQuickStat(
                  context,
                  '${prefs.currencySymbol}${insights?.estimatedMoneySaved.toStringAsFixed(0) ?? "0"}',
                  'Saved',
                  AppColors.low,
                )),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          // Profile completion progress
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'Profile Completion • $nextMissing',
                  style: text.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Text('${(completion * 100).toInt()}%', style: text.labelSmall?.copyWith(fontWeight: FontWeight.bold)),
            ],
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.pill),
            child: LinearProgressIndicator(
              value: completion,
              minHeight: 6,
              backgroundColor: theme.colorScheme.outlineVariant.withValues(alpha: 0.3),
              valueColor: const AlwaysStoppedAnimation<Color>(AppColors.orange),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickStat(BuildContext context, String value, String label, Color color) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Text(
          value,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  Widget _buildMenuSection(BuildContext context, UserPreferences prefs) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsSection(
          title: 'Preferences',
          children: [
            SettingsTile(
              icon: Icons.restaurant_menu_rounded,
              title: 'Food Preferences',
              subtitle: '${prefs.diet.displayName} • ${prefs.allergens.length} allergens • ${prefs.cookingSkill.name}',
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const FoodPreferencesSubPage()),
              ),
            ),
            SettingsTile(
              icon: Icons.people_rounded,
              title: 'Household',
              subtitle: '${prefs.householdSize} people • default ${prefs.defaultServings} servings',
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const HouseholdSubPage()),
              ),
            ),
            SettingsTile(
              icon: Icons.record_voice_over_rounded,
              title: 'Voice and Language',
              subtitle: 'Voice: ${prefs.voiceInputLanguage.label} • Guide: ${prefs.guideLanguage.label}',
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const VoiceLanguageSubPage()),
              ),
            ),
            SettingsTile(
              icon: Icons.notifications_active_rounded,
              title: 'Notifications',
              subtitle: prefs.notificationsEnabled
                  ? 'Daily at ${prefs.notifyHour.toString().padLeft(2, '0')}:${prefs.notifyMinute.toString().padLeft(2, '0')}'
                  : 'Notifications disabled',
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const NotificationsSubPage()),
              ),
            ),
            SettingsTile(
              icon: Icons.palette_rounded,
              title: 'Appearance',
              subtitle: switch (prefs.themeMode) {
                ThemeMode.system => 'System theme',
                ThemeMode.light => 'Light theme',
                ThemeMode.dark => 'Dark theme',
              },
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const AppearanceSubPage()),
              ),
            ),
            SettingsTile(
              icon: Icons.attach_money_rounded,
              title: 'Estimates & Currency',
              subtitle: '${prefs.currencySymbol} • Default item value: ${prefs.currencySymbol}${prefs.customItemValue?.toStringAsFixed(0) ?? "100"}',
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const EstimatesSubPage()),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        SettingsSection(
          title: 'System & Intelligence',
          children: [
            SettingsTile(
              icon: Icons.auto_awesome_rounded,
              title: 'AI and Connection',
              subtitle: 'Gemini diagnostics & image illustration status',
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const AiConnectionSubPage()),
              ),
            ),
            SettingsTile(
              icon: Icons.privacy_tip_rounded,
              title: 'Data and Privacy',
              subtitle: 'Export kitchen data, clear inventory, reset app',
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const DataPrivacySubPage()),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        SettingsSection(
          title: 'Support & Info',
          children: [
            SettingsTile(
              icon: Icons.help_outline_rounded,
              title: 'Help and Support',
              subtitle: 'Voice commands guide, FAQs, and feedback',
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const HelpSupportSubPage()),
              ),
            ),
            SettingsTile(
              icon: Icons.info_outline_rounded,
              title: 'About RescueRecipe',
              subtitle: 'Version, attribution credits, open source',
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const AboutSubPage()),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
