import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_page_scaffold.dart';
import '../../../../core/widgets/settings_tile.dart';

class HelpSupportSubPage extends StatelessWidget {
  const HelpSupportSubPage({super.key});

  Future<void> _sendFeedback() async {
    final uri = Uri(
      scheme: 'mailto',
      path: 'feedback@rescuerecipe.app',
      queryParameters: {'subject': 'RescueRecipe App Feedback'},
    );
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return AppPageScaffold(
      title: 'Help & Support',
      body: SingleChildScrollView(
        child: Column(
          children: [
            const SettingsSection(
              title: 'Voice Commands Guide',
              children: [
                SettingsTile(
                  icon: Icons.record_voice_over_rounded,
                  title: 'Hands-Free Cooking Commands',
                  subtitle: 'Speak naturally while cooking hands-free',
                  bottomControl: Padding(
                    padding: EdgeInsets.only(top: AppSpacing.xs),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('• Next step: "Next", "Aduthu", "Aage", "अगला", "அடுத்து"'),
                        SizedBox(height: 4),
                        Text('• Previous: "Back", "Peeche", "Munthaiya", "पिछला", "முந்தைய"'),
                        SizedBox(height: 4),
                        Text('• Repeat: "Repeat", "Say again", "Dobara", "दोहराओ", "திரும்ப சொல்"'),
                        SizedBox(height: 4),
                        Text('• Pause: "Pause", "Wait", "Ruko", "रुको", "நிறுத்து"'),
                        SizedBox(height: 4),
                        Text('• Timer: "Set timer 5 minutes", "Timer podu", "टाइमर लगाओ"'),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            SettingsSection(
              title: 'Frequently Asked Questions',
              children: [
                const SettingsTile(
                  icon: Icons.help_outline_rounded,
                  title: 'How does food rescue work?',
                  subtitle: 'Smart local ranking puts items nearing expiry first so nothing gets wasted.',
                ),
                const SettingsTile(
                  icon: Icons.cloud_off_rounded,
                  title: 'Can I use RescueRecipe offline?',
                  subtitle: 'Yes! 12 curated recipes, offline speech parsing, and kitchen management work 100% offline.',
                ),
                SettingsTile(
                  icon: Icons.mail_outline_rounded,
                  title: 'Contact & Feedback',
                  subtitle: 'Send feature suggestions, bug reports, or questions',
                  trailing: TextButton(
                    onPressed: _sendFeedback,
                    child: const Text('Email Us'),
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
