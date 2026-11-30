// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Tamil (`ta`).
class AppLocalizationsTa extends AppLocalizations {
  AppLocalizationsTa([String locale = 'ta']) : super(locale);

  @override
  String get appName => 'RescueRecipe';

  @override
  String get appTagline => 'பேசுங்கள். சமையுங்கள். உணவைக் காப்பாற்றுங்கள்.';

  @override
  String get expiryDisclaimer =>
      'காலாவதி லேபிள்கள் தோராயமானவை; பயன்படுத்தும் முன் சரிபார்க்கவும்.';

  @override
  String get navHome => 'முகப்பு';

  @override
  String get navKitchen => 'Kitchen';

  @override
  String get navKitchenFull => 'என் Kitchen';

  @override
  String get navRecipes => 'Recipe';

  @override
  String get navInsights => 'தகவல்';

  @override
  String get navProfile => 'சுயவிவரம்';

  @override
  String get commonSkip => 'தவிர்';

  @override
  String get commonBack => 'பின்';

  @override
  String get commonNext => 'அடுத்து';

  @override
  String get commonGetStarted => 'தொடங்கலாம்';

  @override
  String get commonCancel => 'ரத்து';

  @override
  String get commonSave => 'சேமி';

  @override
  String get commonClose => 'மூடு';

  @override
  String get commonApply => 'பயன்படுத்து';

  @override
  String get commonReset => 'மீட்டமை';

  @override
  String get commonRetry => 'மீண்டும் முயற்சி';

  @override
  String get commonUndo => 'திரும்பப் பெறு';

  @override
  String get commonDelete => 'நீக்கு';

  @override
  String get commonEdit => 'திருத்து';

  @override
  String get commonAllow => 'அனுமதி';

  @override
  String get commonAllowed => 'அனுமதிக்கப்பட்டது';

  @override
  String get commonSeeAll => 'அனைத்தும்';

  @override
  String get commonClearAll => 'அனைத்தும் நீக்கு';

  @override
  String get commonClearFilters => 'வடிகட்டி நீக்கு';

  @override
  String get onboardingLangTitle => 'மொழியைத் தேர்ந்தெடுக்கவும்';

  @override
  String get onboardingLangSubtitle =>
      'ஆப் மொழியைத் தேர்ந்தெடுக்கவும். சுயவிவரத்தில் எப்போதும் மாற்றலாம்.';

  @override
  String get onboardingGuideLangTitle => 'சமையல் வழிகாட்டி மொழி';

  @override
  String get onboardingVoiceLangTitle => 'குரல் உள்ளீடு';

  @override
  String get onboardingLangWelcomeEn => 'Welcome';

  @override
  String get onboardingLangWelcomeTa => 'வணக்கம்';

  @override
  String get onboardingLangWelcomeHi => 'नमस्ते';

  @override
  String get onboardingProfileTitle => 'உங்கள் Kitchen விவரம்';

  @override
  String get onboardingProfileSubtitle =>
      'உங்கள் விருப்பத்திற்கேற்ப Recipe மற்றும் அளவுகளை அமைக்கவும்.';

  @override
  String get onboardingNameHint => 'உங்கள் பெயர் (விருப்பம்)';

  @override
  String get onboardingDietTitle => 'உணவு முறை';

  @override
  String get onboardingAllergensTitle => 'ஒவ்வாமை பொருட்கள்';

  @override
  String get onboardingAllergenNote =>
      'மறைமுக ஒவ்வாமை பொருட்கள் விடுபடலாம், லேபிளை எப்போதும் சரிபார்க்கவும்.';

  @override
  String get onboardingHouseholdTitle => 'குடும்ப உறுப்பினர்கள்';

