import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../../../core/constants/app_strings.dart';
import '../../../../core/di/injection.dart';
import '../../../../core/models/ai_status.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_page_scaffold.dart';
import '../../../../core/widgets/expiry_disclaimer.dart';
import '../../../../core/widgets/icon_badge.dart';
import '../../../../core/widgets/settings_tile.dart';
import '../../../cooking/data/services/tts_service.dart';
import '../../../ingredients/presentation/cubit/inventory_cubit.dart';
import '../../../insights/presentation/cubit/insights_cubit.dart';
import '../../../recipes/domain/entities/diet_tag.dart';
import '../../../voice/data/datasources/gemini_remote_datasource.dart';
import '../../domain/entities/cuisine_tag.dart';
import '../../domain/entities/user_preferences.dart';
import '../cubit/settings_cubit.dart';
import '../cubit/settings_state.dart';
import 'about_sub_page.dart';
import 'ai_connection_sub_page.dart';
import 'data_privacy_sub_page.dart';
import 'help_support_sub_page.dart';
import 'notifications_sub_page.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  static const String _avatarFileName = 'profile_avatar.jpg';
  static const List<String> _commonAllergens = [
    'Peanuts',
    'Tree Nuts',
    'Dairy',
    'Eggs',
    'Shellfish',
    'Fish',
    'Soy',
    'Wheat / Gluten',
    'Sesame',
  ];
  static const List<String> _currencies = ['₹', '\$', '€', '£'];

  final ImagePicker _picker = ImagePicker();

  Uint8List? _avatarBytes;
  Uint8List? _pendingAvatar;
  bool _removeAvatarPending = false;
  bool _isPickingAvatar = false;

  bool get _hasPendingAvatarChange =>
      _pendingAvatar != null || _removeAvatarPending;

  @override
  void initState() {
    super.initState();
    _loadAvatar();
  }

  Future<File> _avatarFile() async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/$_avatarFileName');
  }

  Future<void> _loadAvatar() async {
    try {
      final file = await _avatarFile();
      if (await file.exists()) {
        final bytes = await file.readAsBytes();
        if (mounted) setState(() => _avatarBytes = bytes);
      }
    } catch (_) {}
  }

  Future<bool> _saveAvatarChanges() async {
    if (!_hasPendingAvatarChange) return true;
    try {
      final file = await _avatarFile();
      if (_removeAvatarPending) {
        if (await file.exists()) await file.delete();
      } else {
        await file.writeAsBytes(_pendingAvatar!, flush: true);
      }
      if (mounted) {
        setState(() {
          _avatarBytes = _removeAvatarPending ? null : _pendingAvatar;
          _pendingAvatar = null;
          _removeAvatarPending = false;
        });
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  void _discardAvatarChanges() {
    if (!_hasPendingAvatarChange) return;
    setState(() {
      _pendingAvatar = null;
      _removeAvatarPending = false;
    });
  }

  Future<void> _pickAvatar(ImageSource source, VoidCallback refreshSheet) async {
    if (_isPickingAvatar) return;
    if (source == ImageSource.camera && !await _ensureCameraPermission()) {
      return;
    }

    _isPickingAvatar = true;
    try {
      final picked = await _picker.pickImage(
        source: source,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
        preferredCameraDevice: CameraDevice.front,
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      if (!mounted) return;
      setState(() {
        _pendingAvatar = bytes;
        _removeAvatarPending = false;
      });
      refreshSheet();
    } on PlatformException catch (e) {
      if (e.code.contains('access_denied')) {
        final isCamera = source == ImageSource.camera;
        final openSettings = await _showPermissionDialog(
          icon: isCamera
              ? Icons.no_photography_rounded
              : Icons.photo_library_rounded,
          title: isCamera ? 'Camera access is off' : 'Photo access is off',
          message: isCamera
              ? 'Camera access is turned off for RescueRecipe. Open App '
                  'Settings \u2192 Permissions \u2192 Camera and choose Allow.'
              : 'Photo access is turned off for RescueRecipe. Open App '
                  'Settings \u2192 Permissions \u2192 Photos and choose Allow.',
          primaryLabel: 'Open Settings',
        );
        if (openSettings) await openAppSettings();
      } else {
        _showPhotoError();
      }
    } catch (_) {
      _showPhotoError();
    } finally {
      _isPickingAvatar = false;
    }
  }

  Future<bool> _ensureCameraPermission() async {
    var status = await Permission.camera.status;
    if (status.isGranted || status.isLimited) return true;

    var wasDenied = false;
    while (mounted) {
      if (status.isPermanentlyDenied || status.isRestricted) {
        final openSettings = await _showPermissionDialog(
          icon: Icons.no_photography_rounded,
          title: 'Camera access is off',
          message: 'Camera access is turned off for RescueRecipe, so Android '
              "won't ask again.\n\nTo take a profile picture, open App "
              'Settings \u2192 Permissions \u2192 Camera and choose Allow.\n\n'
              'You can still choose a picture from your gallery.',
          primaryLabel: 'Open Settings',
        );
        if (openSettings) await openAppSettings();
        return false;
      }

      final allow = await _showPermissionDialog(
        icon: Icons.photo_camera_rounded,
        title: wasDenied ? 'Camera access denied' : 'Allow camera access',
        message: wasDenied
            ? "RescueRecipe can't take a profile picture without camera "
                'access. Tap Allow Camera to try again, or choose a picture '
                'from your gallery instead.'
            : 'RescueRecipe needs camera access to take your profile '
                'picture. The photo is stored only on this device.',
        primaryLabel: 'Allow Camera',
      );
      if (!allow) return false;

      status = await Permission.camera.request();
      if (status.isGranted || status.isLimited) return true;
      wasDenied = true;
    }
    return false;
  }

  Future<bool> _showPermissionDialog({
    required IconData icon,
    required String title,
    required String message,
    required String primaryLabel,
  }) async {
    if (!mounted) return false;
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        scrollable: true,
        icon: Icon(icon),
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: const Text('Not now'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            child: Text(primaryLabel),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  void _showPhotoError() {
    if (!mounted) return;
    showDialog<void>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        scrollable: true,
        title: const Text("Couldn't load photo"),
        content: const Text(
          'Something went wrong while getting the picture. Please try again.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  void _open(Widget page) {
    final settings = context.read<SettingsCubit>();
    final inventory = context.read<InventoryCubit>();
    final insights = context.read<InsightsCubit>();

    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MultiBlocProvider(
          providers: [
            BlocProvider<SettingsCubit>.value(value: settings),
            BlocProvider<InventoryCubit>.value(value: inventory),
            BlocProvider<InsightsCubit>.value(value: insights),
          ],
          child: page,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppPageScaffold(
      title: 'Profile',
      subtitle: 'Your kitchen preferences and app settings',
      scrollable: true,
      pinHeader: false,
      body: BlocBuilder<SettingsCubit, SettingsState>(
        builder: (context, state) {
          final prefs = state.preferences;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildHeaderCard(context, prefs),
              const SizedBox(height: AppSpacing.md),
              _buildQuickSettingsBento(context, prefs),
              const SizedBox(height: AppSpacing.md),
              _buildFoodAndCookingSection(context, prefs),
              _buildHouseholdSection(context, prefs),
              _buildVoiceAndLanguageSection(context, prefs),
              _buildAlertsAndDisplaySection(context, prefs),
              _buildDataAndPrivacySection(context),
              _buildAiAndConnectionSection(context, prefs),
              _buildAboutSection(context),
              const SizedBox(height: AppSpacing.sm),
              Text(
                '${AppStrings.appName} v1.0.0',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
              ),
              const SizedBox(height: AppSpacing.sm),
              const ExpiryDisclaimer(),
              const SizedBox(height: AppSpacing.xl),
            ],
          );
        },
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 1. Header card
  // ---------------------------------------------------------------------------

  Widget _buildHeaderCard(BuildContext context, UserPreferences prefs) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;
    final hairline = context.tokens.hairline;

    final summary = context.watch<InsightsCubit>().state.summary;
    final rescued = summary == null ? '0' : '${summary.rescuedCount}';
    final streak = summary == null ? '0' : '${summary.currentStreak}';
    final saved = summary == null
        ? '${prefs.currencySymbol}0'
        : '${prefs.currencySymbol}${summary.estimatedMoneySaved.toStringAsFixed(0)}';

    final hasName = prefs.displayName.trim().isNotEmpty;
    final hasDiet = prefs.diet != DietTag.none;
    final hasCuisine = prefs.cuisine != CuisineTag.any;
    final hasAllergens = prefs.allergens.isNotEmpty;
    final hasPhoto = _avatarBytes != null;
    final completedSteps = [hasName, hasDiet, hasCuisine, hasAllergens, hasPhoto]
        .where((e) => e)
        .length;
    final pct = ((completedSteps / 5) * 100).round().clamp(20, 100);

    final (String nextHint, VoidCallback nextTap) = !hasName
        ? ('Add your name', () => _showEditProfileSheet(context))
        : !hasDiet
            ? ('Set diet preference', () => _showDietPicker(context, prefs))
            : !hasCuisine
                ? ('Pick favourite cuisine', () => _showCuisinePicker(context, prefs))
                : ('Review allergies', () => _showAllergiesPicker(context, prefs));

    return Container(
      padding: const EdgeInsets.all(AppSpacing.cardPadding),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.orange.withValues(alpha: 0.10),
            scheme.surfaceContainerLow,
          ],
        ),
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              GestureDetector(
                onTap: () => _showEditProfileSheet(context),
                child: SizedBox(
                  width: 76,
                  height: 76,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      SizedBox(
                        width: 76,
                        height: 76,
                        child: CircularProgressIndicator(
                          value: pct / 100,
                          strokeWidth: 4,
                          strokeCap: StrokeCap.round,
                          backgroundColor: scheme.surfaceContainerHighest,
                          valueColor: const AlwaysStoppedAnimation<Color>(
                            AppColors.orange,
                          ),
                        ),
                      ),
                      _AvatarView(bytes: _avatarBytes, size: 64),
                      Positioned(
                        right: 2,
                        bottom: 2,
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: AppColors.orange,
                            shape: BoxShape.circle,
                            border: Border.all(color: scheme.surface, width: 2),
                          ),
                          child: const Icon(
                            Icons.camera_alt_rounded,
                            size: 12,
                            color: AppColors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      hasName ? prefs.displayName.trim() : 'Add your name',
                      style: AppTypography.insightsHeroTitle.copyWith(
                        color: scheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Local profile, data stays on this phone',
                      style: text.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              IconButton(
                onPressed: () => _showEditProfileSheet(context),
                icon: const Icon(Icons.edit_outlined, size: AppSizes.iconSm),
                tooltip: 'Edit profile',
                constraints: const BoxConstraints.tightFor(width: 40, height: 40),
                padding: EdgeInsets.zero,
                style: IconButton.styleFrom(
                  backgroundColor: scheme.surfaceContainerHigh,
                  side: BorderSide(color: hairline),
                ),
              ),
            ],
          ),
          if (pct < 100) ...[
            const SizedBox(height: AppSpacing.md),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  'Profile $pct% complete',
                  style: text.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                InkWell(
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  onTap: nextTap,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                      vertical: AppSpacing.xs,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.orange.withValues(alpha: AppSizes.iconBadgeBgAlpha),
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                    child: Text(
                      'Next: $nextHint',
                      style: text.labelSmall?.copyWith(
                        color: AppColors.orangeDark,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          Divider(height: AppSizes.divider, thickness: AppSizes.divider, color: hairline),
          const SizedBox(height: AppSpacing.md),
          IntrinsicHeight(
            child: Row(
              children: [
                Expanded(child: _HeaderStat(value: rescued, label: 'Rescued')),
                VerticalDivider(width: 1, thickness: 1, color: hairline),
                Expanded(child: _HeaderStat(value: streak, label: 'Streak')),
                VerticalDivider(width: 1, thickness: 1, color: hairline),
                Expanded(child: _HeaderStat(value: saved, label: 'Saved est.')),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 2. Quick settings 2-column bento
  // ---------------------------------------------------------------------------

  Widget _buildQuickSettingsBento(BuildContext context, UserPreferences prefs) {
    final cubit = context.read<SettingsCubit>();
    final themeLabel = switch (prefs.themeMode) {
      ThemeMode.light => 'Light',
      ThemeMode.dark => 'Dark',
      ThemeMode.system => 'System',
    };
    final voiceLabel = prefs.voiceInputLanguage == VoiceInputLanguage.auto
        ? 'Auto'
        : prefs.voiceInputLanguage.label;

    return Column(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _QuickBentoTile(
                icon: Icons.notifications_active_rounded,
                title: 'Notifications',
                value: prefs.notificationsEnabled ? 'On' : 'Off',
                trailing: Switch(
                  value: prefs.notificationsEnabled,
                  onChanged: (val) => cubit.updateNotificationsEnabled(val),
                ),
                onTap: () => _open(const NotificationsSubPage()),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: _QuickBentoTile(
                icon: Icons.palette_rounded,
                title: 'Appearance',
                value: themeLabel,
                onTap: () => _showAppearancePicker(context, prefs),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _QuickBentoTile(
                icon: Icons.language_rounded,
                title: 'App language',
                value: prefs.appLanguage.nativeName,
                onTap: () => _showAppLanguagePicker(context, prefs),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: _QuickBentoTile(
                icon: Icons.mic_rounded,
                title: 'Voice input',
                value: voiceLabel,
                onTap: () => _showVoiceLanguagePicker(context, prefs),
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // 3. Grouped sections
  // ---------------------------------------------------------------------------

  Widget _buildFoodAndCookingSection(BuildContext context, UserPreferences prefs) {
    final allergenValue =
        prefs.allergens.isEmpty ? 'None' : '${prefs.allergens.length} set';
    return SettingsSection(
      title: 'Food and cooking',
      uppercase: true,
      children: [
        SettingsTile(
          icon: Icons.restaurant_rounded,
          title: 'Diet',
          subtitle: 'Filter recipes to match your diet',
          value: prefs.diet.displayName,
          onTap: () => _showDietPicker(context, prefs),
        ),
        SettingsTile(
          icon: Icons.ramen_dining_rounded,
          title: 'Cuisine',
          subtitle: 'Prioritize your favourite style',
          value: prefs.cuisine.displayName,
          onTap: () => _showCuisinePicker(context, prefs),
        ),
        SettingsTile(
          icon: Icons.warning_amber_rounded,
          title: 'Allergies',
          subtitle: 'Ingredients excluded from suggestions',
          value: allergenValue,
          onTap: () => _showAllergiesPicker(context, prefs),
        ),
        SettingsTile(
          icon: Icons.soup_kitchen_rounded,
          title: 'Skill and spice',
          subtitle: 'Match recipe complexity and heat',
          value: prefs.cookingSkill.label,
          onTap: () => _showSkillSpicePicker(context, prefs),
        ),
      ],
    );
  }

  Widget _buildHouseholdSection(BuildContext context, UserPreferences prefs) {
    final peopleText =
        '${prefs.householdSize} ${prefs.householdSize == 1 ? 'person' : 'people'}';
    final servingsText =
        '${prefs.defaultServings} ${prefs.defaultServings == 1 ? 'serving' : 'servings'}';
    return SettingsSection(
      title: 'Household',
      uppercase: true,
      children: [
        SettingsTile(
          icon: Icons.people_outline_rounded,
          title: 'Household and portions',
          subtitle: 'Default serving size for recipes',
          value: '$peopleText, $servingsText',
          onTap: () => _showHouseholdPicker(context, prefs),
        ),
      ],
    );
  }

  Widget _buildVoiceAndLanguageSection(
      BuildContext context, UserPreferences prefs) {
    return SettingsSection(
      title: 'Voice and language',
      uppercase: true,
      children: [
        SettingsTile(
          icon: Icons.language_rounded,
          title: 'App language',
          subtitle: 'Display language for all screens',
          value: prefs.appLanguage.nativeName,
          onTap: () => _showAppLanguagePicker(context, prefs),
        ),
        SettingsTile(
          icon: Icons.mic_rounded,
          title: 'Voice input',
          subtitle: 'Language heard when speaking ingredients',
          value: prefs.voiceInputLanguage == VoiceInputLanguage.auto
              ? 'Auto'
              : prefs.voiceInputLanguage.label,
          onTap: () => _showVoiceLanguagePicker(context, prefs),
        ),
        SettingsTile(
          icon: Icons.record_voice_over_rounded,
          title: 'Cooking guide language',
          subtitle: 'Spoken language for step-by-step cooking',
          value: prefs.guideLanguage.label,
          onTap: () => _showGuideLanguagePicker(context, prefs),
        ),
        SettingsTile(
          icon: Icons.speed_rounded,
          title: 'Read-aloud speed',
          subtitle: 'Adjust spoken pace and test audio',
          value: '${prefs.speechRate.toStringAsFixed(1)}x',
          onTap: () => _showSpeechRatePicker(context, prefs),
        ),
      ],
    );
  }

  Widget _buildAlertsAndDisplaySection(
      BuildContext context, UserPreferences prefs) {
    final cubit = context.read<SettingsCubit>();
    final themeLabel = switch (prefs.themeMode) {
      ThemeMode.light => 'Light',
      ThemeMode.dark => 'Dark',
      ThemeMode.system => 'System',
    };

    return SettingsSection(
      title: 'Alerts and display',
      uppercase: true,
      children: [
        SettingsTile(
          icon: Icons.notifications_active_rounded,
          title: 'Notifications',
          subtitle: 'Daily reminders before items expire',
          trailing: Switch(
            value: prefs.notificationsEnabled,
            onChanged: (val) => cubit.updateNotificationsEnabled(val),
          ),
          onTap: () => _open(const NotificationsSubPage()),
        ),
        SettingsTile(
          icon: Icons.palette_rounded,
          title: 'Appearance',
          subtitle: 'Light, Dark, or match device',
          value: themeLabel,
          onTap: () => _showAppearancePicker(context, prefs),
        ),
        SettingsTile(
          icon: Icons.currency_exchange_rounded,
          title: 'Currency',
          subtitle: 'Symbol for estimated savings',
          value: prefs.currencySymbol,
          onTap: () => _showCurrencyPicker(context, prefs),
        ),
      ],
    );
  }

  Widget _buildDataAndPrivacySection(BuildContext context) {
    return SettingsSection(
      title: 'Data and privacy',
      uppercase: true,
      children: [
        SettingsTile(
          icon: Icons.storage_rounded,
          title: 'Data and Storage',
          subtitle: 'Export, delete, or load demo data',
          onTap: () => _open(const DataPrivacySubPage()),
        ),
        SettingsTile(
          icon: Icons.shield_rounded,
          title: 'Privacy',
          subtitle: 'On-device storage and data policy',
          onTap: () => _open(const DataPrivacySubPage()),
        ),
      ],
    );
  }

  Widget _buildAiAndConnectionSection(
      BuildContext context, UserPreferences prefs) {
    final geminiStatus = sl.isRegistered<GeminiRemoteDataSource>()
        ? sl<GeminiRemoteDataSource>().lastStatus
        : const AiStatus(state: AiConnectionState.noKey);
    final keyLabel = switch (geminiStatus.state) {
      AiConnectionState.ok => 'Key active',
      AiConnectionState.noKey => 'No API key',
      AiConnectionState.offline => 'Offline',
      AiConnectionState.untested => 'Not tested',
      AiConnectionState.timeout ||
      AiConnectionState.authError ||
      AiConnectionState.quotaExceeded ||
      AiConnectionState.modelNotFound ||
      AiConnectionState.badResponse => 'Key error',
    };

    return SettingsSection(
      title: 'AI and connection',
      uppercase: true,
      children: [
        SettingsTile(
          icon: Icons.auto_awesome_rounded,
          title: 'AI and Connection',
          subtitle: 'Gemini key status and dish illustrations',
          value: '$keyLabel · ${prefs.allowAiIllustration ? 'AI on' : 'Standard'}',
          onTap: () => _open(const AiConnectionSubPage()),
        ),
      ],
    );
  }

  Widget _buildAboutSection(BuildContext context) {
    return SettingsSection(
      title: 'About',
      uppercase: true,
      children: [
        SettingsTile(
          icon: Icons.help_outline_rounded,
          title: 'Help and Support',
          subtitle: 'Voice commands, FAQ and tips',
          onTap: () => _open(const HelpSupportSubPage()),
        ),
        SettingsTile(
          icon: Icons.info_outline_rounded,
          title: 'About',
          subtitle: 'Expiry guidance, illustrative stats, and credits',
          value: 'v1.0.0',
          onTap: () => _open(const AboutSubPage()),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // 3. Clean Picker Bottom Sheets
  // ---------------------------------------------------------------------------

  Future<void> _showPickerSheet({
    required BuildContext context,
    required String title,
    required Widget Function(BuildContext sheetCtx, StateSetter setSheet) builder,
    VoidCallback? onDone,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 640),
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setSheet) {
            return SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.lg,
                    ),
                    child: Text(
                      title,
                      style: Theme.of(ctx).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Flexible(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.lg,
                      ),
                      child: builder(ctx, setSheet),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.lg,
                      AppSpacing.md,
                      AppSpacing.lg,
                      AppSpacing.lg,
                    ),
                    child: AppButton(
                      label: 'Done',
                      expand: true,
                      onPressed: () {
                        onDone?.call();
                        Navigator.of(sheetCtx).pop();
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _showDietPicker(BuildContext context, UserPreferences prefs) {
    final cubit = context.read<SettingsCubit>();
    var selected = prefs.diet;
    _showPickerSheet(
      context: context,
      title: 'Diet',
      builder: (_, setSheet) => Wrap(
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.sm,
        children: DietTag.values.map((tag) {
          final isSel = selected == tag;
          return ChoiceChip(
            label: Text(tag.displayName),
            selected: isSel,
            selectedColor: AppColors.orange,
            labelStyle: TextStyle(
              color: isSel ? AppColors.white : null,
              fontWeight: isSel ? FontWeight.w700 : null,
            ),
            onSelected: (_) {
              setSheet(() => selected = tag);
              cubit.updateDiet(tag);
            },
          );
        }).toList(),
      ),
    );
  }

  void _showCuisinePicker(BuildContext context, UserPreferences prefs) {
    final cubit = context.read<SettingsCubit>();
    var selected = prefs.cuisine;
    _showPickerSheet(
      context: context,
      title: 'Cuisine',
      builder: (_, setSheet) => Wrap(
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.sm,
        children: CuisineTag.values.map((tag) {
          final isSel = selected == tag;
          return ChoiceChip(
            label: Text(tag.displayName),
            selected: isSel,
            selectedColor: AppColors.orange,
            labelStyle: TextStyle(
              color: isSel ? AppColors.white : null,
              fontWeight: isSel ? FontWeight.w700 : null,
            ),
            onSelected: (_) {
              setSheet(() => selected = tag);
              cubit.updatePreferences(
                cubit.state.preferences.copyWith(cuisine: tag),
              );
            },
          );
        }).toList(),
      ),
    );
  }

  void _showAllergiesPicker(BuildContext context, UserPreferences prefs) {
    final cubit = context.read<SettingsCubit>();
    final selected = prefs.allergens.toSet();
    _showPickerSheet(
      context: context,
      title: 'Allergies',
      builder: (ctx, setSheet) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: _commonAllergens.map((item) {
              final isSel = selected.contains(item);
              return FilterChip(
                label: Text(item),
                selected: isSel,
                selectedColor:
                    AppColors.orange.withValues(alpha: AppSizes.iconBadgeBgAlpha),
                checkmarkColor: AppColors.orangeDark,
                onSelected: (val) {
                  setSheet(() {
                    if (val) {
                      selected.add(item);
                    } else {
                      selected.remove(item);
                    }
                  });
                  cubit.updatePreferences(
                    cubit.state.preferences.copyWith(
                      allergens: selected.toList(),
                    ),
                  );
                },
              );
            }).toList(),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'May miss hidden allergens, always check product labels.',
            style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                  color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                ),
          ),
        ],
      ),
    );
  }

  void _showSkillSpicePicker(BuildContext context, UserPreferences prefs) {
    final cubit = context.read<SettingsCubit>();
    var skill = prefs.cookingSkill;
    var spice = prefs.spiceLevel;
    _showPickerSheet(
      context: context,
      title: 'Skill and spice',
      builder: (ctx, setSheet) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Cooking skill', style: Theme.of(ctx).textTheme.titleSmall),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: CookingSkill.values.map((s) {
              final isSel = skill == s;
              return ChoiceChip(
                label: Text(s.label),
                selected: isSel,
                selectedColor: AppColors.orange,
                labelStyle: TextStyle(color: isSel ? AppColors.white : null),
                onSelected: (_) {
                  setSheet(() => skill = s);
                  cubit.updatePreferences(
                    cubit.state.preferences.copyWith(cookingSkill: s),
                  );
                },
              );
            }).toList(),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text('Spice level', style: Theme.of(ctx).textTheme.titleSmall),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: SpiceLevel.values.map((sp) {
              final isSel = spice == sp;
              return ChoiceChip(
                label: Text(sp.label),
                selected: isSel,
                selectedColor: AppColors.orange,
                labelStyle: TextStyle(color: isSel ? AppColors.white : null),
                onSelected: (_) {
                  setSheet(() => spice = sp);
                  cubit.updatePreferences(
                    cubit.state.preferences.copyWith(spiceLevel: sp),
                  );
                },
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  void _showHouseholdPicker(BuildContext context, UserPreferences prefs) {
    final cubit = context.read<SettingsCubit>();
    var house = prefs.householdSize;
    var servings = prefs.defaultServings;
    _showPickerSheet(
      context: context,
      title: 'Household and portions',
      builder: (ctx, setSheet) => Column(
        children: [
          _StepperRow(
            label: 'Household size',
            value: house,
            onDecrement: house > 1
                ? () {
                    setSheet(() => house--);
                    cubit.updatePreferences(
                      cubit.state.preferences.copyWith(householdSize: house),
                    );
                  }
                : null,
            onIncrement: house < 12
                ? () {
                    setSheet(() => house++);
                    cubit.updatePreferences(
                      cubit.state.preferences.copyWith(householdSize: house),
                    );
                  }
                : null,
          ),
          const SizedBox(height: AppSpacing.md),
          _StepperRow(
            label: 'Default servings',
            value: servings,
            onDecrement: servings > 1
                ? () {
                    setSheet(() => servings--);
                    cubit.updatePreferences(
                      cubit.state.preferences.copyWith(defaultServings: servings),
                    );
                  }
                : null,
            onIncrement: servings < 12
                ? () {
                    setSheet(() => servings++);
                    cubit.updatePreferences(
                      cubit.state.preferences.copyWith(defaultServings: servings),
                    );
                  }
                : null,
          ),
        ],
      ),
    );
  }

  void _showAppLanguagePicker(BuildContext context, UserPreferences prefs) {
    final cubit = context.read<SettingsCubit>();
    var selected = prefs.appLanguage;
    _showPickerSheet(
      context: context,
      title: 'App language',
      builder: (_, setSheet) => RadioGroup<AppLanguage>(
        groupValue: selected,
        onChanged: (val) {
          if (val == null) return;
          setSheet(() => selected = val);
          cubit.updateAppLanguage(val);
        },
        child: Column(
          children: AppLanguage.values.map((lang) {
            return RadioListTile<AppLanguage>(
              value: lang,
              activeColor: AppColors.orange,
              title: Text(lang.nativeName),
              subtitle: Text(lang.sampleGreeting),
            );
          }).toList(),
        ),
      ),
    );
  }

  void _showVoiceLanguagePicker(BuildContext context, UserPreferences prefs) {
    final cubit = context.read<SettingsCubit>();
    var selected = prefs.voiceInputLanguage;
    _showPickerSheet(
      context: context,
      title: 'Voice input',
      builder: (_, setSheet) => RadioGroup<VoiceInputLanguage>(
        groupValue: selected,
        onChanged: (val) {
          if (val == null) return;
          setSheet(() => selected = val);
          cubit.updateVoiceInputLanguage(val);
        },
        child: Column(
          children: VoiceInputLanguage.values.map((lang) {
            return RadioListTile<VoiceInputLanguage>(
              value: lang,
              activeColor: AppColors.orange,
              title: Text(lang.label),
            );
          }).toList(),
        ),
      ),
    );
  }

  void _showGuideLanguagePicker(BuildContext context, UserPreferences prefs) {
    final cubit = context.read<SettingsCubit>();
    var selected = prefs.guideLanguage;
    _showPickerSheet(
      context: context,
      title: 'Cooking guide language',
      builder: (_, setSheet) => RadioGroup<GuideLanguage>(
        groupValue: selected,
        onChanged: (val) {
          if (val == null) return;
          setSheet(() => selected = val);
          cubit.updateGuideLanguage(val);
        },
        child: Column(
          children: GuideLanguage.values.map((lang) {
            return RadioListTile<GuideLanguage>(
              value: lang,
              activeColor: AppColors.orange,
              title: Text(lang.label),
            );
          }).toList(),
        ),
      ),
    );
  }

  void _showSpeechRatePicker(BuildContext context, UserPreferences prefs) {
    final cubit = context.read<SettingsCubit>();
    var rate = prefs.speechRate;
    _showPickerSheet(
      context: context,
      title: 'Read-aloud speed',
      builder: (ctx, setSheet) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Speed', style: Theme.of(ctx).textTheme.titleSmall),
              Text(
                '${rate.toStringAsFixed(2)}x',
                style: Theme.of(ctx).textTheme.titleSmall?.copyWith(
                      color: AppColors.orangeDark,
                    ),
              ),
            ],
          ),
          Slider(
            value: rate.clamp(0.3, 0.8),
            min: 0.3,
            max: 0.8,
            divisions: 5,
            activeColor: AppColors.orange,
            onChanged: (val) {
              setSheet(() => rate = val);
              cubit.updateSpeechRate(val);
            },
          ),
          const SizedBox(height: AppSpacing.sm),
          AppButton(
            label: 'Test voice',
            icon: Icons.volume_up_rounded,
            variant: AppButtonVariant.tonal,
            expand: true,
            onPressed: () async {
              if (!sl.isRegistered<TtsService>()) return;
              final tts = sl<TtsService>();
              await tts.setLanguage(prefs.guideLanguage.ttsLocale);
              await tts.setSpeechRate(rate);
              await tts.speak('Testing RescueRecipe voice speed.');
            },
          ),
        ],
      ),
    );
  }

  void _showAppearancePicker(BuildContext context, UserPreferences prefs) {
    final cubit = context.read<SettingsCubit>();
    var selected = prefs.themeMode;
    _showPickerSheet(
      context: context,
      title: 'Appearance',
      builder: (_, setSheet) => RadioGroup<ThemeMode>(
        groupValue: selected,
        onChanged: (val) {
          if (val == null) return;
          setSheet(() => selected = val);
          cubit.setThemeMode(val);
        },
        child: const Column(
          children: [
            RadioListTile<ThemeMode>(
              value: ThemeMode.light,
              activeColor: AppColors.orange,
              title: Text('Light'),
              subtitle: Text('Default warm cream theme'),
            ),
            RadioListTile<ThemeMode>(
              value: ThemeMode.dark,
              activeColor: AppColors.orange,
              title: Text('Dark'),
              subtitle: Text('Low-light forest theme'),
            ),
            RadioListTile<ThemeMode>(
              value: ThemeMode.system,
              activeColor: AppColors.orange,
              title: Text('System'),
              subtitle: Text('Follow device appearance'),
            ),
          ],
        ),
      ),
    );
  }

  void _showCurrencyPicker(BuildContext context, UserPreferences prefs) {
    final cubit = context.read<SettingsCubit>();
    var selected = prefs.currencySymbol;
    _showPickerSheet(
      context: context,
      title: 'Currency',
      builder: (_, setSheet) => Wrap(
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.sm,
        children: _currencies.map((sym) {
          final isSel = selected == sym;
          return ChoiceChip(
            label: Text(sym),
            selected: isSel,
            selectedColor: AppColors.orange,
            labelStyle: TextStyle(
              color: isSel ? AppColors.white : null,
              fontWeight: FontWeight.w700,
            ),
            onSelected: (_) {
              setSheet(() => selected = sym);
              cubit.updateCurrency(sym);
            },
          );
        }).toList(),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 4. Edit profile (name + photo) sheet
  // ---------------------------------------------------------------------------

  Future<void> _showEditProfileSheet(BuildContext context) async {
    _discardAvatarChanges();
    final cubit = context.read<SettingsCubit>();
    final nameCtrl = TextEditingController(text: cubit.state.preferences.displayName);

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 640),
      builder: (sheetCtx) {
        final theme = Theme.of(sheetCtx);
        final mq = MediaQuery.of(sheetCtx);

        return AnimatedPadding(
          duration: const Duration(milliseconds: 150),
          curve: Curves.easeOut,
          padding: EdgeInsets.only(bottom: mq.viewInsets.bottom),
          child: SafeArea(
            top: false,
            child: StatefulBuilder(
              builder: (ctx, setSheet) {
                void refresh() {
                  if (ctx.mounted) setSheet(() {});
                }

                return SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    0,
                    AppSpacing.md,
                    AppSpacing.lg,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Edit Profile',
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      _avatarEditor(ctx, refresh),
                      const SizedBox(height: AppSpacing.md),
                      TextField(
                        controller: nameCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Your name',
                          hintText: 'Add your name',
                          prefixIcon: Icon(Icons.person_outline_rounded),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      AppButton(
                        label: 'Save',
                        icon: Icons.check_rounded,
                        expand: true,
                        onPressed: () async {
                          final trimmed = nameCtrl.text.trim();
                          await cubit.updatePreferences(
                            cubit.state.preferences.copyWith(
                              displayName: trimmed,
                            ),
                          );
                          final hadPhotoChange = _hasPendingAvatarChange;
                          final saved = await _saveAvatarChanges();
                          if (sheetCtx.mounted) Navigator.of(sheetCtx).pop();
                          if (!mounted) return;
                          if (!saved) {
                            ScaffoldMessenger.of(this.context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  "Couldn't save your profile picture. "
                                  'Please try again.',
                                ),
                              ),
                            );
                          } else if (hadPhotoChange) {
                            ScaffoldMessenger.of(this.context).showSnackBar(
                              const SnackBar(
                                content: Text('Profile updated.'),
                              ),
                            );
                          }
                        },
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        );
      },
    );

    nameCtrl.dispose();
    if (mounted) _discardAvatarChanges();
  }

  Widget _avatarEditor(BuildContext ctx, VoidCallback refreshSheet) {
    final theme = Theme.of(ctx);
    final preview =
        _removeAvatarPending ? null : (_pendingAvatar ?? _avatarBytes);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(child: _AvatarView(bytes: preview, size: 96)),
        if (_hasPendingAvatarChange) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Tap Save to keep this change',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            AppButton(
              label: 'Choose from Gallery',
              variant: AppButtonVariant.outlined,
              icon: Icons.photo_library_rounded,
              onPressed: () => _pickAvatar(ImageSource.gallery, refreshSheet),
            ),
            AppButton(
              label: 'Take a Photo',
              variant: AppButtonVariant.outlined,
              icon: Icons.photo_camera_rounded,
              onPressed: () => _pickAvatar(ImageSource.camera, refreshSheet),
            ),
            if (preview != null)
              AppButton(
                label: 'Remove Photo',
                variant: AppButtonVariant.text,
                icon: Icons.delete_outline_rounded,
                onPressed: () {
                  setState(() {
                    _pendingAvatar = null;
                    _removeAvatarPending = true;
                  });
                  refreshSheet();
                },
              ),
          ],
        ),
      ],
    );
  }
}

class _HeaderStat extends StatelessWidget {
  const _HeaderStat({required this.value, required this.label});
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            value,
            maxLines: 1,
            style: AppTypography.insightsHeroTitle.copyWith(
              color: theme.colorScheme.onSurface,
            ),
          ),
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            label,
            maxLines: 1,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}

class _StepperRow extends StatelessWidget {
  const _StepperRow({
    required this.label,
    required this.value,
    required this.onDecrement,
    required this.onIncrement,
  });

  final String label;
  final int value;
  final VoidCallback? onDecrement;
  final VoidCallback? onIncrement;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: Theme.of(context).textTheme.titleSmall,
          ),
        ),
        IconButton(
          icon: const Icon(Icons.remove_circle_outline_rounded),
          constraints: const BoxConstraints.tightFor(width: 48, height: 48),
          onPressed: onDecrement,
        ),
        SizedBox(
          width: 32,
          child: Text(
            '$value',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        IconButton(
          icon: const Icon(Icons.add_circle_outline_rounded),
          constraints: const BoxConstraints.tightFor(width: 48, height: 48),
          onPressed: onIncrement,
        ),
      ],
    );
  }
}

class _AvatarView extends StatelessWidget {
  const _AvatarView({required this.bytes, required this.size});

  final Uint8List? bytes;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.orange.withValues(alpha: 0.15),
        shape: BoxShape.circle,
      ),
      foregroundDecoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: AppColors.orange.withValues(alpha: 0.4),
          width: 2,
        ),
      ),
      child: bytes == null
          ? Icon(
              Icons.person_rounded,
              color: AppColors.orange,
              size: size * 0.53,
            )
          : Image.memory(
              bytes!,
              width: size,
              height: size,
              fit: BoxFit.cover,
              gaplessPlayback: true,
            ),
    );
  }
}


class _QuickBentoTile extends StatelessWidget {
  const _QuickBentoTile({
    required this.icon,
    required this.title,
    required this.value,
    required this.onTap,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final String value;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return AppCard(
      padding: EdgeInsets.zero,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconBadge(
                    icon: icon,
                    size: 36,
                    iconSize: 18,
                  ),
                  if (trailing != null) trailing!,
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                title,
                style: text.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: scheme.onSurface,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: text.labelMedium?.copyWith(
                  color: AppColors.orangeDark,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
