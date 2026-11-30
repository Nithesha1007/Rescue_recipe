// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Hindi (`hi`).
class AppLocalizationsHi extends AppLocalizations {
  AppLocalizationsHi([String locale = 'hi']) : super(locale);

  @override
  String get appName => 'RescueRecipe';

  @override
  String get appTagline => 'बोलें। पकाएं। खाना बचाएं।';

  @override
  String get expiryDisclaimer =>
      'एक्सपायरी लेबल अनुमानित हैं, इस्तेमाल से पहले जांचें।';

  @override
  String get navHome => 'होम';

  @override
  String get navKitchen => 'Kitchen';

  @override
  String get navKitchenFull => 'मेरा Kitchen';

  @override
  String get navRecipes => 'Recipe';

  @override
  String get navInsights => 'आंकड़े';

  @override
  String get navProfile => 'प्रोफ़ाइल';

  @override
  String get commonSkip => 'छोड़ें';

  @override
  String get commonBack => 'पीछे';

  @override
  String get commonNext => 'आगे';

  @override
  String get commonGetStarted => 'शुरू करें';

  @override
  String get commonCancel => 'रद्द करें';

  @override
  String get commonSave => 'सहेजें';

  @override
  String get commonClose => 'बंद करें';

  @override
  String get commonApply => 'लागू करें';

  @override
  String get commonReset => 'रीसेट';

  @override
  String get commonRetry => 'फिर कोशिश करें';

  @override
  String get commonUndo => 'वापस लें';

  @override
  String get commonDelete => 'हटाएं';

  @override
  String get commonEdit => 'बदलें';

  @override
  String get commonAllow => 'अनुमति दें';

  @override
  String get commonAllowed => 'अनुमति मिली';

  @override
  String get commonSeeAll => 'सभी देखें';

  @override
  String get commonClearAll => 'सब हटाएं';

  @override
  String get commonClearFilters => 'फ़िल्टर हटाएं';

  @override
  String get onboardingLangTitle => 'अपनी भाषा चुनें';

  @override
  String get onboardingLangSubtitle =>
      'ऐप की भाषा चुनें। आप इसे प्रोफ़ाइल में कभी भी बदल सकते हैं।';

  @override
  String get onboardingGuideLangTitle => 'कुकिंग गाइड भाषा';

  @override
  String get onboardingVoiceLangTitle => 'वॉइस इनपुट';

  @override
  String get onboardingLangWelcomeEn => 'Welcome';

  @override
  String get onboardingLangWelcomeTa => 'வணக்கம்';

  @override
  String get onboardingLangWelcomeHi => 'नमस्ते';

  @override
  String get onboardingProfileTitle => 'आपका Kitchen प्रोफ़ाइल';

  @override
  String get onboardingProfileSubtitle =>
      'अपनी पसंद के अनुसार Recipe और मात्रा सेट करें।';

  @override
  String get onboardingNameHint => 'आपका नाम (वैकल्पिक)';

  @override
  String get onboardingDietTitle => 'आहार पसंद';

  @override
  String get onboardingAllergensTitle => 'एलर्जी';

  @override
  String get onboardingAllergenNote =>
      'छिपी एलर्जी छूट सकती है, हमेशा लेबल जांचें।';

  @override
  String get onboardingHouseholdTitle => 'परिवार के सदस्य';

