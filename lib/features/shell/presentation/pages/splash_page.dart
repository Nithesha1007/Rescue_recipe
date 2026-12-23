import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../../../core/l10n/l10n_extensions.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/icon_badge.dart';
import '../../../../core/widgets/voice_orb.dart';
import '../../../recipes/domain/entities/diet_tag.dart';
import '../../../settings/domain/entities/user_preferences.dart';
import '../../../settings/presentation/cubit/settings_cubit.dart';
import 'app_shell.dart';

/// Animated Splash screen that seamlessly transitions to Onboarding or AppShell.
class SplashPage extends StatefulWidget {
  const SplashPage({super.key});

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: AppDurations.slow,
    )..forward();

    _navigateAfterDelay();
  }

  Future<void> _navigateAfterDelay() async {
    final prefs = context.read<SettingsCubit>().state.preferences;
    final isReducedMotion = prefs.reduceMotion;
    final delay = isReducedMotion
        ? const Duration(milliseconds: 150)
        : const Duration(milliseconds: 1200);

    await Future.delayed(delay);
    if (!mounted) return;

    if (prefs.hasCompletedOnboarding) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const AppShell()),
      );
    } else {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const OnboardingPage()),
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      backgroundColor: AppColors.forest,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            VoiceOrb(
              active: true,
              level: 0.8,
              semanticLabel: l10n.appName,
            ),
            const SizedBox(height: AppSpacing.xxl),
            Text(
              l10n.appName,
              style: context.text.headlineMedium?.copyWith(
                color: AppColors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              l10n.appTagline,
              style: context.text.bodyMedium?.copyWith(
                color: AppColors.mist,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Compact, 4-step guided onboarding flow with unified layout, safe-area
/// handling, live language switching, and zero-overflow scrolling.
class OnboardingPage extends StatefulWidget {
  const OnboardingPage({super.key});

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  static const List<String> _allergenOptions = [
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

  static const List<IconData> _pageIcons = [
    Icons.translate_rounded,
    Icons.kitchen_rounded,
    Icons.auto_awesome_rounded,
    Icons.verified_user_rounded,
  ];

  late final PageController _pageController;
  int _currentPage = 0;
  bool _micAllowed = false;
  bool _notifsAllowed = false;

  late AppLanguage _appLang;
  late VoiceInputLanguage _voiceLang;
  late GuideLanguage _guideLang;
  late DietTag _diet;
  late Set<String> _allergens;
  int _householdSize = 2;
  late final TextEditingController _nameController;

  @override
  void initState() {
    super.initState();
    final prefs = context.read<SettingsCubit>().state.preferences;
    _currentPage = prefs.onboardingPage.clamp(0, 3);
    _pageController = PageController(initialPage: _currentPage);

    _appLang = prefs.appLanguage;
    _voiceLang = prefs.voiceInputLanguage;
    _guideLang = prefs.guideLanguage;
    _diet = prefs.diet;
    _allergens = prefs.allergens.toSet();
    _householdSize = prefs.householdSize;
    _nameController = TextEditingController(text: prefs.displayName);
  }

  @override
  void dispose() {
    _pageController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  void _onPageChanged(int index) {
    setState(() => _currentPage = index);
    context.read<SettingsCubit>().updateOnboardingPage(index);
  }

  void _skipOnboarding() {
    final cubit = context.read<SettingsCubit>();
    final current = cubit.state.preferences;
    cubit.updatePreferences(current.copyWith(
      hasCompletedOnboarding: true,
      onboardingPage: 0,
    ));
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const AppShell()),
    );
  }

  void _finishOnboarding() {
    final cubit = context.read<SettingsCubit>();
    final current = cubit.state.preferences;
    final name = _nameController.text.trim();

    cubit.updatePreferences(current.copyWith(
      hasCompletedOnboarding: true,
      onboardingPage: 0,
      appLanguage: _appLang,
      voiceInputLanguage: _voiceLang,
      guideLanguage: _guideLang,
      diet: _diet,
      allergens: _allergens.toList(),
      householdSize: _householdSize,
      displayName: name,
    ));

    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const AppShell()),
    );
  }

  void _selectAppLanguage(AppLanguage lang) {
    HapticFeedback.selectionClick();
    setState(() {
      _appLang = lang;
      _guideLang = lang.defaultGuideLanguage;
    });
    context
        .read<SettingsCubit>()
        .updateAppLanguage(lang, syncGuideIfDefault: true);
  }

  void _goToPreviousPage() {
    _pageController.previousPage(
      duration: AppDurations.fast,
      curve: Curves.easeOut,
    );
  }

  void _goToNextPage() {
    _pageController.nextPage(
      duration: AppDurations.fast,
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final prefs = context.watch<SettingsCubit>().state.preferences;
    final reduceMotion =
        prefs.reduceMotion || MediaQuery.disableAnimationsOf(context);
    final media = MediaQuery.of(context);
    final showIllustration = media.viewInsets.bottom == 0 &&
        media.size.height >= AppSizes.onboardingMinHeightForIllustration;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: Column(
        children: [
          _buildTopRow(context),
          Expanded(
            child: PageView(
              controller: _pageController,
              onPageChanged: _onPageChanged,
              children: [
                _buildScrollablePage(
                  context: context,
                  pageIndex: 0,
                  reduceMotion: reduceMotion,
                  showIllustration: showIllustration,
                  title: context.l10n.onboardingLangTitle,
                  subtitle: context.l10n.onboardingLangSubtitle,
                  children: _buildLanguageBlocks(context),
                ),
                _buildScrollablePage(
                  context: context,
                  pageIndex: 1,
                  reduceMotion: reduceMotion,
                  showIllustration: showIllustration,
                  title: context.l10n.onboardingProfileTitle,
                  subtitle: context.l10n.onboardingProfileSubtitle,
                  children: _buildProfileBlocks(context),
                ),
                _buildScrollablePage(
                  context: context,
                  pageIndex: 2,
                  reduceMotion: reduceMotion,
                  showIllustration: showIllustration,
                  title: context.l10n.onboardingHowTitle,
                  subtitle: context.l10n.onboardingHowSubtitle,
                  children: _buildHowItWorksBlocks(context),
                ),
                _buildScrollablePage(
                  context: context,
                  pageIndex: 3,
                  reduceMotion: reduceMotion,
                  showIllustration: showIllustration,
                  title: context.l10n.onboardingPermTitle,
                  subtitle: context.l10n.onboardingPermSubtitle,
                  children: _buildPermissionsBlocks(context),
                ),
              ],
            ),
          ),
          _buildBottomNavBar(context),
        ],
      ),
    );
  }

  Widget _buildTopRow(BuildContext context) {
    final l10n = context.l10n;
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.xs,
        ),
        child: Row(
          children: [
            SizedBox(
              width: AppSizes.minTap,
              height: AppSizes.minTap,
              child: _currentPage > 0
                  ? IconButton(
                      icon: const Icon(Icons.arrow_back_ios_new_rounded),
                      tooltip: l10n.commonBack,
                      onPressed: _goToPreviousPage,
                    )
                  : const SizedBox.shrink(),
            ),
            Expanded(
              child: Text(
                'Step ${_currentPage + 1} of 4',
                textAlign: TextAlign.center,
                style: context.text.labelSmall?.copyWith(
                  color: context.colors.onSurfaceVariant,
                ),
              ),
            ),
            TextButton(
              onPressed: _skipOnboarding,
              style: TextButton.styleFrom(
                minimumSize: const Size(AppSizes.minTap, AppSizes.minTap),
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(l10n.commonSkip, maxLines: 1),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildScrollablePage({
    required BuildContext context,
    required int pageIndex,
    required bool reduceMotion,
    required bool showIllustration,
    required String title,
    required String subtitle,
    required List<Widget> children,
  }) {
    return _AnimatedOnboardingBody(
      reduceMotion: reduceMotion,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSizes.onboardingGutter,
          AppSpacing.xs,
          AppSizes.onboardingGutter,
          AppSpacing.xl,
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppSizes.onboardingMaxWidth,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (showIllustration) ...[
                  Center(
                    child: IconBadge(
                      icon: _pageIcons[pageIndex],
                      size: AppSizes.onboardingIllustration,
                      iconSize: AppSizes.onboardingIllustrationIcon,
                      isCircle: true,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                ],
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: AppTypography.onboardingTitle.copyWith(
                    color: context.colors.onSurface,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  subtitle,
                  textAlign: TextAlign.center,
                  style: context.text.bodyMedium?.copyWith(
                    color: context.colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                for (int i = 0; i < children.length; i++) ...[
                  children[i],
                  if (i < children.length - 1)
                    const SizedBox(height: AppSpacing.md),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBottomNavBar(BuildContext context) {
    final l10n = context.l10n;
    final primaryLabel =
        _currentPage < 3 ? l10n.commonNext : l10n.commonGetStarted;
    final primaryAction = _currentPage < 3 ? _goToNextPage : _finishOnboarding;

    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSizes.onboardingGutter,
          vertical: AppSpacing.md,
        ),
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          border: Border(top: BorderSide(color: context.tokens.hairline)),
        ),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppSizes.onboardingMaxWidth,
            ),
            child: Row(
              children: [
                if (_currentPage > 0)
                  Flexible(
                    flex: 0,
                    child: TextButton(
                      onPressed: _goToPreviousPage,
                      style: TextButton.styleFrom(
                        minimumSize: const Size(0, AppSizes.minTap),
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.xs,
                        ),
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(l10n.commonBack, maxLines: 1),
                      ),
                    ),
                  )
                else
                  const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: List.generate(
                          4,
                          (index) => AnimatedContainer(
                            duration: AppDurations.fast,
                            margin: const EdgeInsets.symmetric(horizontal: 3),
                            width: _currentPage == index
                                ? AppSizes.onboardingDotActive
                                : AppSizes.onboardingDot,
                            height: AppSizes.onboardingDot,
                            decoration: BoxDecoration(
                              color: _currentPage == index
                                  ? AppColors.orange
                                  : context.colors.outlineVariant,
                              borderRadius: BorderRadius.circular(AppRadius.pill),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Flexible(
                  flex: 2,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: FilledButton(
                      onPressed: () {
                        HapticFeedback.lightImpact();
                        primaryAction();
                      },
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(
                          AppSizes.onboardingPrimaryMinWidth,
                          AppSizes.minTap,
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                        ),
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(primaryLabel, maxLines: 1),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // --------------------------------------------------------------- Page 1

  List<Widget> _buildLanguageBlocks(BuildContext context) {
    final l10n = context.l10n;
    final tokens = context.tokens;

    return [
      AppCard(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _OnboardingCardHeader(
              icon: Icons.translate_rounded,
              title: 'App language',
              caption: 'Menus, buttons, and alerts',
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                for (int i = 0; i < AppLanguage.values.length; i++) ...[
                  Expanded(
                    child: _LanguageTile(
                      language: AppLanguage.values[i],
                      englishName: _englishName(AppLanguage.values[i]),
                      isSelected: _appLang == AppLanguage.values[i],
                      hairline: tokens.hairline,
                      onTap: () => _selectAppLanguage(AppLanguage.values[i]),
                    ),
                  ),
                  if (i < AppLanguage.values.length - 1)
                    const SizedBox(width: AppSpacing.sm),
                ],
              ],
            ),
          ],
        ),
      ),
      AppCard(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _OnboardingCardHeader(
              icon: Icons.record_voice_over_rounded,
              title: l10n.onboardingGuideLangTitle,
              caption: 'Step-by-step recipe instructions',
            ),
            const SizedBox(height: AppSpacing.md),
            _SegmentedOptionBar<GuideLanguage>(
              options: GuideLanguage.values,
              selected: _guideLang,
              labelOf: (g) => g.label,
              onSelected: (g) {
                HapticFeedback.selectionClick();
                setState(() => _guideLang = g);
              },
            ),
          ],
        ),
      ),
      AppCard(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _OnboardingCardHeader(
              icon: Icons.mic_rounded,
              title: l10n.onboardingVoiceLangTitle,
              caption: 'Hands-free kitchen voice commands',
            ),
            const SizedBox(height: AppSpacing.md),
            _SegmentedOptionBar<VoiceInputLanguage>(
              options: VoiceInputLanguage.values,
              selected: _voiceLang,
              labelOf: (v) => v == VoiceInputLanguage.auto ? 'Auto' : v.label,
              iconOf: (v) =>
                  v == VoiceInputLanguage.auto ? Icons.mic_rounded : null,
              onSelected: (v) {
                HapticFeedback.selectionClick();
                setState(() => _voiceLang = v);
              },
            ),
          ],
        ),
      ),
      Text(
        'You can change these anytime in Profile.',
        textAlign: TextAlign.center,
        style: context.text.bodySmall?.copyWith(
          color: context.colors.onSurfaceVariant,
        ),
      ),
    ];
  }

  String _englishName(AppLanguage lang) => switch (lang) {
        AppLanguage.en => 'English',
        AppLanguage.ta => 'Tamil',
        AppLanguage.hi => 'Hindi',
      };

  // --------------------------------------------------------------- Page 2

  List<Widget> _buildProfileBlocks(BuildContext context) {
    final l10n = context.l10n;
    final scheme = context.colors;

    return [
      AppCard(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: TextField(
          controller: _nameController,
          textInputAction: TextInputAction.done,
          decoration: InputDecoration(
            labelText: l10n.onboardingNameHint,
            prefixIcon: const Icon(Icons.person_outline_rounded),
            filled: true,
            fillColor: scheme.surfaceContainerHigh,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.md),
              borderSide: BorderSide.none,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.md),
              borderSide: BorderSide.none,
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.md),
              borderSide: BorderSide(color: scheme.primary, width: 1.5),
            ),
          ),
        ),
      ),
      AppCard(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _OnboardingCardHeader(
              icon: Icons.restaurant_rounded,
              title: l10n.onboardingDietTitle,
            ),
            const SizedBox(height: AppSpacing.md),
            _EqualOptionGrid(
              itemCount: DietTag.values.length,
              itemBuilder: (context, index) {
                final tag = DietTag.values[index];
                return _SelectableGridTile(
                  label: tag.displayName,
                  icon: _dietIcon(tag),
                  selected: _diet == tag,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(() => _diet = tag);
                  },
                );
              },
            ),
          ],
        ),
      ),
      AppCard(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _OnboardingCardHeader(
              icon: Icons.warning_amber_rounded,
              title: l10n.onboardingAllergensTitle,
            ),
            const SizedBox(height: AppSpacing.md),
            _EqualOptionGrid(
              itemCount: _allergenOptions.length,
              itemBuilder: (context, index) {
                final allergen = _allergenOptions[index];
                final isSel = _allergens.contains(allergen);
                return _SelectableGridTile(
                  label: allergen,
                  emoji: _allergenEmoji(allergen),
                  icon: allergen == 'Sesame' ? Icons.grain_rounded : null,
                  selected: isSel,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(() {
                      if (isSel) {
                        _allergens.remove(allergen);
                      } else {
                        _allergens.add(allergen);
                      }
                    });
                  },
                );
              },
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.info_outline_rounded,
                  size: 16,
                  color: scheme.onSurfaceVariant,
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    l10n.onboardingAllergenNote,
                    style: context.text.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      AppCard(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          children: [
            const IconBadge(icon: Icons.group_rounded),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.onboardingHouseholdTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.titleSmall,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    l10n.onboardingHouseholdPeople(_householdSize),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              icon: const Icon(Icons.remove_circle_outline_rounded),
              constraints: const BoxConstraints.tightFor(
                width: 44,
                height: 44,
              ),
              padding: EdgeInsets.zero,
              onPressed: _householdSize > 1
                  ? () {
                      HapticFeedback.selectionClick();
                      setState(() => _householdSize--);
                    }
                  : null,
            ),
            SizedBox(
              width: 28,
              child: Text(
                '$_householdSize',
                textAlign: TextAlign.center,
                style: context.text.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.add_circle_outline_rounded),
              constraints: const BoxConstraints.tightFor(
                width: 44,
                height: 44,
              ),
              padding: EdgeInsets.zero,
              onPressed: _householdSize < 10
                  ? () {
                      HapticFeedback.selectionClick();
                      setState(() => _householdSize++);
                    }
                  : null,
            ),
          ],
        ),
      ),
    ];
  }

  IconData _dietIcon(DietTag tag) => switch (tag) {
        DietTag.none => Icons.block_rounded,
        DietTag.vegetarian => Icons.eco_rounded,
        DietTag.vegan => Icons.spa_rounded,
        DietTag.eggFree => Icons.egg_outlined,
        DietTag.dairyFree => Icons.water_drop_outlined,
        DietTag.glutenFree => Icons.grain_rounded,
        DietTag.nonVegetarian => Icons.set_meal_rounded,
      };

  String? _allergenEmoji(String allergen) => switch (allergen) {
        'Peanuts' => '🥜',
        'Tree Nuts' => '🌰',
        'Milk' => '🥛',
        'Eggs' => '🥚',
        'Shellfish' => '🦐',
        'Fish' => '🐟',
        'Soy' => '🫘',
        'Wheat / Gluten' => '🌾',
        _ => null,
      };

  // --------------------------------------------------------------- Page 3

  List<Widget> _buildHowItWorksBlocks(BuildContext context) {
    final l10n = context.l10n;
    return [
      AppCard(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          children: [
            _NumberedStepRow(
              stepNumber: 1,
              title: l10n.onboardingStep1Title,
              description: l10n.onboardingStep1Desc,
            ),
            const SizedBox(height: AppSpacing.lg),
            _NumberedStepRow(
              stepNumber: 2,
              title: l10n.onboardingStep2Title,
              description: l10n.onboardingStep2Desc,
            ),
            const SizedBox(height: AppSpacing.lg),
            _NumberedStepRow(
              stepNumber: 3,
              title: l10n.onboardingStep3Title,
              description: l10n.onboardingStep3Desc,
            ),
          ],
        ),
      ),
    ];
  }

  // --------------------------------------------------------------- Page 4

  List<Widget> _buildPermissionsBlocks(BuildContext context) {
    final l10n = context.l10n;
    return [
      _PermissionCardRow(
        icon: Icons.mic_rounded,
        title: l10n.onboardingMicTitle,
        reason: l10n.onboardingMicReason,
        allowed: _micAllowed,
        allowLabel: l10n.commonAllow,
        allowedLabel: l10n.commonAllowed,
        onAllow: () async {
          final status = await Permission.microphone.request();
          if (mounted && status.isGranted) {
            setState(() => _micAllowed = true);
          }
        },
      ),
      _PermissionCardRow(
        icon: Icons.notifications_active_outlined,
        title: l10n.onboardingNotifTitle,
        reason: l10n.onboardingNotifReason,
        allowed: _notifsAllowed,
        allowLabel: l10n.commonAllow,
        allowedLabel: l10n.commonAllowed,
        onAllow: () async {
          final status = await Permission.notification.request();
          if (mounted && status.isGranted) {
            setState(() => _notifsAllowed = true);
          }
        },
      ),
    ];
  }
}

