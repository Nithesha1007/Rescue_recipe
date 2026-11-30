import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../../../core/l10n/l10n_extensions.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/voice_orb.dart';
import '../../../../core/widgets/wave_clipper.dart';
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

class _SplashPageState extends State<SplashPage> with SingleTickerProviderStateMixin {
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

/// 4-step guided onboarding flow with shared wave illustration header,
/// live app language switching, progress persistence, skip, and zero-clipping scroll.
class OnboardingPage extends StatefulWidget {
  const OnboardingPage({super.key});

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> with TickerProviderStateMixin {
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

  late final PageController _pageController;
  late final AnimationController _loopController;
  int _currentPage = 0;
  double _pageOffset = 0.0;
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
    _pageOffset = _currentPage.toDouble();
    _pageController = PageController(initialPage: _currentPage)
      ..addListener(() {
        if (_pageController.hasClients && _pageController.page != null) {
          setState(() => _pageOffset = _pageController.page!);
        }
      });

    _appLang = prefs.appLanguage;
    _voiceLang = prefs.voiceInputLanguage;
    _guideLang = prefs.guideLanguage;
    _diet = prefs.diet;
    _allergens = prefs.allergens.toSet();
    _householdSize = prefs.householdSize;
    _nameController = TextEditingController(text: prefs.displayName);

    _loopController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pageController.dispose();
    _nameController.dispose();
    _loopController.dispose();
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
    setState(() {
      _appLang = lang;
      _guideLang = lang.defaultGuideLanguage;
    });
    context.read<SettingsCubit>().updateAppLanguage(lang, syncGuideIfDefault: true);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final prefs = context.watch<SettingsCubit>().state.preferences;
    final reduceMotion =
        prefs.reduceMotion || MediaQuery.disableAnimationsOf(context);
    final media = MediaQuery.of(context);
    final isLandscape = media.orientation == Orientation.landscape;
    final headerHeight = isLandscape
        ? (media.size.height * 0.24).clamp(90.0, 140.0)
        : (media.size.height * 0.28).clamp(150.0, 230.0);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: Column(
        children: [
          _OnboardingIllustrationHeader(
            height: headerHeight,
            currentPage: _currentPage,
            pageOffset: _pageOffset,
            reduceMotion: reduceMotion,
            skipLabel: l10n.commonSkip,
            onSkip: _skipOnboarding,
          ),
          Expanded(
            child: PageView(
              controller: _pageController,
              onPageChanged: _onPageChanged,
              children: [
                _AnimatedOnboardingBody(
                  reduceMotion: reduceMotion,
                  child: _buildLanguagePage(context),
                ),
                _AnimatedOnboardingBody(
                  reduceMotion: reduceMotion,
                  child: _buildProfilePage(context),
                ),
                _AnimatedOnboardingBody(
                  reduceMotion: reduceMotion,
                  child: _buildHowItWorksPage(context, reduceMotion),
                ),
                _AnimatedOnboardingBody(
                  reduceMotion: reduceMotion,
                  child: _buildPermissionsPage(context),
                ),
              ],
            ),
          ),
          _buildBottomNavBar(context),
        ],
      ),
    );
  }

