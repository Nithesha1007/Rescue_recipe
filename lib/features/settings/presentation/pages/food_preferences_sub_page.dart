import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_page_scaffold.dart';
import '../../../../core/widgets/settings_tile.dart';
import '../../../recipes/domain/entities/diet_tag.dart';
import '../../domain/entities/user_preferences.dart';
import '../cubit/settings_cubit.dart';

class FoodPreferencesSubPage extends StatefulWidget {
  const FoodPreferencesSubPage({super.key});

  @override
  State<FoodPreferencesSubPage> createState() => _FoodPreferencesSubPageState();
}

class _FoodPreferencesSubPageState extends State<FoodPreferencesSubPage> {
  final TextEditingController _dislikeController = TextEditingController();

  static const List<String> _commonAllergens = [
    'Dairy',
    'Gluten',
    'Peanuts',
    'Tree Nuts',
    'Eggs',
    'Soy',
    'Shellfish',
    'Fish',
    'Sesame',
  ];

  @override
  void dispose() {
    _dislikeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final prefs = context.watch<SettingsCubit>().state.preferences;
    final cubit = context.read<SettingsCubit>();
    final theme = Theme.of(context);

    return AppPageScaffold(
      title: 'Food Preferences',
      body: SingleChildScrollView(
        child: Column(
          children: [
            SettingsSection(
              title: 'Dietary & Restrictions',
              children: [
                SettingsTile(
                  icon: Icons.restaurant_menu_rounded,
                  title: 'Dietary Preference',
                  subtitle: 'Select your preferred food lifestyle',
                  bottomControl: Wrap(
                    spacing: AppSpacing.xs,
                    runSpacing: AppSpacing.xs,
                    children: DietTag.values.map((tag) {
                      final isSelected = prefs.diet == tag;
                      return ChoiceChip(
                        label: Text(tag.displayName),
                        selected: isSelected,
                        selectedColor: AppColors.orange,
                        onSelected: (val) {
                          if (val) cubit.updatePreferences(prefs.copyWith(diet: tag));
                        },
                      );
                    }).toList(),
                  ),
                ),
                SettingsTile(
                  icon: Icons.warning_amber_rounded,
                  title: 'Allergens (Hard Exclusions)',
                  subtitle: 'Never suggest recipes containing these items',
                  bottomControl: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: AppSpacing.xs,
                        runSpacing: AppSpacing.xs,
                        children: _commonAllergens.map((allergen) {
                          final isSelected = prefs.allergens.contains(allergen);
                          return FilterChip(
                            label: Text(allergen),
                            selected: isSelected,
                            selectedColor: AppColors.critical.withValues(alpha: 0.2),
                            checkmarkColor: AppColors.critical,
                            onSelected: (selected) {
                              final list = List<String>.from(prefs.allergens);
                              if (selected) {
                                list.add(allergen);
                              } else {
                                list.remove(allergen);
                              }
                              cubit.updatePreferences(prefs.copyWith(allergens: list));
                            },
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Note: May miss hidden allergens, always check labels.',
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontStyle: FontStyle.italic,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                SettingsTile(
                  icon: Icons.thumb_down_outlined,
                  title: 'Disliked Ingredients',
                  subtitle: 'Excluded from recommended dishes',
                  bottomControl: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (prefs.dislikedIngredients.isNotEmpty)
                        Wrap(
                          spacing: AppSpacing.xs,
                          runSpacing: AppSpacing.xs,
                          children: prefs.dislikedIngredients.map((item) {
                            return Chip(
                              label: Text(item),
                              deleteIcon: const Icon(Icons.close_rounded, size: 16),
                              onDeleted: () {
                                final list = List<String>.from(prefs.dislikedIngredients)..remove(item);
                                cubit.updatePreferences(prefs.copyWith(dislikedIngredients: list));
                              },
                            );
                          }).toList(),
                        ),
                      const SizedBox(height: AppSpacing.xs),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _dislikeController,
                              decoration: const InputDecoration(
                                hintText: 'Add an ingredient to avoid',
                                isDense: true,
                              ),
                              onSubmitted: (val) {
                                final trimmed = val.trim();
                                if (trimmed.isNotEmpty && !prefs.dislikedIngredients.contains(trimmed)) {
                                  final list = List<String>.from(prefs.dislikedIngredients)..add(trimmed);
                                  cubit.updatePreferences(prefs.copyWith(dislikedIngredients: list));
                                  _dislikeController.clear();
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          IconButton(
                            icon: const Icon(Icons.add_circle_outline_rounded, color: AppColors.orange),
                            onPressed: () {
                              final trimmed = _dislikeController.text.trim();
                              if (trimmed.isNotEmpty && !prefs.dislikedIngredients.contains(trimmed)) {
                                final list = List<String>.from(prefs.dislikedIngredients)..add(trimmed);
                                cubit.updatePreferences(prefs.copyWith(dislikedIngredients: list));
                                _dislikeController.clear();
                              }
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            SettingsSection(
              title: 'Cooking Styles & Spices',
              children: [
                SettingsTile(
                  icon: Icons.local_fire_department_rounded,
                  title: 'Spice Tolerance',
                  subtitle: 'Adjust heat intensity in suggestions',
                  bottomControl: Wrap(
                    spacing: AppSpacing.xs,
                    runSpacing: AppSpacing.xs,
                    children: SpiceLevel.values.map((s) {
                      final isSelected = prefs.spiceLevel == s;
                      return ChoiceChip(
                        label: Text(s.label),
                        selected: isSelected,
                        selectedColor: AppColors.orange,
                        onSelected: (val) {
                          if (val) cubit.updatePreferences(prefs.copyWith(spiceLevel: s));
                        },
                      );
                    }).toList(),
                  ),
                ),
                SettingsTile(
                  icon: Icons.speed_rounded,
                  title: 'Cooking Skill',
                  subtitle: 'Tailors recipe complexity',
                  bottomControl: Wrap(
                    spacing: AppSpacing.xs,
                    runSpacing: AppSpacing.xs,
                    children: CookingSkill.values.map((k) {
                      final isSelected = prefs.cookingSkill == k;
                      return ChoiceChip(
                        label: Text(k.label),
                        selected: isSelected,
                        selectedColor: AppColors.orange,
                        onSelected: (val) {
                          if (val) cubit.updatePreferences(prefs.copyWith(cookingSkill: k));
                        },
                      );
                    }).toList(),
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