class _AnimatedOnboardingBody extends StatefulWidget {
  const _AnimatedOnboardingBody({
    required this.child,
    required this.reduceMotion,
  });

  final Widget child;
  final bool reduceMotion;

  @override
  State<_AnimatedOnboardingBody> createState() =>
      _AnimatedOnboardingBodyState();
}

class _AnimatedOnboardingBodyState extends State<_AnimatedOnboardingBody>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _fade;
  late final Animation<Offset> _slide;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: widget.reduceMotion ? Duration.zero : AppDurations.fast,
    )..forward();
    _fade = CurvedAnimation(parent: _ctrl, curve: Curves.easeOut);
    _slide = Tween<Offset>(
      begin: widget.reduceMotion ? Offset.zero : const Offset(0, 0.04),
      end: Offset.zero,
    ).animate(_fade);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _fade,
      child: SlideTransition(
        position: _slide,
        child: widget.child,
      ),
    );
  }
}

class _OnboardingCardHeader extends StatelessWidget {
  const _OnboardingCardHeader({
    required this.icon,
    required this.title,
    this.caption,
  });

  final IconData icon;
  final String title;
  final String? caption;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        IconBadge(icon: icon),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.text.titleSmall,
              ),
              if (caption != null) ...[
                const SizedBox(height: 2),
                Text(
                  caption!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.bodySmall?.copyWith(
                    color: context.colors.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _LanguageTile extends StatelessWidget {
  const _LanguageTile({
    required this.language,
    required this.englishName,
    required this.isSelected,
    required this.hairline,
    required this.onTap,
  });

  final AppLanguage language;
  final String englishName;
  final bool isSelected;
  final Color hairline;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: Container(
        constraints: const BoxConstraints(minHeight: 68),
        decoration: BoxDecoration(
          gradient: isSelected
              ? LinearGradient(
                  colors: [
                    AppColors.orange.withValues(alpha: 0.18),
                    AppColors.orange.withValues(alpha: 0.08),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                )
              : null,
          color: isSelected ? null : scheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(
            color: isSelected ? AppColors.orange : hairline,
            width: isSelected ? 1.5 : 1.0,
          ),
        ),
        child: Stack(
          children: [
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: AppSpacing.md,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        language.nativeName,
                        maxLines: 1,
                        style: AppTypography.onboardingLangNative.copyWith(
                          color: isSelected
                              ? AppColors.orangeDark
                              : scheme.onSurface,
                        ),
                      ),
                    ),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        englishName,
                        maxLines: 1,
                        style: context.text.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (isSelected)
              Positioned(
                top: AppSpacing.xs,
                right: AppSpacing.xs,
                child: Container(
                  width: AppSizes.onboardingCheckBadge,
                  height: AppSizes.onboardingCheckBadge,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.orange,
                  ),
                  child: const Icon(
                    Icons.check_rounded,
                    size: 12,
                    color: AppColors.white,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _SegmentedOptionBar<T> extends StatelessWidget {
  const _SegmentedOptionBar({
    required this.options,
    required this.selected,
    required this.labelOf,
    required this.onSelected,
    this.iconOf,
  });

  final List<T> options;
  final T selected;
  final String Function(T) labelOf;
  final IconData? Function(T)? iconOf;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final useTwoByTwo = width < AppSizes.onboardingSegmentedMinWidth ||
        textScale > AppSizes.onboardingSegmentedMaxTextScale;

    if (useTwoByTwo) {
      return Column(
        children: [
          for (int row = 0; row < options.length; row += 2) ...[
            if (row > 0) const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Expanded(child: _buildSegment(context, options[row])),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: row + 1 < options.length
                      ? _buildSegment(context, options[row + 1])
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ],
        ],
      );
    }

    return Row(
      children: [
        for (int i = 0; i < options.length; i++) ...[
          if (i > 0) const SizedBox(width: AppSpacing.xs),
          Expanded(child: _buildSegment(context, options[i])),
        ],
      ],
    );
  }

  Widget _buildSegment(BuildContext context, T option) {
    final isSelected = option == selected;
    final scheme = context.colors;
    final icon = iconOf?.call(option);
    final fg = isSelected ? AppColors.white : scheme.onSurface;

    return InkWell(
      onTap: () => onSelected(option),
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minHeight: AppSizes.onboardingChipHeight,
        ),
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.xs,
            vertical: AppSpacing.sm,
          ),
          decoration: BoxDecoration(
            gradient: isSelected
                ? const LinearGradient(
                    colors: [AppColors.actionAddStart, AppColors.actionAddEnd],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  )
                : null,
            color: isSelected ? null : scheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: isSelected
                ? null
                : Border.all(color: context.tokens.hairline),
          ),
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 14, color: fg),
                    const SizedBox(width: AppSpacing.xs),
                  ],
                  Text(
                    labelOf(option),
                    maxLines: 1,
                    style: context.text.labelMedium?.copyWith(color: fg),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _EqualOptionGrid extends StatelessWidget {
  const _EqualOptionGrid({
    required this.itemCount,
    required this.itemBuilder,
  });

  final int itemCount;
  final Widget Function(BuildContext context, int index) itemBuilder;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final columns = width >= AppSizes.onboardingWideGridBreakpoint ? 3 : 2;
    final rowCount = (itemCount + columns - 1) ~/ columns;

    return Column(
      children: [
        for (int row = 0; row < rowCount; row++) ...[
          if (row > 0) const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              for (int col = 0; col < columns; col++) ...[
                if (col > 0) const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: (row * columns + col) < itemCount
                      ? itemBuilder(context, row * columns + col)
                      : const SizedBox.shrink(),
                ),
              ],
            ],
          ),
        ],
      ],
    );
  }
}

class _SelectableGridTile extends StatelessWidget {
  const _SelectableGridTile({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    this.emoji,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  final String? emoji;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    final fg = selected ? AppColors.white : scheme.onSurface;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: Container(
        height: AppSizes.onboardingGridTileHeight,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
        decoration: BoxDecoration(
          gradient: selected
              ? const LinearGradient(
                  colors: [AppColors.actionAddStart, AppColors.actionAddEnd],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                )
              : null,
          color: selected ? null : scheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: selected
              ? null
              : Border.all(color: context.tokens.hairline),
        ),
        child: Row(
          children: [
            if (emoji != null) ...[
              Text(emoji!, style: AppTypography.smallEmoji),
              const SizedBox(width: AppSpacing.xs),
            ] else if (icon != null) ...[
              Icon(icon, size: 18, color: fg),
              const SizedBox(width: AppSpacing.xs),
            ],
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.text.labelMedium?.copyWith(color: fg),
              ),
            ),
            if (selected) ...[
              const SizedBox(width: AppSpacing.xs),
              const Icon(Icons.check_rounded, size: 16, color: AppColors.white),
            ],
          ],
        ),
      ),
    );
  }
}

class _NumberedStepRow extends StatelessWidget {
  const _NumberedStepRow({
    required this.stepNumber,
    required this.title,
    required this.description,
  });

  final int stepNumber;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: AppSizes.onboardingStepBadge,
          height: AppSizes.onboardingStepBadge,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.orange,
          ),
          child: Center(
            child: Text(
              '$stepNumber',
              style: context.text.titleSmall?.copyWith(
                color: AppColors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: context.text.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                description,
                style: context.text.bodySmall?.copyWith(
                  color: context.colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PermissionCardRow extends StatelessWidget {
  const _PermissionCardRow({
    required this.icon,
    required this.title,
    required this.reason,
    required this.allowed,
    required this.allowLabel,
    required this.allowedLabel,
    required this.onAllow,
  });

  final IconData icon;
  final String title;
  final String reason;
  final bool allowed;
  final String allowLabel;
  final String allowedLabel;
  final VoidCallback onAllow;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Row(
        children: [
          IconBadge(icon: icon),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: context.text.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  reason,
                  maxLines: 2,
                  style: context.text.bodySmall?.copyWith(
                    color: context.colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          if (allowed)
            Container(
              constraints: const BoxConstraints(
                minWidth: AppSizes.onboardingAllowMinWidth,
              ),
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.sm,
              ),
              decoration: BoxDecoration(
                color: AppColors.low.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.check_circle_rounded,
                    color: AppColors.low,
                    size: 16,
                  ),
                  const SizedBox(width: 4),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      allowedLabel,
                      maxLines: 1,
                      style: context.text.labelMedium?.copyWith(
                        color: AppColors.low,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            )
          else
            FilledButton.tonal(
              onPressed: onAllow,
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.xs,
                ),
                minimumSize: const Size(
                  AppSizes.onboardingAllowMinWidth,
                  AppSizes.minTap,
                ),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(allowLabel, maxLines: 1),
              ),
            ),
        ],
      ),
    );
  }
}