  @override
  String onboardingHouseholdPeople(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count நபர்கள்',
      one: '1 நபர்',
    );
    return '$_temp0';
  }

  @override
  String get onboardingHowTitle => 'செயல்படும் விதம்';

  @override
  String get onboardingHowSubtitle =>
      'கையில் உள்ள பொருட்களை 3 எளிய படிகளில் உணவாக மாற்றுங்கள்.';

  @override
  String get onboardingStep1Title => 'பொருட்களைச் சொல்லுங்கள்';

  @override
  String get onboardingStep1Desc =>
      '\"தக்காளி 3 நாட்கள்\" எனச் சாதாரணமாகப் பேசுங்கள்.';

  @override
  String get onboardingStep2Title => 'முன்னுரிமை வரிசை';

  @override
  String get onboardingStep2Desc =>
      'விரைவில் தீரும் பொருட்களுக்கான Recipe-கள் முதலில் வரும்.';

  @override
  String get onboardingStep3Title => 'கைகள் இல்லாமல் சமையல்';

  @override
  String get onboardingStep3Desc =>
      'குரல் வழிமுறைகள் மற்றும் டைமருடன் எளிதாகச் சமையுங்கள்.';

  @override
  String get onboardingPermTitle => 'சமைக்கத் தயார்!';

  @override
  String get onboardingPermSubtitle =>
      'குரல் பதிவு மற்றும் நினைவூட்டல்களுக்கு அனுமதி அளிக்கவும். அனுமதி இல்லாமலும் தொடரலாம்.';

  @override
  String get onboardingMicTitle => 'மைக்ரோஃபோன்';

  @override
  String get onboardingMicReason =>
      'பொருட்களைச் சொல்லவும் குரல் சமையலுக்கும் உதவும்';

  @override
  String get onboardingNotifTitle => 'காலாவதி அறிவிப்பு';

  @override
  String get onboardingNotifReason =>
      'தேதி முடிவதற்கு முன் நினைவூட்டல் பெறலாம்';

  @override
  String homeGreeting(String name) {
    return 'வணக்கம், $name';
  }

  @override
  String get homeHeroQuestion => 'இன்று எந்த உணவைக் காப்பாற்றலாம்?';

  @override
  String get homeSpeakIngredients => 'தட்டி பொருட்களைச் சொல்லுங்கள்';

  @override
  String get homePulseTotal => 'உங்கள் Kitchen-இல்';

  @override
  String get homePulseExpiring => 'இன்று கவனிக்க வேண்டும்';

  @override
  String get homePulseRecipes => 'சமைக்கலாம்';

  @override
  String get homeActionAdd => 'சேர்';

  @override
  String get homeActionScan => 'ஸ்கேன்';

  @override
  String get homeActionShoppingList => 'வாங்கும் பட்டியல்';

  @override
  String get homeActionGenerate => 'உருவாக்கு';

  @override
  String homeAttentionHeadline(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count பொருட்களைக் கவனிக்க வேண்டும்',
      one: '1 பொருளைக் கவனிக்க வேண்டும்',
      zero: 'கவனிக்க வேண்டிய பொருட்கள் இல்லை',
    );
    return '$_temp0';
  }

  @override
  String get homeStatusExpired => 'காலாவதி';

  @override
  String get homeStatusToday => 'இன்று';

  @override
  String get homeStatusWeek => 'இந்த வாரம்';

  @override
  String get homeStatusLater => 'பிறகு';

  @override
  String get homeStatusNoDate => 'தேதி இல்லை';

  @override
  String get homeQuantityNotSet => 'அளவு அமைக்கவில்லை';

  @override
  String get homeExpiringSoon => 'விரைவில் முடியும் பொருட்கள்';

  @override
  String get homeUseNow => 'இப்போது பயன்படுத்து';

  @override
  String get homeTodaysMission => 'இன்றைய சிறப்பு Recipe';

  @override
  String get homeViewRecipe => 'Recipe பார்க்க';

  @override
  String homeMissionDetails(String ingredients, int minutes) {
    return '$ingredients பயன்படுத்து • $minutes நிமிடம்';
  }

  @override
  String get homeTipTitle => 'சமையல் குறிப்பு';

  @override
  String get homeNextTip => 'அடுத்த குறிப்பு';

  @override
  String get homeTipDo => 'செய்யவும்';

  @override
  String get homeTipDont => 'செய்ய வேண்டாம்';

  @override
  String get homeTipSpeak => 'குறிப்பைச் சொல்லவும்';

  @override
  String get homeTipStop => 'சொல்வதை நிறுத்து';

  @override
  String get homeSpeechUnavailable => 'குரல் வசதி இப்போது கிடைக்கவில்லை.';

  @override
  String get homeSpeechError =>
      'குறிப்பைச் சொல்ல முடியவில்லை. மீண்டும் முயற்சிக்கவும்.';

  @override
  String kitchenItemCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count பொருட்கள்',
      one: '1 பொருள்',
      zero: '0 பொருட்கள்',
    );
    return '$_temp0';
  }

  @override
  String get kitchenTabInventory => 'Kitchen';

  @override
  String get kitchenTabExpiry => 'காலாவதி';

  @override
  String get kitchenEmptyTitle => 'உங்கள் Kitchen காலியாக உள்ளது';

  @override
  String get kitchenEmptyMsg =>
      'பொருட்களைச் சேர்க்கவும் அல்லது கீழே உள்ளவற்றைத் தட்டவும்.';

  @override
  String get kitchenAddFirst => 'முதல் பொருளைச் சேர்';

  @override
  String get kitchenSortTitle => 'வரிசைப்படுத்து';

  @override
  String get kitchenSortExpiring => 'முதலில் முடிபவை';

  @override
  String get kitchenSortRecent => 'சமீபத்தில் சேர்த்தவை';

  @override
  String get kitchenSortCategory => 'வகை வாரியாக';

  @override
  String get kitchenSortName => 'பெயர் A - Z';

  @override
  String get kitchenFilterTitle => 'வடிகட்டி & வரிசை';

  @override
  String get kitchenResetFilters => 'வடிகட்டி மீட்டமை';

  @override
  String get kitchenSetDate => 'தேதி அமை';

  @override
  String get kitchenUseFirstList => 'முதலில் பயன்படுத்தும் பட்டியல்';

  @override
  String get priorityExpired => 'காலாவதி';

  @override
  String get priorityCritical => 'அவசரம்';

  @override
  String get priorityHigh => 'முக்கியம்';

  @override
  String get priorityMedium => 'நடுத்தரம்';

  @override
  String get priorityLow => 'சாதாரணம்';

  @override
  String get priorityUnknown => 'தேதி இல்லை';

  @override
  String timeExpiredDaysAgo(int days) {
    return '$days நாட்கள் முன் முடிந்தது';
  }

  @override
  String get timeToday => 'இன்று';

  @override
  String get timeTomorrow => 'நாளை';

  @override
  String timeInDays(int days) {
    return '$days நாட்களில்';
  }

  @override
  String timeDaysLeft(int days) {
    return '$daysநாள்';
  }

  @override
  String get timeNoDate => 'தேதி இல்லை';

  @override
  String get storageAll => 'அனைத்தும்';

  @override
  String get storageFridge => 'ஃபிரிட்ஜ்';

  @override
  String get storageFreezer => 'ஃப்ரீசர்';

  @override
  String get storagePantry => 'சமையலறை';

  @override
  String get catAll => 'அனைத்தும்';

  @override
  String get catVegetables => 'காய்கறிகள்';

  @override
  String get catFruits => 'பழங்கள்';

  @override
  String get catDairy => 'பால் பொருட்கள்';

  @override
  String get catMeat => 'இறைச்சி';

  @override
  String get catGrains => 'தானியங்கள்';

  @override
  String get catOthers => 'மற்றவை';

  @override
  String get unitPcs => 'எண்';

  @override
  String get unitG => 'கி';

  @override
  String get unitKg => 'கிகி';

  @override
  String get unitMl => 'மிலி';

  @override
  String get unitL => 'லி';

  @override
  String get unitCup => 'கப்';

  @override
  String get unitTbsp => 'மே.க';

  @override
  String get unitTsp => 'தே.க';

  @override
  String get unitPack => 'பேக்';

  @override
  String get recipesTitle => 'Rescue';

  @override
  String recipesItemsNeedAttention(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count பொருட்கள் கவனம் தேவை',
      one: '1 பொருள் கவனம் தேவை',
      zero: 'இன்று எதுவும் காலாவதியாகவில்லை',
    );
    return '$_temp0';
  }

  @override
  String get recipesSegmentForYou => 'உங்களுக்காக';

  @override
  String get recipesSegmentSaved => 'சேமித்தவை';

  @override
  String get recipesSearchHint => 'Recipe தேடவும் அல்லது கேட்கவும்';

  @override
  String get recipesUseFirst => 'முதலில் பயன்படுத்து';

  @override
  String get recipesTapToPrioritize => 'முன்னுரிமைக்கு தட்டவும்';

  @override
  String get recipesMissionBadge => 'இன்றைய சிறப்பு Recipe';

  @override
  String get recipesViewRecipe => 'Recipe பார்';

  @override
  String get recipesStartCooking => 'சமையலைத் தொடங்கு';

  @override
  String get recipesTierCookNow => 'இப்போது சமைக்கலாம்';

  @override
  String get recipesTierCookNowSub =>
      'முக்கிய பொருட்கள் அனைத்தும் உங்கள் Kitchen-இல் உள்ளன';

  @override
  String get recipesTierAlmost => 'கிட்டத்தட்ட தயார்';

  @override
  String get recipesTierAlmostSub => '1-2 பொருட்கள் மட்டுமே தேவை';

  @override
  String get recipesTierUsesItems => 'உங்கள் பொருட்களைப் பயன்படுத்தும்';

  @override
  String get recipesTierUsesItemsSub =>
      'உங்கள் Kitchen பொருட்களில் குறைந்தது 1 பயன்படும்';

  @override
  String get recipesTierIdeasLater => 'பின்னர் சமைக்க';

  @override
  String get recipesTierIdeasLaterSub => 'கடை பொருட்கள் தேவை';

  @override
  String get recipesNoMatches => 'பொருந்தும் Recipe இல்லை';

  @override
  String get recipesNoSavedTitle => 'சேமித்த Recipe இல்லை';

  @override
  String get recipesNoSavedMsg =>
      'பிறகு சமைக்க Recipe கார்டில் உள்ள புக்மார்க்கைத் தட்டவும்.';

  @override
  String get detailTabOverview => 'விவரம்';

  @override
  String get detailTabIngredients => 'பொருட்கள்';

  @override
  String get detailTabSteps => 'படிகள்';

  @override
  String get detailAdjustServings => 'பரிமாறல் அளவு';

  @override
  String get detailScalesQuantities => 'பொருட்களின் அளவை மாற்றும்';

  @override
  String get detailLanguageLabel => 'மொழி:';

  @override
  String get detailAddMissing => 'குறைவதைச் சேர்';

  @override
  String get detailCopyList => 'பட்டியல் நகல்';

  @override
  String get detailWatchVideo => 'வீடியோ பார் (YouTube)';

  @override
  String cookingStepOf(int current, int total) {
    return 'படி $current / $total';
  }

  @override
  String get cookingCommand => 'கட்டளை';

  @override
  String get cookingAskChef => 'Chef-இடம் கேள்';

  @override
  String get cookingPause => 'நிறுத்து';

  @override
  String get cookingResume => 'தொடரு';

  @override
  String get cookingFinish => 'முடி';

  @override
  String get cookingCompletedTitle => 'சமையல் முடிந்தது!';

  @override
  String get cookingCompletedSub => 'இன்று உணவைக் காப்பாற்றியதற்கு நன்றி.';

  @override
  String get cookingBackToKitchen => 'Kitchen-க்குத் திரும்பு';

  @override
  String get cookingVoiceMissing =>
      'இந்த மொழிக்கான குரல் தொகுப்பு நிறுவப்படவில்லை.';

  @override
  String get cookingOpenSettings => 'அமைப்புகளைத் திற';

  @override
  String get profileTitle => 'சுயவிவரம்';

  @override
  String get profileAppLanguage => 'ஆப் மொழி';

  @override
  String get profileVoiceLanguages => 'குரல் & மொழிகள்';

  @override
  String get profileFoodPrefs => 'உணவு விருப்பங்கள்';

  @override
  String get profileNotifications => 'அறிவிப்புகள்';

  @override
  String get profileAppearance => 'தோற்றம்';

  @override
  String get profileDataStorage => 'தரவு & சேமிப்பு';

  @override
  String get profileAbout => 'பற்றி';
}