  @override
  String onboardingHouseholdPeople(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count लोग',
      one: '1 व्यक्ति',
    );
    return '$_temp0';
  }

  @override
  String get onboardingHowTitle => 'यह कैसे काम करता है';

  @override
  String get onboardingHowSubtitle =>
      'घर की सामग्री से 3 आसान चरणों में खाना बनाएं।';

  @override
  String get onboardingStep1Title => 'सामग्री बोलकर बताएं';

  @override
  String get onboardingStep1Desc =>
      '\"टमाटर 3 दिन\" जैसे सामान्य शब्दों में बोलें।';

  @override
  String get onboardingStep2Title => 'स्मार्ट रैंकिंग';

  @override
  String get onboardingStep2Desc =>
      'जल्द खत्म होने वाली सामग्री की Recipe सबसे ऊपर दिखेंगी।';

  @override
  String get onboardingStep3Title => 'हैंड्स-फ़्री कुकिंग';

  @override
  String get onboardingStep3Desc => 'आवाज़ और टाइमर के साथ आसानी से पकाएं।';

  @override
  String get onboardingPermTitle => 'पकाने के लिए तैयार!';

  @override
  String get onboardingPermSubtitle =>
      'आवाज़ और रिमाइंडर के लिए अनुमति दें। आप बिना अनुमति के भी आगे बढ़ सकते हैं।';

  @override
  String get onboardingMicTitle => 'माइक्रोफ़ोन';

  @override
  String get onboardingMicReason => 'सामग्री बोलने और वॉइस कुकिंग के लिए';

  @override
  String get onboardingNotifTitle => 'एक्सपायरी अलर्ट';

  @override
  String get onboardingNotifReason => 'तारीख से पहले रिमाइंडर पाने के लिए';

  @override
  String homeGreeting(String name) {
    return 'नमस्ते, $name';
  }

  @override
  String get homeHeroQuestion => 'आज कौन-सा खाना बचाना है?';

  @override
  String get homeSpeakIngredients => 'टैप करें और सामग्री बोलें';

  @override
  String get homePulseTotal => 'आपके Kitchen में';

  @override
  String get homePulseExpiring => 'आज ध्यान दें';

  @override
  String get homePulseRecipes => 'बना सकते हैं';

  @override
  String get homeActionAdd => 'जोड़ें';

  @override
  String get homeActionScan => 'स्कैन';

  @override
  String get homeActionShoppingList => 'खरीदारी सूची';

  @override
  String get homeActionGenerate => 'बनाएं';

  @override
  String homeAttentionHeadline(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count चीज़ों पर ध्यान दें',
      one: '1 चीज़ पर ध्यान दें',
      zero: 'किसी चीज़ पर ध्यान देने की ज़रूरत नहीं',
    );
    return '$_temp0';
  }

  @override
  String get homeStatusExpired => 'एक्सपायर';

  @override
  String get homeStatusToday => 'आज';

  @override
  String get homeStatusWeek => 'इस हफ्ते';

  @override
  String get homeStatusLater => 'बाद में';

  @override
  String get homeStatusNoDate => 'तारीख नहीं';

  @override
  String get homeQuantityNotSet => 'मात्रा तय नहीं';

  @override
  String get homeExpiringSoon => 'जल्द खत्म होने वाले';

  @override
  String get homeUseNow => 'अभी उपयोग करें';

  @override
  String get homeTodaysMission => 'आज का खास मिशन';

  @override
  String get homeViewRecipe => 'Recipe देखें';

  @override
  String homeMissionDetails(String ingredients, int minutes) {
    return '$ingredients का उपयोग • $minutes मिनट';
  }

  @override
  String get homeTipTitle => 'किचन टिप';

  @override
  String get homeNextTip => 'अगला टिप';

  @override
  String get homeTipDo => 'करें';

  @override
  String get homeTipDont => 'न करें';

  @override
  String get homeTipSpeak => 'टिप सुनें';

  @override
  String get homeTipStop => 'सुनना रोकें';

  @override
  String get homeSpeechUnavailable => 'आवाज़ की सुविधा अभी उपलब्ध नहीं है।';

  @override
  String get homeSpeechError => 'टिप नहीं पढ़ी जा सकी। फिर कोशिश करें।';

  @override
  String kitchenItemCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count चीज़ें',
      one: '1 चीज़',
      zero: '0 चीज़ें',
    );
    return '$_temp0';
  }

  @override
  String get kitchenTabInventory => 'Kitchen';

  @override
  String get kitchenTabExpiry => 'तारीख';

  @override
  String get kitchenEmptyTitle => 'आपका Kitchen खाली है';

  @override
  String get kitchenEmptyMsg =>
      'शुरू करने के लिए सामग्री जोड़ें या नीचे टैप करें।';

  @override
  String get kitchenAddFirst => 'पहली सामग्री जोड़ें';

  @override
  String get kitchenSortTitle => 'क्रम से लगाएं';

  @override
  String get kitchenSortExpiring => 'पहले खत्म होने वाले';

  @override
  String get kitchenSortRecent => 'हाल में जोड़े गए';

  @override
  String get kitchenSortCategory => 'श्रेणी के अनुसार';

  @override
  String get kitchenSortName => 'नाम A से Z';

  @override
  String get kitchenFilterTitle => 'फ़िल्टर और क्रम';

  @override
  String get kitchenResetFilters => 'फ़िल्टर रीसेट करें';

  @override
  String get kitchenSetDate => 'तारीख चुनें';

  @override
  String get kitchenUseFirstList => 'पहले उपयोग सूची';

  @override
  String get priorityExpired => 'एक्सपायर';

  @override
  String get priorityCritical => 'तुरंत';

  @override
  String get priorityHigh => 'उच्च';

  @override
  String get priorityMedium => 'मध्यम';

  @override
  String get priorityLow => 'कम';

  @override
  String get priorityUnknown => 'तारीख नहीं';

  @override
  String timeExpiredDaysAgo(int days) {
    return '$days दिन पहले खत्म';
  }

  @override
  String get timeToday => 'आज';

  @override
  String get timeTomorrow => 'कल';

  @override
  String timeInDays(int days) {
    return '$days दिन में';
  }

  @override
  String timeDaysLeft(int days) {
    return '$days दिन';
  }

  @override
  String get timeNoDate => 'तारीख नहीं';

  @override
  String get storageAll => 'सभी';

  @override
  String get storageFridge => 'फ्रिज';

  @override
  String get storageFreezer => 'फ्रीज़र';

  @override
  String get storagePantry => 'पैंट्री';

  @override
  String get catAll => 'सभी';

  @override
  String get catVegetables => 'सब्ज़ियां';

  @override
  String get catFruits => 'फल';

  @override
  String get catDairy => 'डेयरी';

  @override
  String get catMeat => 'मांस';

  @override
  String get catGrains => 'अनाज';

  @override
  String get catOthers => 'अन्य';

  @override
  String get unitPcs => 'नग';

  @override
  String get unitG => 'ग्रा';

  @override
  String get unitKg => 'किग्रा';

  @override
  String get unitMl => 'मिली';

  @override
  String get unitL => 'ली';

  @override
  String get unitCup => 'कप';

  @override
  String get unitTbsp => 'ब.च';

  @override
  String get unitTsp => 'छो.च';

  @override
  String get unitPack => 'पैक';

  @override
  String get recipesTitle => 'Rescue';

  @override
  String recipesItemsNeedAttention(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count चीज़ों पर ध्यान दें',
      one: '1 चीज़ पर ध्यान दें',
      zero: 'आज कुछ भी समाप्त नहीं हो रहा',
    );
    return '$_temp0';
  }

  @override
  String get recipesSegmentForYou => 'आपके लिए';

  @override
  String get recipesSegmentSaved => 'सहेजे गए';

  @override
  String get recipesSearchHint => 'Recipe खोजें या पूछें';

  @override
  String get recipesUseFirst => 'पहले उपयोग करें';

  @override
  String get recipesTapToPrioritize => 'प्राथमिकता के लिए टैप करें';

  @override
  String get recipesMissionBadge => 'आज का Rescue मिशन';

  @override
  String get recipesViewRecipe => 'Recipe देखें';

  @override
  String get recipesStartCooking => 'पकाना शुरू करें';

  @override
  String get recipesTierCookNow => 'अभी पकाएं';

  @override
  String get recipesTierCookNowSub =>
      'मुख्य सामग्री आपके Kitchen में उपलब्ध है';

  @override
  String get recipesTierAlmost => 'लगभग तैयार';

  @override
  String get recipesTierAlmostSub => 'सिर्फ 1-2 सामग्री कम है';

  @override
  String get recipesTierUsesItems => 'आपकी सामग्री से';

  @override
  String get recipesTierUsesItemsSub =>
      'आपके Kitchen की कम से कम 1 चीज़ उपयोग होती है';

  @override
  String get recipesTierIdeasLater => 'बाद के लिए';

  @override
  String get recipesTierIdeasLaterSub => 'खरीदारी की ज़रूरत है';

  @override
  String get recipesNoMatches => 'कोई Recipe नहीं मिली';

  @override
  String get recipesNoSavedTitle => 'कोई सहेजी गई Recipe नहीं';

  @override
  String get recipesNoSavedMsg =>
      'ऑफ़लाइन पकाने के लिए किसी भी Recipe पर बुकमार्क दबाएं।';

  @override
  String get detailTabOverview => 'सारांश';

  @override
  String get detailTabIngredients => 'सामग्री';

  @override
  String get detailTabSteps => 'चरण';

  @override
  String get detailAdjustServings => 'सर्विंग्स बदलें';

  @override
  String get detailScalesQuantities => 'सभी मात्राएं अपने आप बदलती हैं';

  @override
  String get detailLanguageLabel => 'भाषा:';

  @override
  String get detailAddMissing => 'कमी जोड़ें';

  @override
  String get detailCopyList => 'सूची कॉपी';

  @override
  String get detailWatchVideo => 'वीडियो देखें (YouTube)';

  @override
  String cookingStepOf(int current, int total) {
    return 'चरण $current / $total';
  }

  @override
  String get cookingCommand => 'कमांड';

  @override
  String get cookingAskChef => 'Chef से पूछें';

  @override
  String get cookingPause => 'रुकें';

  @override
  String get cookingResume => 'जारी रखें';

  @override
  String get cookingFinish => 'समाप्त';

  @override
  String get cookingCompletedTitle => 'Recipe पूरी हुई!';

  @override
  String get cookingCompletedSub => 'आज खाना बचाने के लिए शाबाश।';

  @override
  String get cookingBackToKitchen => 'Kitchen में लौटें';

  @override
  String get cookingVoiceMissing => 'इस भाषा का वॉइस पैक इंस्टॉल नहीं है।';

  @override
  String get cookingOpenSettings => 'सेटिंग्स खोलें';

  @override
  String get profileTitle => 'प्रोफ़ाइल';

  @override
  String get profileAppLanguage => 'ऐप की भाषा';

  @override
  String get profileVoiceLanguages => 'वॉइस और भाषाएं';

  @override
  String get profileFoodPrefs => 'भोजन पसंद';

  @override
  String get profileNotifications => 'सूचनाएं';

  @override
  String get profileAppearance => 'दिखावट';

  @override
  String get profileDataStorage => 'डेटा और स्टोरेज';

  @override
  String get profileAbout => 'जानकारी';
}
