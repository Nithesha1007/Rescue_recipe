import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/l10n/l10n_extensions.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_page_scaffold.dart';
import '../../../../core/widgets/settings_tile.dart';
import '../../../cooking/data/services/tts_service.dart';
import '../../domain/entities/user_preferences.dart';
import '../cubit/settings_cubit.dart';

class VoiceLanguageSubPage extends StatefulWidget {
  const VoiceLanguageSubPage({super.key});

  @override
  State<VoiceLanguageSubPage> createState() => _VoiceLanguageSubPageState();
}

class _VoiceLanguageSubPageState extends State<VoiceLanguageSubPage> {
  bool _isTestingSpeech = false;

  Future<void> _testSpeech(double rate) async {
    if (_isTestingSpeech) return;
    setState(() => _isTestingSpeech = true);

    try {
      if (sl.isRegistered<TtsService>()) {
        final tts = sl<TtsService>();
        await tts.setSpeechRate(rate);
        await tts.speak("Hello! This is how I will read recipes for you.");
      }
    } finally {
      if (mounted) setState(() => _isTestingSpeech = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final prefs = context.watch<SettingsCubit>().state.preferences;
    final cubit = context.read<SettingsCubit>();

    return AppPageScaffold(
      title: context.l10n.profileVoiceLanguages,
      body: SingleChildScrollView(
        child: Column(
          children: [
            SettingsSection(
              title: context.l10n.profileAppLanguage,
              children: [
                SettingsTile(
                  icon: Icons.translate_rounded,
                  title: context.l10n.profileAppLanguage,
                  subtitle: prefs.appLanguage.nativeName,
                  bottomControl: Wrap(
                    spacing: AppSpacing.xs,
                    runSpacing: AppSpacing.xs,
                    children: AppLanguage.values.map((lang) {
                      final isSelected = prefs.appLanguage == lang;
                      return ChoiceChip(
                        label: Text(lang.nativeName),
                        selected: isSelected,
                        selectedColor: AppColors.orange,
                        onSelected: (val) {
                          if (val) cubit.updateAppLanguage(lang);
                        },
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
            SettingsSection(
              title: context.l10n.onboardingVoiceLangTitle,
              children: [
                SettingsTile(
                  icon: Icons.mic_rounded,
                  title: 'Voice Input Mode',
                  subtitle: 'Language used when speaking ingredients',
                  bottomControl: Wrap(
                    spacing: AppSpacing.xs,
                    runSpacing: AppSpacing.xs,
                    children: VoiceInputLanguage.values.map((v) {
                      final isSelected = prefs.voiceInputLanguage == v;
                      return ChoiceChip(
                        label: Text(v.label),
                        selected: isSelected,
                        selectedColor: AppColors.orange,
                        onSelected: (val) {
                          if (val) cubit.updatePreferences(prefs.copyWith(voiceInputLanguage: v));
                        },
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
            SettingsSection(
              title: 'Cooking Guide Language',
              children: [
                SettingsTile(
                  icon: Icons.translate_rounded,
                  title: 'Guide Spoken & Text Language',
                  subtitle: 'Recites and displays steps in your language',
                  bottomControl: Wrap(
                    spacing: AppSpacing.xs,
                    runSpacing: AppSpacing.xs,
                    children: GuideLanguage.values.map((g) {
                      final isSelected = prefs.guideLanguage == g;
                      return ChoiceChip(
                        label: Text(g.label),
                        selected: isSelected,
                        selectedColor: AppColors.orange,
                        onSelected: (val) {
                          if (val) cubit.updatePreferences(prefs.copyWith(guideLanguage: g));
                        },
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
            SettingsSection(
              title: 'Speech Rate',
              children: [
                SettingsTile(
                  icon: Icons.speed_rounded,
                  title: 'Cooking Guide Speech Speed',
                  subtitle: '${(prefs.speechRate * 200).toInt()}% speed',
                  bottomControl: Column(
                    children: [
                      Slider(
                        value: prefs.speechRate,
                        min: 0.25,
                        max: 1.0,
                        divisions: 15,
                        activeColor: AppColors.orange,
                        label: '${(prefs.speechRate * 200).toInt()}%',
                        onChanged: (val) {
                          cubit.updatePreferences(prefs.copyWith(speechRate: val));
                        },
                      ),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: AppButton(
                          label: _isTestingSpeech ? 'Speaking...' : 'Test Voice',
                          variant: AppButtonVariant.outlined,
                          icon: Icons.volume_up_rounded,
                          loading: _isTestingSpeech,
                          onPressed: () => _testSpeech(prefs.speechRate),
                        ),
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
