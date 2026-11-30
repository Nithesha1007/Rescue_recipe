import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../../../core/constants/app_strings.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_page_scaffold.dart';
import '../../../../core/widgets/expiry_disclaimer.dart';
import '../../../ingredients/data/datasources/demo_ingredients.dart';
import '../../../ingredients/presentation/cubit/inventory_cubit.dart';
import '../../../insights/presentation/cubit/insights_cubit.dart';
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
  // ---------------------------------------------------------------------------
  // Profile picture (logic unchanged)
  // ---------------------------------------------------------------------------

  static const String _avatarFileName = 'profile_avatar.jpg';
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

  // TODO: Replace with your auth user's data once available.
  String get _displayName => 'Guest Chef';
  String get _email => 'Not signed in';

  // ---------------------------------------------------------------------------
  // Navigation
  // ---------------------------------------------------------------------------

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
              _buildAllergySection(context, prefs),
              _buildCookingSection(context, prefs),
              _buildActivitySection(context, prefs),
              _buildSettingsSection(context, prefs),
              _buildAppDataSection(context, prefs),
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
  // 1. Header: white card, avatar, name, email, Edit Profile
  // ---------------------------------------------------------------------------

  Widget _buildProfileHeader(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              GestureDetector(
                onTap: () => _showEditProfileSheet(context),
                child: Stack(
                  children: [
                    _AvatarView(bytes: _avatarBytes, size: 80),
                    Positioned(
                      right: 0,
                      bottom: 0,
                      child: Container(
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          color: AppColors.orange,
                          shape: BoxShape.circle,
                          border: Border.all(color: scheme.surface, width: 2),
                        ),
                        child: const Icon(
                          Icons.camera_alt_rounded,
                          size: 13,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(
                          Icons.mail_outline_rounded,
                          size: 18,
                          color: scheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: Text(
                            _email,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodyLarge?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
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
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.orange,
              foregroundColor: AppColors.ink,
              minimumSize: const Size.fromHeight(50),
              shape: const StadiumBorder(),
            ),
            icon: const Icon(Icons.edit_rounded, size: 20),
            label: const Text(
              'Edit Profile',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
            ),
            onPressed: () => _showEditProfileSheet(context),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 2. Dietary Preferences
  // ---------------------------------------------------------------------------

  Widget _buildDietarySection(BuildContext context, UserPreferences prefs) {
    return _SectionCard(
      title: 'Dietary Preferences',
      children: [
        _SettingRow(
          icon: Icons.restaurant_rounded,
          title: 'Food Preference',
          subtitle: prefs.diet.displayName,
          onTap: () => _open(const FoodPreferencesSubPage()),
        ),
        _SettingRow(
          icon: Icons.ramen_dining_rounded,
          title: 'Cuisine Style',
          // TODO: if UserPreferences has a cuisine field, show it here
          // (e.g. prefs.cuisine.displayName).
          subtitle: 'Choose your favourite cuisines',
          onTap: () => _open(const FoodPreferencesSubPage()),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // 3. Food Allergies
  // ---------------------------------------------------------------------------

  Widget _buildAllergySection(BuildContext context, UserPreferences prefs) {
    final allergens = prefs.allergens;
    return _SectionCard(
      title: 'Food Allergies',
      children: [
        _SettingRow(
          icon: Icons.warning_amber_rounded,
          title: 'Foods to Avoid',
          subtitle: allergens.isEmpty
              ? 'No allergies added'
              : allergens.join(', '),
          onTap: () => _open(const FoodPreferencesSubPage()),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // 4. Cooking Preferences
  // ---------------------------------------------------------------------------

  Widget _buildCookingSection(BuildContext context, UserPreferences prefs) {
    return _SectionCard(
      title: 'Cooking Preferences',
      children: [
        _SettingRow(
          icon: Icons.soup_kitchen_rounded,
          title: 'Skill Level',
          subtitle: '${prefs.cookingSkill.label} \u00B7 '
              '${prefs.spiceLevel.label} spice',
          onTap: () => _open(const FoodPreferencesSubPage()),
        ),
        _SettingRow(
          icon: Icons.people_outline_rounded,
          title: 'Household & Portions',
          subtitle: '${prefs.householdSize} '
              '${prefs.householdSize == 1 ? 'person' : 'people'} \u00B7 '
              '${prefs.defaultServings} servings',
          onTap: () => _open(const HouseholdSubPage()),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // 5. My Activity: three separate rounded cards (live from InsightsCubit)
  // ---------------------------------------------------------------------------

  Widget _buildActivitySection(BuildContext context, UserPreferences prefs) {
    final summary = context.watch<InsightsCubit>().state.summary;

    final rescued = summary == null ? '\u2014' : '${summary.rescuedCount}';
    final streak = summary == null ? '\u2014' : '${summary.currentStreak}';
    final saved = summary == null
        ? '\u2014'
        : '${prefs.currencySymbol}'
            '${summary.estimatedMoneySaved.toStringAsFixed(0)}';

    return _SectionBlock(
      title: 'My Activity',
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: _ActivityCard(
                icon: Icons.eco_rounded,
                value: rescued,
                label: 'Items\nRescued',
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: _ActivityCard(
                icon: Icons.local_fire_department_rounded,
                value: streak,
                label: 'Day\nStreak',
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: _ActivityCard(
                icon: Icons.savings_rounded,
                value: saved,
                label: 'Est.\nSaved',
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 6. Settings
  // ---------------------------------------------------------------------------

  Widget _buildSettingsSection(BuildContext context, UserPreferences prefs) {
    final cubit = context.read<SettingsCubit>();
    final time = '${prefs.notifyHour.toString().padLeft(2, '0')}:'
        '${prefs.notifyMinute.toString().padLeft(2, '0')}';

    return _SectionCard(
      title: 'Settings',
      children: [
        _SettingRow(
          icon: Icons.notifications_active_rounded,
          title: 'Notifications',
          subtitle: prefs.notificationsEnabled
              ? 'Daily expiry alerts at $time'
              : 'Expiry alerts are off',
          trailing: Switch(
            value: prefs.notificationsEnabled,
            activeTrackColor: AppColors.orange,
            onChanged: (val) => cubit.updatePreferences(
              prefs.copyWith(notificationsEnabled: val),
            ),
          ),
          onTap: () => _open(const NotificationsSubPage()),
        ),
        _SettingRow(
          icon: Icons.language_rounded,
          title: 'Language',
          subtitle: '${prefs.appLanguage.nativeName} \u00B7 '
              'Voice: ${prefs.voiceInputLanguage.label}',
          onTap: () => _open(const VoiceLanguageSubPage()),
        ),
        _SettingRow(
          icon: Icons.shield_rounded,
          title: 'Privacy Policy',
          subtitle: 'How your data is used',
          onTap: () => _open(const DataPrivacySubPage()),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // 7. App & Data
  // ---------------------------------------------------------------------------

  Widget _buildAppDataSection(BuildContext context, UserPreferences prefs) {
    final themeLabel = switch (prefs.themeMode) {
      ThemeMode.system => 'System default',
      ThemeMode.light => 'Light',
      ThemeMode.dark => 'Dark',
    };

    return _SectionCard(
      title: 'App & Data',
      children: [
        _SettingRow(
          icon: Icons.palette_rounded,
          title: 'Appearance',
          subtitle: themeLabel,
          onTap: () => _open(const AppearanceSubPage()),
        ),
        _SettingRow(
          icon: Icons.record_voice_over_rounded,
          title: 'Voice & Read Aloud',
          subtitle: 'Voice input and spoken guidance',
          onTap: () => _open(const VoiceLanguageSubPage()),
        ),
        _SettingRow(
          icon: Icons.currency_exchange_rounded,
          title: 'Currency Symbol',
          subtitle: 'Used for estimated savings \u00B7 ${prefs.currencySymbol}',
          onTap: () => _open(const EstimatesSubPage()),
        ),
        _SettingRow(
          icon: Icons.auto_awesome_rounded,
          title: 'AI & Connection',
          subtitle: prefs.allowAiIllustration
              ? 'Gemini \u00B7 AI illustrations on'
              : 'Gemini \u00B7 AI illustrations off',
          onTap: () => _open(const AiConnectionSubPage()),
        ),
        _SettingRow(
          icon: Icons.storage_rounded,
          title: 'Data & Storage',
          subtitle: 'Export, delete and privacy details',
          onTap: () => _open(const DataPrivacySubPage()),
        ),
        _SettingRow(
          icon: Icons.download_rounded,
          title: 'Load Demo Data',
          subtitle: 'Fill your kitchen with sample ingredients',
          onTap: _loadDemoData,
        ),
        _SettingRow(
          icon: Icons.help_outline_rounded,
          title: 'Help & Support',
          subtitle: 'Voice commands, FAQ and feedback',
          onTap: () => _open(const HelpSupportSubPage()),
        ),
        _SettingRow(
          icon: Icons.info_outline_rounded,
          title: 'About ${AppStrings.appName}',
          subtitle: 'Version 1.0.0',
          onTap: () => _open(const AboutSubPage()),
        ),
      ],
    );
  }

  Future<void> _loadDemoData() async {
    final inventoryCubit = context.read<InventoryCubit>();
    final items = DemoIngredients.load();
    await inventoryCubit.addMany(items);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Loaded ${items.length} demo ingredients.')),
    );
  }

  // ---------------------------------------------------------------------------
  // 8. Logout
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
          minimumSize: const Size.fromHeight(52),
          shape: const StadiumBorder(),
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
        content: const Text(
          'You will need to sign in again to access your account.',
        ),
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

  /// TODO: Call your auth sign-out here.
  void _onLogout(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Sign-in is not connected yet.')),
    );
  }

  // ---------------------------------------------------------------------------
  // Edit profile (photo) sheet (unchanged)
  // ---------------------------------------------------------------------------

  Future<void> _showEditProfileSheet(BuildContext context) async {
    _discardAvatarChanges();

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
                      const SizedBox(height: AppSpacing.lg),
                      AppButton(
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
                                content: Text(
                                  "Couldn't save your profile picture. "
                                  'Please try again.',
                                ),
                              ),
                            );
                          } else if (hadPhotoChange) {
                            ScaffoldMessenger.of(this.context).showSnackBar(
                              const SnackBar(
                                content: Text('Profile picture updated.'),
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

// -----------------------------------------------------------------------------
// Private widgets (page-local, no dependency on settings_tile.dart)
// -----------------------------------------------------------------------------

/// Orange section label above any block.
class _SectionBlock extends StatelessWidget {
  const _SectionBlock({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(
              left: AppSpacing.xs,
              bottom: AppSpacing.xs,
              top: AppSpacing.xs,
            ),
            child: Text(
              title,
              style: theme.textTheme.titleMedium?.copyWith(
                color: AppColors.orange,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          child,
        ],
      ),
    );
  }
}

/// Section label + one rounded card that holds [_SettingRow]s with dividers.
class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return _SectionBlock(
      title: title,
      child: Material(
        color: scheme.surface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.xl),
          side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.7)),
        ),
        child: Column(
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0)
                Divider(
                  height: 1,
                  thickness: 1,
                  indent: 56,
                  endIndent: AppSpacing.md,
                  color: scheme.outlineVariant.withValues(alpha: 0.5),
                ),
              children[i],
            ],
          ],
        ),
      ),
    );
  }
}

/// Plain icon, title + subtitle, and a chevron (or custom trailing).
class _SettingRow extends StatelessWidget {
  const _SettingRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.trailing,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: 14,
        ),
        child: Row(
          children: [
            Icon(icon, size: 26, color: scheme.onSurfaceVariant),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            trailing ??
                Icon(Icons.chevron_right_rounded, color: scheme.onSurface),
          ],
        ),
      ),
    );
  }
}

/// One of the three separate cards under "My Activity".
class _ActivityCard extends StatelessWidget {
  const _ActivityCard({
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
    final scheme = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: AppSpacing.md,
        horizontal: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.7)),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: AppColors.orange.withValues(alpha: 0.14),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: AppColors.orange, size: 22),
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
          const SizedBox(height: 4),
          Text(
            label,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

/// Circular profile avatar: saved photo, or the default person icon.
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