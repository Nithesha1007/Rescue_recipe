import 'package:flutter/material.dart';

import '../../../../core/constants/app_strings.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_page_scaffold.dart';
import '../../../../core/widgets/expiry_disclaimer.dart';
import '../../../../core/widgets/settings_tile.dart';
import 'image_credits_sub_page.dart';

class AboutSubPage extends StatelessWidget {
  const AboutSubPage({super.key});

  @override
  Widget build(BuildContext context) {
    return AppPageScaffold(
      title: 'About RescueRecipe',
      body: SingleChildScrollView(
        child: Column(
          children: [
            const SettingsSection(
              title: 'App Information',
              children: [
                SettingsTile(
                  icon: Icons.eco_rounded,
                  title: AppStrings.appName,
                  subtitle: AppStrings.tagline,
                ),
                SettingsTile(
                  icon: Icons.info_outline_rounded,
                  title: 'Version',
                  subtitle: '1.0.0 (Clean Architecture & Offline First)',
                ),
              ],
            ),
            SettingsSection(
              title: 'Third-Party Credits & Data',
              children: [
                SettingsTile(
                  icon: Icons.photo_library_outlined,
                  title: 'Image credits',
                  subtitle: 'Source pages, authors and licences for bundled photos',
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const ImageCreditsSubPage(),
                    ),
                  ),
                ),
                const SettingsTile(
                  icon: Icons.menu_book_rounded,
                  title: 'Wikipedia & Wikimedia',
                  subtitle: 'Bundled food photos from Wikipedia and Wikimedia Commons.',
                ),
                const SettingsTile(
                  icon: Icons.restaurant_rounded,
                  title: 'TheMealDB',
                  subtitle: 'Open community recipe and ingredient database.',
                ),
              ],
            ),
            const SettingsSection(
              title: 'Important Disclaimer',
              children: [
                SettingsTile(
                  icon: Icons.health_and_safety_outlined,
                  title: 'Food Safety Reminder',
                  subtitle: 'RescueRecipe helps prioritize cooking. Never consume food that looks, smells, or feels spoiled. Estimated shelf life is general guidance only.',
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            const ExpiryDisclaimer(),
            const SizedBox(height: AppSpacing.xl),
          ],
        ),
      ),
    );
  }
}
