import 'package:flutter/material.dart';

import '../../../../core/constants/app_strings.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_page_scaffold.dart';
import '../../../../core/widgets/expiry_disclaimer.dart';
import '../../../../core/widgets/settings_tile.dart';

class AboutSubPage extends StatelessWidget {
  const AboutSubPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const AppPageScaffold(
      title: 'About RescueRecipe',
      body: SingleChildScrollView(
        child: Column(
          children: [
            SettingsSection(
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
                  icon: Icons.photo_camera_back_outlined,
                  title: 'Pexels Photos',
                  subtitle: 'Photos provided by Pexels and contributing photographers.',
                ),
                SettingsTile(
                  icon: Icons.menu_book_rounded,
                  title: 'Wikipedia & Wikimedia',
                  subtitle: 'Food descriptions and thumbnails licensed under CC-BY-SA 3.0.',
                ),
                SettingsTile(
                  icon: Icons.restaurant_rounded,
                  title: 'TheMealDB',
                  subtitle: 'Open community recipe and ingredient database.',
                ),
              ],
            ),
            SettingsSection(
              title: 'Important Disclaimer',
              children: [
                SettingsTile(
                  icon: Icons.health_and_safety_outlined,
                  title: 'Food Safety Reminder',
                  subtitle: 'RescueRecipe helps prioritize cooking. Never consume food that looks, smells, or feels spoiled. Estimated shelf life is general guidance only.',
                ),
              ],
            ),
            SizedBox(height: AppSpacing.md),
            ExpiryDisclaimer(),
            SizedBox(height: AppSpacing.xl),
          ],
        ),
      ),
    );
  }
}
