import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../../../core/constants/app_strings.dart';
import '../../../../core/di/injection.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_page_scaffold.dart';
import '../../../../core/widgets/expiry_disclaimer.dart';
import '../../../../core/widgets/settings_tile.dart';
import '../../../cooking/data/services/tts_service.dart';
import '../../../ingredients/data/datasources/demo_ingredients.dart';
import '../../../ingredients/presentation/cubit/inventory_cubit.dart';
import '../../../recipes/domain/entities/diet_tag.dart';
import '../../domain/entities/cuisine_tag.dart';
import '../../domain/entities/user_preferences.dart';
import '../cubit/settings_cubit.dart';
import '../cubit/settings_state.dart';

/// Cooking skill levels shown in the Cooking Preferences section.
enum _SkillLevel {
  beginner('Beginner', 'Simple steps, basic techniques'),
  intermediate('Intermediate', 'Comfortable with most recipes'),
  advanced('Advanced', 'Confident with complex dishes');

  const _SkillLevel(this.label, this.description);
  final String label;
  final String description;
}

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  bool _isTestingSpeech = false;

  // TODO: UserPreferences has no allergy / skill-level fields yet, so these
  // live in page state and reset on restart. Move them into UserPreferences
  // to persist them through SettingsCubit.updatePreferences().
  final Set<String> _allergies = <String>{};
  _SkillLevel _skillLevel = _SkillLevel.beginner;

  static const List<String> _allergyOptions = [
    'Peanuts',
    'Tree Nuts',
    'Milk',
    'Eggs',
    'Shellfish',
    'Fish',
    'Soy',
    'Wheat / Gluten',
    'Sesame',
  ];

  // ---------------------------------------------------------------------------
  // Profile picture
  // ---------------------------------------------------------------------------

  static const String _avatarFileName = 'profile_avatar.jpg';
  final ImagePicker _picker = ImagePicker();

  /// Saved picture currently shown in the header.
  Uint8List? _avatarBytes;

  /// Picture picked in the Edit Profile sheet but not saved yet.
  Uint8List? _pendingAvatar;

  /// User tapped "Remove Photo" in the sheet but has not saved yet.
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
    } catch (_) {
      // No saved picture or storage unavailable: keep the default avatar.
    }
  }

  /// Writes (or deletes) the pending picture. Returns false if saving failed.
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
      if (picked == null) return; // User cancelled.
      final bytes = await picked.readAsBytes();
      if (!mounted) return;
      setState(() {
        _pendingAvatar = bytes;
        _removeAvatarPending = false;
      });
      refreshSheet();
    } on PlatformException catch (e) {
      // image_picker reports denied access as *_access_denied.
      if (e.code.contains('access_denied')) {
        final isCamera = source == ImageSource.camera;
        final openSettings = await _showPermissionDialog(
          icon: isCamera
              ? Icons.no_photography_rounded
              : Icons.photo_library_rounded,
          title: isCamera ? 'Camera access is off' : 'Photo access is off',
          message: isCamera
              ? 'Camera access is turned off for RescueRecipe. Open App '
                  'Settings → Permissions → Camera and choose Allow.'
              : 'Photo access is turned off for RescueRecipe. Open App '
                  'Settings → Permissions → Photos and choose Allow.',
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

  /// Camera-only permission flow. The gallery never calls this: it uses the
  /// system photo picker, which needs no runtime permission.
  ///
  /// 1. Already granted → open the camera.
  /// 2. Not granted yet → explain, then "Allow Camera" shows the Android
  ///    permission prompt.
  /// 3. Denied → explain again; "Allow Camera" retries the prompt.
  /// 4. Permanently denied ("Don't allow" twice / "Don't ask again") →
  ///    Android won't show the prompt any more, so guide to App Settings.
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
              'won\'t ask again.\n\nTo take a profile picture, open App '
              'Settings → Permissions → Camera and choose Allow.\n\n'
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
            ? 'RescueRecipe can\'t take a profile picture without camera '
                'access. Tap Allow Camera to try again, or choose a picture '
                'from your gallery instead.'
            : 'RescueRecipe needs camera access to take your profile '
                'picture. The photo is stored only on this device.',
        primaryLabel: 'Allow Camera',
      );
      if (!allow) return false;

      // Shows the real Android/iOS permission prompt.
      status = await Permission.camera.request();
      if (status.isGranted || status.isLimited) return true;
      wasDenied = true;
    }
    return false;
  }

  /// Permission explanation dialog with "Not now" and a primary action.
  /// Returns true when the primary action was tapped.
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
        title: const Text('Couldn\'t load photo'),
        content: const Text('Something went wrong while getting the picture. Please try again.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  // TODO: No user/account source exists in the app yet. Replace these with
  // your auth user's data once available.
  String get _displayName => 'Guest Chef';
  String get _email => 'Not signed in';

  // TODO: Wire these to your recipes / cooking / insights data sources.
  // null renders as "—".
  int? get _savedRecipesCount => null;
  int? get _cookingHistoryCount => null;
  double? get _wasteReducedKg => null;

  // ---------------------------------------------------------------------------
  // Existing actions (unchanged behaviour)
  // ---------------------------------------------------------------------------

  Future<void> _testSpeech(double rate, {VoidCallback? refresh}) async {
    if (_isTestingSpeech) return;
    setState(() => _isTestingSpeech = true);
    refresh?.call();

    try {
      final tts = sl<TtsService>();
      await tts.setSpeechRate(rate);
      await tts.speak("Hello! This is how I will read recipes for you.");
    } catch (_) {
      // Best effort in test environments
    } finally {
      if (mounted) {
        setState(() => _isTestingSpeech = false);
        refresh?.call();
      }
    }
  }

  // ---------------------------------------------------------------------------
  // Page
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return AppPageScaffold(
      title: 'Profile',
      subtitle: 'Your food profile and app settings',
      scrollable: true,
      body: BlocBuilder<SettingsCubit, SettingsState>(
        builder: (context, state) {
          final prefs = state.preferences;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildProfileHeader(context),
              const SizedBox(height: AppSpacing.md),
              _buildDietarySection(context, prefs),
              const SizedBox(height: AppSpacing.md),
              _buildAllergiesSection(context),
              const SizedBox(height: AppSpacing.md),
              _buildCookingSection(context),
              const SizedBox(height: AppSpacing.md),
              _buildActivitySection(context, prefs),
              const SizedBox(height: AppSpacing.md),
              _buildSettingsSection(context, prefs),
              const SizedBox(height: AppSpacing.md),
              _buildAppAndDataSection(context, prefs),
              const SizedBox(height: AppSpacing.md),
              const ExpiryDisclaimer(),
              const SizedBox(height: AppSpacing.lg),
              _buildLogoutButton(context),
              const SizedBox(height: AppSpacing.xl),
            ],
          );
        },
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 1. Profile header
  // ---------------------------------------------------------------------------

  Widget _buildProfileHeader(BuildContext context) {
    final theme = Theme.of(context);

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              _AvatarView(bytes: _avatarBytes, size: 64),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _displayName,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Icon(
                          Icons.mail_outline_rounded,
                          size: 14,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: Text(
                            _email,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          AppButton(
            label: 'Edit Profile',
            icon: Icons.edit_rounded,
            variant: AppButtonVariant.tonal,
            expand: true,
            onPressed: () => _showEditProfileSheet(context),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 2. Dietary preferences
  // ---------------------------------------------------------------------------

  Widget _buildDietarySection(BuildContext context, UserPreferences prefs) {
    return SettingsSection(
      title: 'Dietary Preferences',
      children: [
        SettingsTile(
          icon: Icons.restaurant_rounded,
          title: 'Food Preference',
          subtitle: prefs.diet.displayName,
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => _showSheet(
            title: 'Food Preference',
            builder: (sheetCtx) => _settingsBuilder(
              (prefs) => _dietChips(sheetCtx, prefs),
            ),
          ),
        ),
        SettingsTile(
          icon: Icons.ramen_dining_rounded,
          title: 'Cuisine Style',
          subtitle: prefs.cuisine.displayName,
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => _showSheet(
            title: 'Cuisine Style',
            builder: (sheetCtx) => _settingsBuilder(
              (prefs) => _cuisineChips(sheetCtx, prefs),
            ),
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // 3. Food allergies
  // ---------------------------------------------------------------------------

  Widget _buildAllergiesSection(BuildContext context) {
    final theme = Theme.of(context);

    return SettingsSection(
      title: 'Food Allergies',
      children: [
        SettingsTile(
          icon: Icons.warning_amber_rounded,
          title: 'Foods to Avoid',
          subtitle: _allergies.isEmpty
              ? 'No allergies added'
              : '${_allergies.length} selected',
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => _showSheet(
            title: 'Food Allergies',
            builder: (sheetCtx) => StatefulBuilder(
              builder: (ctx, setSheet) =>
                  _allergyChips(() => setSheet(() {})),
            ),
          ),
          bottomControl: _allergies.isEmpty
              ? null
              : Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: _allergies
                      .map(
                        (a) => Chip(
                          label: Text(a),
                          avatar: Icon(
                            Icons.block_rounded,
                            size: 16,
                            color: AppColors.critical,
                          ),
                          labelStyle: theme.textTheme.labelMedium,
                          visualDensity: VisualDensity.compact,
                        ),
                      )
                      .toList(),
                ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // 4. Cooking preferences
  // ---------------------------------------------------------------------------

  Widget _buildCookingSection(BuildContext context) {
    return SettingsSection(
      title: 'Cooking Preferences',
      children: [
        SettingsTile(
          icon: Icons.soup_kitchen_rounded,
          title: 'Skill Level',
          subtitle: _skillLevel.label,
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => _showSheet(
            title: 'Cooking Skill Level',
            builder: (sheetCtx) => StatefulBuilder(
              builder: (ctx, setSheet) =>
                  _skillOptions(() => setSheet(() {})),
            ),
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // 5. My activity
  // ---------------------------------------------------------------------------

  Widget _buildActivitySection(BuildContext context, UserPreferences prefs) {
    String count(int? v) => v == null ? '—' : '$v';
    final waste = _wasteReducedKg == null
        ? '—'
        : '${_wasteReducedKg!.toStringAsFixed(1)} kg';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SectionLabel('My Activity'),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _ActivityStat(
                  icon: Icons.bookmark_rounded,
                  value: count(_savedRecipesCount),
                  label: 'Saved Recipes',
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: _ActivityStat(
                  icon: Icons.history_rounded,
                  value: count(_cookingHistoryCount),
                  label: 'Cooking History',
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: _ActivityStat(
                  icon: Icons.eco_rounded,
                  value: waste,
                  label: 'Food Waste Reduced',
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // 6. Settings
  // ---------------------------------------------------------------------------

  Widget _buildSettingsSection(BuildContext context, UserPreferences prefs) {
    final cubit = context.read<SettingsCubit>();

    return SettingsSection(
      title: 'Settings',
      children: [
        SettingsTile(
          icon: Icons.notifications_active_rounded,
          title: 'Notifications',
          subtitle: prefs.notificationsEnabled
              ? 'Daily expiry alerts at ${_formatTime(prefs.notifyHour, prefs.notifyMinute)}'
              : 'Expiry alerts are off',
          trailing: Switch(
            value: prefs.notificationsEnabled,
            activeTrackColor: AppColors.orange,
            onChanged: (val) {
              cubit.updatePreferences(prefs.copyWith(notificationsEnabled: val));
            },
          ),
          onTap: prefs.notificationsEnabled
              ? () => _showSheet(
                    title: 'Notifications',
                    builder: (sheetCtx) => _settingsBuilder(
                      (prefs) => _notificationOptions(sheetCtx, prefs),
                    ),
                  )
              : null,
        ),
        SettingsTile(
          icon: Icons.language_rounded,
          title: 'Language',
          subtitle: 'Voice recognition accent',
          trailing: DropdownButton<String>(
            value: prefs.speechLocale,
            underline: const SizedBox.shrink(),
            // Keep the menu inside the visible area on short screens; it
            // scrolls when the options don't fit.
            menuMaxHeight: MediaQuery.sizeOf(context).height * 0.5,
            items: const [
              DropdownMenuItem(value: 'en_IN', child: Text('English (India)')),
              DropdownMenuItem(value: 'en_US', child: Text('English (US)')),
              DropdownMenuItem(value: 'en_GB', child: Text('English (UK)')),
            ],
            onChanged: (val) {
              if (val != null) {
                cubit.updatePreferences(prefs.copyWith(speechLocale: val));
              }
            },
          ),
        ),
        SettingsTile(
          icon: Icons.privacy_tip_rounded,
          title: 'Privacy Policy',
          subtitle: 'How your data is used',
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => _showPrivacyPolicy(context),
        ),
      ],
    );
  }

  /// All previously existing settings, kept working behind compact rows.
  Widget _buildAppAndDataSection(BuildContext context, UserPreferences prefs) {
    final themeLabel = switch (prefs.themeMode) {
      ThemeMode.system => 'System default',
      ThemeMode.light => 'Light',
      ThemeMode.dark => 'Dark',
    };

    return SettingsSection(
      title: 'App & Data',
      children: [
        SettingsTile(
          icon: Icons.palette_rounded,
          title: 'Appearance',
          subtitle: themeLabel,
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => _showSheet(
            title: 'Appearance',
            builder: (sheetCtx) => _settingsBuilder(_themeSelector),
          ),
        ),
        SettingsTile(
          icon: Icons.record_voice_over_rounded,
          title: 'Voice & Read Aloud',
          subtitle: 'Speed ${(prefs.speechRate * 2).toStringAsFixed(1)}x',
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => _showSheet(
            title: 'Voice & Read Aloud',
            builder: (sheetCtx) => StatefulBuilder(
              builder: (ctx, setSheet) => _settingsBuilder(
                (prefs) => _speechOptions(ctx, prefs, () {
                  if (ctx.mounted) setSheet(() {});
                }),
              ),
            ),
          ),
        ),
        SettingsTile(
          icon: Icons.currency_exchange_rounded,
          title: 'Currency Symbol',
          subtitle: 'Used for estimated savings · ${prefs.currencySymbol}',
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => _showSheet(
            title: 'Currency Symbol',
            builder: (sheetCtx) =>
                _settingsBuilder((prefs) => _currencyChips(sheetCtx, prefs)),
          ),
        ),
        SettingsTile(
          icon: Icons.storage_rounded,
          title: 'Data & Storage',
          subtitle: 'Load demo data or clear local data',
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => _showSheet(
            title: 'Data & Storage',
            builder: _dataControls,
          ),
        ),
        SettingsTile(
          icon: Icons.info_outline_rounded,
          title: 'About ${AppStrings.appName}',
          subtitle: 'Version 1.0.0',
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => _showAbout(context),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // 7. Logout
  // ---------------------------------------------------------------------------

  Widget _buildLogoutButton(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        icon: const Icon(Icons.logout_rounded),
        label: const Text('Log Out'),
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.critical,
          side: BorderSide(color: AppColors.critical.withValues(alpha: 0.5)),
          minimumSize: const Size.fromHeight(48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.lg),
          ),
        ),
        onPressed: () => _confirmLogout(context),
      ),
    );
  }

  void _confirmLogout(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        scrollable: true,
        title: const Text('Log out?'),
        content: const Text('You will need to sign in again to access your account.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.critical),
            onPressed: () {
              Navigator.of(dialogCtx).pop();
              _onLogout(context);
            },
            child: const Text('Log Out'),
          ),
        ],
      ),
    );
  }

  /// TODO: Call your auth sign-out here (e.g. AuthCubit.signOut()) and let
  /// your existing navigation/auth guard route back to the login screen.
  void _onLogout(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Sign-in is not connected yet.')),
    );
  }

  // ---------------------------------------------------------------------------
  // Sheets & dialogs
  // ---------------------------------------------------------------------------

  /// Shared bottom sheet used by every selector on this page.
  ///
  /// - Height is capped at 90% of the space left above the keyboard, and the
  ///   body scrolls when its content is taller than that.
  /// - `useSafeArea` only protects the top/sides, so the bottom system
  ///   navigation / gesture bar is handled by an inner bottom-only SafeArea.
  /// - Keyboard insets lift the whole sheet (title, body and footer).
  /// - An optional [footer] stays pinned below the scrolling body so primary
  ///   actions are always reachable.
  Future<void> _showSheet({
    required String title,
    required WidgetBuilder builder,
    WidgetBuilder? footer,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 640),
      builder: (sheetCtx) {
        final theme = Theme.of(sheetCtx);
        final mq = MediaQuery.of(sheetCtx);
        final availableHeight = mq.size.height - mq.viewInsets.bottom;

        return AnimatedPadding(
          duration: const Duration(milliseconds: 150),
          curve: Curves.easeOut,
          padding: EdgeInsets.only(bottom: mq.viewInsets.bottom),
          child: SafeArea(
            top: false,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: availableHeight * 0.9),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                    child: Text(
                      title,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Flexible(
                    child: SingleChildScrollView(
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: EdgeInsets.fromLTRB(
                        AppSpacing.md,
                        0,
                        AppSpacing.md,
                        footer == null ? AppSpacing.lg : AppSpacing.md,
                      ),
                      child: builder(sheetCtx),
                    ),
                  ),
                  if (footer != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.md,
                        0,
                        AppSpacing.md,
                        AppSpacing.lg,
                      ),
                      child: footer(sheetCtx),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  /// Rebuilds sheet content from the page's SettingsCubit so sheets stay in
  /// sync without needing their own providers.
  Widget _settingsBuilder(Widget Function(UserPreferences prefs) build) {
    return BlocBuilder<SettingsCubit, SettingsState>(
      bloc: context.read<SettingsCubit>(),
      builder: (_, state) => build(state.preferences),
    );
  }

  Future<void> _showEditProfileSheet(BuildContext context) async {
    _discardAvatarChanges();

    await _showSheet(
      title: 'Edit Profile',
      builder: (sheetCtx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          void refresh() {
            if (ctx.mounted) setSheet(() {});
          }

          return _settingsBuilder(
            (prefs) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const _SheetLabel('Profile Picture'),
                _avatarEditor(ctx, refresh),
                const SizedBox(height: AppSpacing.md),
                const _SheetLabel('Food Preference'),
                _dietChips(ctx, prefs),
                const SizedBox(height: AppSpacing.md),
                const _SheetLabel('Cuisine Style'),
                _cuisineChips(ctx, prefs),
                const SizedBox(height: AppSpacing.md),
                const _SheetLabel('Food Allergies'),
                _allergyChips(refresh),
                const SizedBox(height: AppSpacing.md),
                const _SheetLabel('Cooking Skill Level'),
                _skillOptions(refresh),
              ],
            ),
          );
        },
      ),
      footer: (sheetCtx) => AppButton(
        label: 'Save',
        icon: Icons.check_rounded,
        expand: true,
        onPressed: () async {
          final hadPhotoChange = _hasPendingAvatarChange;
          final saved = await _saveAvatarChanges();
          if (sheetCtx.mounted) Navigator.of(sheetCtx).pop();
          if (!mounted) return;
          if (!saved) {
            ScaffoldMessenger.of(this.context).showSnackBar(
              const SnackBar(
                content: Text('Couldn\'t save your profile picture. Please try again.'),
              ),
            );
          } else if (hadPhotoChange) {
            ScaffoldMessenger.of(this.context).showSnackBar(
              const SnackBar(content: Text('Profile picture updated.')),
            );
          }
        },
      ),
    );

    // Sheet dismissed without saving: drop any unsaved photo change.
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

  void _showPrivacyPolicy(BuildContext context) {
    // TODO: Replace with a link to your published privacy policy if you have one.
    showDialog<void>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        scrollable: true,
        icon: const Icon(Icons.privacy_tip_rounded),
        title: const Text('Privacy Policy'),
        content: const Text(
          'Your ingredient inventory and preferences are stored on this device.\n\n'
          'When you use AI features, your requests are sent to Google Gemini to '
          'generate suggestions.\n\n'
          'You can delete all locally stored data at any time from '
          'App & Data → Data & Storage.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _showAbout(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        scrollable: true,
        icon: const Icon(Icons.restaurant_menu_rounded, color: AppColors.orange),
        title: Text('${AppStrings.appName} v1.0.0'),
        content: const Text(
          'Speak your ingredients, rescue your food, reduce food waste.\n\n'
          '• AI suggestions are intended for inspiration only and do not constitute food safety advice.\n'
          '• Savings amounts and streaks are illustrative estimates and game mechanics.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _showClearConfirmation(BuildContext context) {
    final settingsCubit = context.read<SettingsCubit>();
    final inventoryCubit = context.read<InventoryCubit>();

    showDialog<void>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        scrollable: true,
        title: const Text('Clear All Data?'),
        content: const Text(
          'This will permanently delete all your inventory items and reset settings. This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.critical,
            ),
            onPressed: () {
              Navigator.of(dialogCtx).pop();
              settingsCubit.clearAll();
              inventoryCubit.loadIngredients();
            },
            child: const Text('Delete Everything'),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Reusable editors
  // ---------------------------------------------------------------------------

  Widget _dietChips(BuildContext ctx, UserPreferences prefs) {
    final cubit = context.read<SettingsCubit>();
    return Wrap(
      spacing: AppSpacing.xs,
      runSpacing: AppSpacing.xs,
      children: DietTag.values.map((tag) {
        return _choiceChip(
          ctx,
          label: tag.displayName,
          selected: prefs.diet == tag,
          onSelected: () => cubit.updatePreferences(prefs.copyWith(diet: tag)),
        );
      }).toList(),
    );
  }

  Widget _cuisineChips(BuildContext ctx, UserPreferences prefs) {
    final cubit = context.read<SettingsCubit>();
    return Wrap(
      spacing: AppSpacing.xs,
      runSpacing: AppSpacing.xs,
      children: CuisineTag.values.map((cuisine) {
        return _choiceChip(
          ctx,
          label: cuisine.displayName,
          selected: prefs.cuisine == cuisine,
          onSelected: () =>
              cubit.updatePreferences(prefs.copyWith(cuisine: cuisine)),
        );
      }).toList(),
    );
  }

  Widget _currencyChips(BuildContext ctx, UserPreferences prefs) {
    final cubit = context.read<SettingsCubit>();
    const currencies = ['₹', '\$', '€', '£'];
    return Wrap(
      spacing: AppSpacing.xs,
      runSpacing: AppSpacing.xs,
      children: currencies.map((curr) {
        return _choiceChip(
          ctx,
          label: curr,
          selected: prefs.currencySymbol == curr,
          onSelected: () =>
              cubit.updatePreferences(prefs.copyWith(currencySymbol: curr)),
        );
      }).toList(),
    );
  }

  Widget _choiceChip(
    BuildContext ctx, {
    required String label,
    required bool selected,
    required VoidCallback onSelected,
  }) {
    final theme = Theme.of(ctx);
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      selectedColor: AppColors.orange,
      labelStyle: TextStyle(
        color: selected ? theme.colorScheme.onPrimary : null,
        fontWeight: selected ? FontWeight.bold : FontWeight.normal,
      ),
      onSelected: (value) {
        if (value) onSelected();
      },
    );
  }

  Widget _allergyChips(VoidCallback refreshSheet) {
    return Wrap(
      spacing: AppSpacing.xs,
      runSpacing: AppSpacing.xs,
      children: _allergyOptions.map((allergy) {
        final selected = _allergies.contains(allergy);
        return FilterChip(
          label: Text(allergy),
          selected: selected,
          selectedColor: AppColors.critical.withValues(alpha: 0.15),
          checkmarkColor: AppColors.critical,
          onSelected: (value) {
            setState(() {
              value ? _allergies.add(allergy) : _allergies.remove(allergy);
            });
            refreshSheet();
          },
        );
      }).toList(),
    );
  }

  Widget _skillOptions(VoidCallback refreshSheet) {
    return SettingsSection(
      children: _SkillLevel.values.map((level) {
        final selected = _skillLevel == level;
        return SettingsTile(
          icon: Icons.local_dining_rounded,
          title: level.label,
          subtitle: level.description,
          trailing: Icon(
            selected
                ? Icons.radio_button_checked_rounded
                : Icons.radio_button_off_rounded,
            color: selected ? AppColors.orange : null,
          ),
          onTap: () {
            setState(() => _skillLevel = level);
            refreshSheet();
          },
        );
      }).toList(),
    );
  }

  Widget _notificationOptions(BuildContext ctx, UserPreferences prefs) {
    final cubit = context.read<SettingsCubit>();
    return SettingsSection(
      children: [
        SettingsTile(
          icon: Icons.access_time_rounded,
          title: 'Alert Time',
          subtitle: _formatTime(prefs.notifyHour, prefs.notifyMinute),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () async {
            final picked = await showTimePicker(
              context: ctx,
              initialTime: TimeOfDay(
                hour: prefs.notifyHour,
                minute: prefs.notifyMinute,
              ),
            );
            if (picked != null) {
              cubit.updatePreferences(prefs.copyWith(
                notifyHour: picked.hour,
                notifyMinute: picked.minute,
              ));
            }
          },
        ),
        SettingsTile(
          icon: Icons.event_rounded,
          title: 'Alert Day Before Expiry',
          trailing: Switch(
            value: prefs.notifyDayBefore,
            activeTrackColor: AppColors.orange,
            onChanged: (val) {
              cubit.updatePreferences(prefs.copyWith(notifyDayBefore: val));
            },
          ),
        ),
        SettingsTile(
          icon: Icons.today_rounded,
          title: 'Alert On Expiry Day',
          trailing: Switch(
            value: prefs.notifyOnExpiryDay,
            activeTrackColor: AppColors.orange,
            onChanged: (val) {
              cubit.updatePreferences(prefs.copyWith(notifyOnExpiryDay: val));
            },
          ),
        ),
        SettingsTile(
          icon: Icons.admin_panel_settings_rounded,
          title: 'Device Permissions',
          subtitle: 'If alerts fail to fire, verify notification permissions.',
          trailing: TextButton(
            onPressed: () => openAppSettings(),
            child: const Text('Open'),
          ),
        ),
      ],
    );
  }

  Widget _themeSelector(UserPreferences prefs) {
    final cubit = context.read<SettingsCubit>();
    return SizedBox(
      width: double.infinity,
      child: SegmentedButton<ThemeMode>(
        segments: const [
          ButtonSegment(
            value: ThemeMode.system,
            label: Text('System'),
            icon: Icon(Icons.brightness_auto_rounded),
          ),
          ButtonSegment(
            value: ThemeMode.light,
            label: Text('Light'),
            icon: Icon(Icons.light_mode_rounded),
          ),
          ButtonSegment(
            value: ThemeMode.dark,
            label: Text('Dark'),
            icon: Icon(Icons.dark_mode_rounded),
          ),
        ],
        selected: {prefs.themeMode},
        onSelectionChanged: (selected) {
          cubit.updatePreferences(prefs.copyWith(themeMode: selected.first));
        },
      ),
    );
  }

  Widget _speechOptions(
    BuildContext ctx,
    UserPreferences prefs,
    VoidCallback refreshSheet,
  ) {
    final theme = Theme.of(ctx);
    final cubit = context.read<SettingsCubit>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Pace used when reciting cooking steps',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        Row(
          children: [
            Text('Slow', style: theme.textTheme.bodySmall),
            Expanded(
              child: Slider(
                value: prefs.speechRate,
                min: 0.3,
                max: 0.8,
                divisions: 5,
                label: '${(prefs.speechRate * 2).toStringAsFixed(1)}x',
                activeColor: AppColors.orange,
                onChanged: (val) {
                  cubit.updatePreferences(prefs.copyWith(speechRate: val));
                },
              ),
            ),
            Text('Fast', style: theme.textTheme.bodySmall),
          ],
        ),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            AppButton(
              label: _isTestingSpeech ? 'Speaking...' : 'Test Voice',
              variant: AppButtonVariant.outlined,
              icon: Icons.volume_up_rounded,
              loading: _isTestingSpeech,
              onPressed: () =>
                  _testSpeech(prefs.speechRate, refresh: refreshSheet),
            ),
            TextButton.icon(
              icon: const Icon(Icons.settings_voice_rounded, size: AppSizes.iconSm),
              label: const Text('Voice Settings'),
              onPressed: () => sl<TtsService>().openVoiceSettings(),
            ),
          ],
        ),
      ],
    );
  }

  Widget _dataControls(BuildContext sheetCtx) {
    final inventoryCubit = context.read<InventoryCubit>();
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: [
        AppButton(
          label: 'Load Demo Data',
          variant: AppButtonVariant.outlined,
          icon: Icons.download_rounded,
          onPressed: () async {
            final items = DemoIngredients.load();
            await inventoryCubit.addMany(items);
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Loaded ${items.length} demo ingredients.')),
              );
            }
          },
        ),
        AppButton(
          label: 'Clear All My Data',
          variant: AppButtonVariant.outlined,
          icon: Icons.delete_forever_rounded,
          onPressed: () {
            Navigator.of(sheetCtx).pop();
            _showClearConfirmation(context);
          },
        ),
      ],
    );
  }

  String _formatTime(int hour, int minute) =>
      '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';
}

// -----------------------------------------------------------------------------
// Small private widgets (page-local, not shared)
// -----------------------------------------------------------------------------

/// Circular profile avatar: the saved photo, or the default person icon.
/// Uses the same orange tint and ring as the original header avatar.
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

/// Matches the title style used by [SettingsSection].
class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(
        left: AppSpacing.xs,
        bottom: AppSpacing.xs,
        top: AppSpacing.sm,
      ),
      child: Text(
        text,
        style: theme.textTheme.labelLarge?.copyWith(
          color: theme.colorScheme.primary,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

class _SheetLabel extends StatelessWidget {
  const _SheetLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: Text(
        text,
        style: Theme.of(context).textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
      ),
    );
  }
}

class _ActivityStat extends StatelessWidget {
  const _ActivityStat({
    required this.icon,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      padding: const EdgeInsets.symmetric(
        vertical: AppSpacing.md,
        horizontal: AppSpacing.sm,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              color: AppColors.orange.withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: AppColors.orange, size: AppSizes.iconSm),
          ),
          const SizedBox(height: AppSpacing.sm),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}