  Widget _buildBottomNavBar(BuildContext context) {
    final l10n = context.l10n;
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.md,
        ),
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          border: Border(top: BorderSide(color: context.tokens.hairline)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            if (_currentPage > 0)
              Flexible(
                child: AppButton(
                  label: l10n.commonBack,
                  variant: AppButtonVariant.text,
                  onPressed: () {
                    _pageController.previousPage(
                      duration: AppDurations.normal,
                      curve: Curves.easeInOut,
                    );
                  },
                ),
              )
            else
              const SizedBox(width: AppSpacing.xs),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: List.generate(
                  4,
                  (index) => Container(
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    width: _currentPage == index ? AppSizes.dotActive : AppSizes.dot,
                    height: AppSizes.dot,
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
            Flexible(
              child: _currentPage < 3
                  ? AppButton(
                      label: l10n.commonNext,
                      variant: AppButtonVariant.filled,
                      onPressed: () {
                        _pageController.nextPage(
                          duration: AppDurations.normal,
                          curve: Curves.easeInOut,
                        );
                      },
                    )
                  : AppButton(
                      label: l10n.commonGetStarted,
                      variant: AppButtonVariant.filled,
                      onPressed: _finishOnboarding,
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLanguagePage(BuildContext context) {
    final l10n = context.l10n;
    final tokens = context.tokens;
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.onboardingLangTitle,
            style: context.text.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            l10n.onboardingLangSubtitle,
            style: context.text.bodyMedium?.copyWith(
              color: context.colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          for (final lang in AppLanguage.values) ...[
            _LanguageSelectionCard(
              language: lang,
              isSelected: _appLang == lang,
              hairline: tokens.hairline,
              onTap: () => _selectAppLanguage(lang),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          const SizedBox(height: AppSpacing.xs),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.onboardingGuideLangTitle,
                  style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: AppSpacing.xs),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: GuideLanguage.values.map((g) {
                    final isSel = _guideLang == g;
                    return ChoiceChip(
                      label: Text(g.label, maxLines: 1, overflow: TextOverflow.ellipsis),
                      selected: isSel,
                      selectedColor: AppColors.orange,
                      onSelected: (selected) {
                        if (selected) setState(() => _guideLang = g);
                      },
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.onboardingVoiceLangTitle,
                  style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: AppSpacing.xs),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: VoiceInputLanguage.values.map((v) {
                    final isSel = _voiceLang == v;
                    return ChoiceChip(
                      label: Text(v.label, maxLines: 1, overflow: TextOverflow.ellipsis),
                      selected: isSel,
                      selectedColor: AppColors.orange,
                      onSelected: (selected) {
                        if (selected) setState(() => _voiceLang = v);
                      },
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProfilePage(BuildContext context) {
    final l10n = context.l10n;
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.onboardingProfileTitle,
            style: context.text.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            l10n.onboardingProfileSubtitle,
            style: context.text.bodyMedium?.copyWith(
              color: context.colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          AppCard(
            child: TextField(
              controller: _nameController,
              decoration: InputDecoration(
                hintText: l10n.onboardingNameHint,
                prefixIcon: const Icon(Icons.person_outline_rounded),
                border: InputBorder.none,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.onboardingDietTitle,
                  style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: AppSpacing.xs),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: DietTag.values.map((tag) {
                    final isSel = _diet == tag;
                    return ChoiceChip(
                      label: Text(tag.displayName, maxLines: 1, overflow: TextOverflow.ellipsis),
                      selected: isSel,
                      selectedColor: AppColors.orange,
                      onSelected: (selected) {
                        if (selected) setState(() => _diet = tag);
                      },
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.onboardingAllergensTitle,
                  style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: AppSpacing.xs),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: _allergenOptions.map((allergen) {
                    final isSel = _allergens.contains(allergen);
                    return FilterChip(
                      label: Text(allergen, maxLines: 1, overflow: TextOverflow.ellipsis),
                      selected: isSel,
                      selectedColor: AppColors.orange.withValues(alpha: 0.2),
                      onSelected: (selected) {
                        setState(() {
                          if (selected) {
                            _allergens.add(allergen);
                          } else {
                            _allergens.remove(allergen);
                          }
                        });
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  l10n.onboardingAllergenNote,
                  style: context.text.bodySmall?.copyWith(
                    color: context.colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          AppCard(
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.onboardingHouseholdTitle,
                        style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      Text(
                        l10n.onboardingHouseholdPeople(_householdSize),
                        style: context.text.bodySmall?.copyWith(
                          color: context.colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.remove_circle_outline_rounded),
                  onPressed: _householdSize > 1
                      ? () => setState(() => _householdSize--)
                      : null,
                ),
                Text(
                  '$_householdSize',
                  style: context.text.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                ),
                IconButton(
                  icon: const Icon(Icons.add_circle_outline_rounded),
                  onPressed: _householdSize < 10
                      ? () => setState(() => _householdSize++)
                      : null,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHowItWorksPage(BuildContext context, bool reduceMotion) {
    final l10n = context.l10n;
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.onboardingHowTitle,
            style: context.text.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            l10n.onboardingHowSubtitle,
            style: context.text.bodyMedium?.copyWith(
              color: context.colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          AppCard(
            child: Column(
              children: [
                _TimelineStepRow(
                  icon: Icons.mic_rounded,
                  title: l10n.onboardingStep1Title,
                  description: l10n.onboardingStep1Desc,
                  showLineBelow: true,
                ),
                _TimelineStepRow(
                  icon: Icons.bolt_rounded,
                  title: l10n.onboardingStep2Title,
                  description: l10n.onboardingStep2Desc,
                  showLineBelow: true,
                ),
                _TimelineStepRow(
                  icon: Icons.restaurant_rounded,
                  title: l10n.onboardingStep3Title,
                  description: l10n.onboardingStep3Desc,
                  showLineBelow: false,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          _HowItWorksLoopIllustration(
            animation: _loopController,
            reduceMotion: reduceMotion,
          ),
        ],
      ),
    );
  }

  Widget _buildPermissionsPage(BuildContext context) {
    final l10n = context.l10n;
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.onboardingPermTitle,
            style: context.text.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            l10n.onboardingPermSubtitle,
            style: context.text.bodyMedium?.copyWith(
              color: context.colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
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
          const SizedBox(height: AppSpacing.sm),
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
        ],
      ),
    );
  }
}

class _OnboardingIllustrationHeader extends StatelessWidget {
  const _OnboardingIllustrationHeader({
    required this.height,
    required this.currentPage,
    required this.pageOffset,
    required this.reduceMotion,
    required this.skipLabel,
    required this.onSkip,
  });

  final double height;
  final int currentPage;
  final double pageOffset;
  final bool reduceMotion;
  final String skipLabel;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final emojis = ['🌐', '🧑‍🍳', '🌱', '🍳'];
    final emoji = emojis[currentPage.clamp(0, 3)];
    final dx = reduceMotion ? 0.0 : (currentPage - pageOffset) * 28.0;

    return ClipPath(
      clipper: const WaveClipper(),
      child: Container(
        height: height,
        width: double.infinity,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [tokens.heroStart, tokens.heroEnd],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: SafeArea(
          bottom: false,
          child: Stack(
            children: [
              // Floating decorative circles with parallax
              Positioned(
                top: 12,
                left: 24 + dx * 0.5,
                child: _DecorCircle(size: 56, color: tokens.heroGlassFill),
              ),
              Positioned(
                bottom: 28,
                right: 28 - dx * 0.6,
                child: _DecorCircle(size: 72, color: tokens.heroGlassFill),
              ),
              Positioned(
                top: 24,
                right: 90 - dx * 0.3,
                child: _DecorCircle(size: 28, color: tokens.heroGlassBorder),
              ),
              Center(
                child: Transform.translate(
                  offset: Offset(dx, -6),
                  child: Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      color: tokens.heroGlassFill,
                      shape: BoxShape.circle,
                      border: Border.all(color: tokens.heroGlassBorder),
                    ),
                    child: Center(
                      child: Text(emoji, style: AppTypography.heroEmoji),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 4,
                right: AppSpacing.sm,
                child: TextButton(
                  onPressed: onSkip,
                  style: TextButton.styleFrom(foregroundColor: tokens.onHero),
                  child: Text(
                    skipLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DecorCircle extends StatelessWidget {
  const _DecorCircle({required this.size, required this.color});
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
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
  State<_AnimatedOnboardingBody> createState() => _AnimatedOnboardingBodyState();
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
      duration: widget.reduceMotion ? Duration.zero : AppDurations.normal,
    )..forward();
    _fade = CurvedAnimation(parent: _ctrl, curve: Curves.easeOut);
    _slide = Tween<Offset>(
      begin: widget.reduceMotion ? Offset.zero : const Offset(0, 0.05),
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

class _LanguageSelectionCard extends StatelessWidget {
  const _LanguageSelectionCard({
    required this.language,
    required this.isSelected,
    required this.hairline,
    required this.onTap,
  });

  final AppLanguage language;
  final bool isSelected;
  final Color hairline;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.md,
        ),
        decoration: BoxDecoration(
          color: isSelected
              ? AppColors.orange.withValues(alpha: 0.12)
              : Theme.of(context).colorScheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(
            color: isSelected ? AppColors.orange : hairline,
            width: isSelected ? 1.5 : 1.0,
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    language.nativeName,
                    style: context.text.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    language.sampleGreeting,
                    style: context.text.bodySmall?.copyWith(
                      color: context.colors.onSurfaceVariant,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            Icon(
              isSelected ? Icons.check_circle_rounded : Icons.circle_outlined,
              color: isSelected ? AppColors.orange : context.colors.outline,
            ),
          ],
        ),
      ),
    );
  }
}

class _TimelineStepRow extends StatelessWidget {
  const _TimelineStepRow({
    required this.icon,
    required this.title,
    required this.description,
    required this.showLineBelow,
  });

  final IconData icon;
  final String title;
  final String description;
  final bool showLineBelow;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Column(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.orange,
                ),
                child: Icon(icon, color: AppColors.white, size: AppSizes.iconSm),
              ),
              if (showLineBelow)
                Expanded(
                  child: Container(
                    width: 2,
                    color: AppColors.orange.withValues(alpha: 0.35),
                  ),
                ),
            ],
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: showLineBelow ? AppSpacing.md : 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.bold),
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
          ),
        ],
      ),
    );
  }
}

class _HowItWorksLoopIllustration extends StatelessWidget {
  const _HowItWorksLoopIllustration({
    required this.animation,
    required this.reduceMotion,
  });

  final Animation<double> animation;
  final bool reduceMotion;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: AnimatedBuilder(
        animation: animation,
        builder: (context, _) {
          final t = reduceMotion ? 0.5 : animation.value;
          final showCard = t > 0.45;
          return Row(
            children: [
              Transform.scale(
                scale: 0.92 + (t * 0.14),
                child: Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.orange.withValues(alpha: 0.16 + t * 0.14),
                  ),
                  child: const Icon(
                    Icons.mic_rounded,
                    color: AppColors.orange,
                    size: AppSizes.iconLg,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              const Icon(Icons.arrow_forward_rounded, color: AppColors.inkSoft, size: 18),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: AnimatedOpacity(
                  duration: AppDurations.fast,
                  opacity: showCard ? 1.0 : 0.55,
                  child: Container(
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      border: Border.all(color: context.tokens.hairline),
                    ),
                    child: Row(
                      children: [
                        Text('🍲', style: context.text.titleLarge),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: Text(
                            context.l10n.recipesMissionBadge,
                            style: context.text.labelMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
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
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.orange.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: AppColors.orange, size: AppSizes.iconSm),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                ),
                Text(
                  reason,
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
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.xs,
              ),
              decoration: BoxDecoration(
                color: AppColors.low.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.check_circle_rounded, color: AppColors.low, size: 16),
                  const SizedBox(width: 4),
                  Text(
                    allowedLabel,
                    style: context.text.labelSmall?.copyWith(
                      color: AppColors.low,
                      fontWeight: FontWeight.bold,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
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
                minimumSize: const Size(76, 40),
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
