import 'package:flutter/material.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';

class SubstitutionOption {
  final String alternativeName;
  final String ratio;
  final String advice;
  final bool isUserStocked;

  const SubstitutionOption({
    required this.alternativeName,
    required this.ratio,
    required this.advice,
    this.isUserStocked = false,
  });
}

class SubstitutionSheet extends StatelessWidget {
  const SubstitutionSheet({
    super.key,
    required this.missingIngredient,
    required this.recipeTitle,
    required this.onSelectAlternative,
  });

  final String missingIngredient;
  final String recipeTitle;
  final ValueChanged<String> onSelectAlternative;

  static Future<void> show(
    BuildContext context, {
    required String missingIngredient,
    required String recipeTitle,
    required ValueChanged<String> onSelectAlternative,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => SubstitutionSheet(
        missingIngredient: missingIngredient,
        recipeTitle: recipeTitle,
        onSelectAlternative: onSelectAlternative,
      ),
    );
  }

  static const Map<String, List<SubstitutionOption>> _commonSubstitutions = {
    'butter': [
      SubstitutionOption(
        alternativeName: 'Vegetable Oil / Ghee',
        ratio: '3/4 cup oil for 1 cup butter',
        advice: 'Maintains moisture in baking and richness in curries.',
      ),
      SubstitutionOption(
        alternativeName: 'Mashed Banana / Applesauce',
        ratio: '1:1 ratio',
        advice: 'Best for sweet cakes, cuts fat content.',
      ),
    ],
    'egg': [
      SubstitutionOption(
        alternativeName: 'Flax egg (1 tbsp ground flax + 3 tbsp water)',
        ratio: '1 flax egg per whole egg',
        advice: 'Rest for 5 mins until gelled before mixing.',
      ),
      SubstitutionOption(
        alternativeName: 'Yogurt / Curd',
        ratio: '1/4 cup per egg',
        advice: 'Adds moisture and gentle leavening acidity.',
      ),
    ],
    'milk': [
      SubstitutionOption(
        alternativeName: 'Water + 1 tbsp Butter / Oil',
        ratio: '1:1 volume match',
        advice: 'Works cleanly in savory gravies and curries.',
      ),
      SubstitutionOption(
        alternativeName: 'Coconut Milk / Soy Milk',
        ratio: '1:1 ratio',
        advice: 'Adds mild nutty aroma, great for curries.',
      ),
    ],
    'tomato': [
      SubstitutionOption(
        alternativeName: 'Tamarind paste / Amchur powder',
        ratio: '1 tsp tamarind for 1 tomato',
        advice: 'Provides desired tangy acidity without excess water.',
      ),
      SubstitutionOption(
        alternativeName: 'Tomato ketchup / Tomato paste',
        ratio: '1 tbsp paste diluted in 3 tbsp water',
        advice: 'Rich umami tomato concentration.',
      ),
    ],
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;

    final key = missingIngredient.toLowerCase();
    final alternatives = _commonSubstitutions[key] ?? [
      const SubstitutionOption(
        alternativeName: 'Mild Cooking Oil or Broth',
        ratio: '1:1 ratio',
        advice: 'Universal fallback for moisture and fat balance.',
      ),
      const SubstitutionOption(
        alternativeName: 'Omit completely',
        ratio: 'No direct replacement',
        advice: 'Safe to skip without ruining foundational structure.',
      ),
    ];

    return Container(
      padding: const EdgeInsets.only(
        left: AppSpacing.lg,
        right: AppSpacing.lg,
        top: AppSpacing.lg,
        bottom: AppSpacing.xl,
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
            Row(
              children: [
                const Icon(Icons.swap_horiz_rounded, color: AppColors.orange, size: 28),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    'Swap "$missingIngredient"',
                    style: text.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Ingredient substitutions for $recipeTitle. Disclaimer: Not a safety or allergen guarantee.',
              style: text.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: AppSpacing.lg),

            for (final alt in alternatives) ...[
              AppCard(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            alt.alternativeName,
                            style: text.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                          ),
                        ),
                        FilledButton.tonal(
                          onPressed: () {
                            Navigator.pop(context);
                            onSelectAlternative(alt.alternativeName);
                          },
                          child: const Text('Use this'),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Ratio: ${alt.ratio}',
                      style: text.labelSmall?.copyWith(color: AppColors.orange, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 2),
                    Text(alt.advice, style: text.bodySmall),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
            ],

            const SizedBox(height: AppSpacing.md),
            AppButton(
              label: 'Back to Recipe',
              icon: Icons.arrow_back_rounded,
              variant: AppButtonVariant.tonal,
              onPressed: () => Navigator.pop(context),
            ),
          ],
        ),
      ),
    );
  }
}
