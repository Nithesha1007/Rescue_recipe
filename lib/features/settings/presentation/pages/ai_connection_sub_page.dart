import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/di/injection.dart';
import '../../../../core/models/ai_status.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_page_scaffold.dart';
import '../../../../core/widgets/settings_tile.dart';
import '../../../voice/data/datasources/gemini_remote_datasource.dart';
import '../cubit/settings_cubit.dart';

class AiConnectionSubPage extends StatefulWidget {
  const AiConnectionSubPage({super.key});

  @override
  State<AiConnectionSubPage> createState() => _AiConnectionSubPageState();
}

class _AiConnectionSubPageState extends State<AiConnectionSubPage> {
  bool _isTestingAi = false;
  AiStatus? _testedAiStatus;

  Future<void> _testAiConnection() async {
    if (_isTestingAi) return;
    setState(() => _isTestingAi = true);

    try {
      if (sl.isRegistered<GeminiRemoteDataSource>()) {
        final geminiDs = sl<GeminiRemoteDataSource>();
        final status = await geminiDs.testConnection();
        setState(() => _testedAiStatus = status);
      }
    } finally {
      if (mounted) setState(() => _isTestingAi = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final prefs = context.watch<SettingsCubit>().state.preferences;
    final cubit = context.read<SettingsCubit>();
    final hasGeminiKey = sl.isRegistered<AppConfig>() && sl<AppConfig>().hasGeminiKey;
    final hasPexelsKey = sl.isRegistered<AppConfig>() && sl<AppConfig>().hasPexelsKey;

    final geminiDs = sl.isRegistered<GeminiRemoteDataSource>()
        ? sl<GeminiRemoteDataSource>()
        : null;
    final currentStatus = _testedAiStatus ?? geminiDs?.lastStatus ?? const AiStatus(state: AiConnectionState.untested);

    return AppPageScaffold(
      title: 'AI & Connection',
      body: SingleChildScrollView(
        child: Column(
          children: [
            SettingsSection(
              title: 'API Keys Status',
              children: [
                SettingsTile(
                  icon: hasGeminiKey ? Icons.key_rounded : Icons.key_off_rounded,
                  title: 'Gemini key: ${hasGeminiKey ? "found" : "missing"}',
                  subtitle: 'Run with --dart-define-from-file=env.json',
                ),
                SettingsTile(
                  icon: hasPexelsKey ? Icons.photo_library_rounded : Icons.photo_library_outlined,
                  title: 'Pexels key: ${hasPexelsKey ? "found (enabled)" : "optional (using Wikipedia/TheMealDB)"}',
                  subtitle: 'Provides high-quality real dish photos',
                ),
              ],
            ),
            SettingsSection(
              title: 'Diagnostics',
              children: [
                SettingsTile(
                  icon: currentStatus.state == AiConnectionState.ok
                      ? Icons.check_circle_rounded
                      : Icons.info_outline_rounded,
                  title: 'Gemini Connection Status',
                  subtitle: currentStatus.message ??
                      (currentStatus.state == AiConnectionState.ok
                          ? 'Connected to Gemini. Voice extraction and recipes active.'
                          : 'Curated offline recipes and local speech extraction remain active.'),
                  bottomControl: Align(
                    alignment: Alignment.centerLeft,
                    child: AppButton(
                      label: _isTestingAi ? 'Testing...' : 'Test AI Connection',
                      variant: AppButtonVariant.outlined,
                      icon: Icons.network_check_rounded,
                      loading: _isTestingAi,
                      onPressed: _testAiConnection,
                    ),
                  ),
                ),
                SettingsTile(
                  icon: Icons.image_outlined,
                  title: 'Generate Dish Illustrations with AI',
                  subtitle: 'Experimental Imagen illustration if real photo is not found',
                  trailing: Switch(
                    value: prefs.allowAiIllustration,
                    activeTrackColor: AppColors.orange,
                    onChanged: (val) {
                      cubit.updatePreferences(prefs.copyWith(allowAiIllustration: val));
                    },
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
