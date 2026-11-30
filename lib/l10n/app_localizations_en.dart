// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appName => 'RescueRecipe';

  @override
  String get appTagline => 'Speak. Rescue. Cook.';

  @override
  String get expiryDisclaimer =>
      'Expiry labels are approximate, check before use.';

  @override
  String get navHome => 'Home';

  @override
  String get navKitchen => 'Kitchen';

  @override
  String get navKitchenFull => 'My Kitchen';

  @override
  String get navRecipes => 'Recipes';

  @override
  String get navInsights => 'Insights';

  @override
  String get navProfile => 'Profile';

  @override
  String get commonSkip => 'Skip';

  @override
  String get commonBack => 'Back';

  @override
  String get commonNext => 'Next';

  @override
  String get commonGetStarted => 'Get started';

  @override
  String get commonCancel => 'Cancel';

  @override
  String get commonSave => 'Save';

  @override
  String get commonClose => 'Close';

  @override
  String get commonApply => 'Apply';

  @override
  String get commonReset => 'Reset';

  @override
  String get commonRetry => 'Try again';

  @override
  String get commonUndo => 'Undo';

  @override
  String get commonDelete => 'Delete';

  @override
  String get commonEdit => 'Edit';

  @override
  String get commonAllow => 'Allow';

  @override
  String get commonAllowed => 'Allowed';

  @override
  String get commonSeeAll => 'See All';

  @override
  String get commonClearAll => 'Clear all';

  @override
  String get commonClearFilters => 'Clear filters';

  @override
  String get onboardingLangTitle => 'Choose Your Language';

  @override
  String get onboardingLangSubtitle =>
      'Pick the app language. You can change this anytime in Profile.';

  @override
  String get onboardingGuideLangTitle => 'Cooking guide language';

  @override
  String get onboardingVoiceLangTitle => 'Voice input';

  @override
  String get onboardingLangWelcomeEn => 'Welcome';

  @override
  String get onboardingLangWelcomeTa => 'வணக்கம்';

  @override
  String get onboardingLangWelcomeHi => 'नमस्ते';

  @override
  String get onboardingProfileTitle => 'Your Kitchen Profile';

  @override
  String get onboardingProfileSubtitle =>
      'Tailor recipes and portions to your kitchen.';

  @override
  String get onboardingNameHint => 'Your name (optional)';

  @override
  String get onboardingDietTitle => 'Dietary preference';

  @override
  String get onboardingAllergensTitle => 'Allergens';

  @override
  String get onboardingAllergenNote =>
      'May miss hidden allergens, always check labels.';

  @override
  String get onboardingHouseholdTitle => 'Household size';

  @override
  String onboardingHouseholdPeople(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count people',
      one: '1 person',
    );
    return '$_temp0';
  }

  @override
  String get onboardingHowTitle => 'How It Works';

  @override
  String get onboardingHowSubtitle =>
      'Turn ingredients on hand into meals in 3 quick steps.';

  @override
  String get onboardingStep1Title => 'Speak your ingredients';

  @override
  String get onboardingStep1Desc =>
      'Say items naturally with dates like \"tomatoes for 3 days\".';

  @override
  String get onboardingStep2Title => 'Smart rescue ranking';

  @override
  String get onboardingStep2Desc =>
      'Recipes using soon-to-expire food rise to the top first.';

  @override
  String get onboardingStep3Title => 'Cook hands-free';

  @override
  String get onboardingStep3Desc =>
      'Follow spoken steps with timers and exact quantities.';

  @override
  String get onboardingPermTitle => 'Ready to Rescue!';

  @override
  String get onboardingPermSubtitle =>
      'Allow microphone and alerts for hands-free cooking and timely reminders. You can still continue without them.';

  @override
  String get onboardingMicTitle => 'Microphone';

  @override
  String get onboardingMicReason =>
      'Speak ingredients and control cooking hands-free';

  @override
  String get onboardingNotifTitle => 'Expiry Alerts';

  @override
  String get onboardingNotifReason =>
      'Get reminders before food reaches its date';

  @override
  String homeGreeting(String name) {
    return 'Hello, $name';
  }

  @override
  String get homeHeroQuestion => 'What food needs rescuing today?';

  @override
  String get homeSpeakIngredients => 'Tap and speak your ingredients';

  @override
  String get homePulseTotal => 'in your kitchen';

  @override
  String get homePulseExpiring => 'need action today';

  @override
  String get homePulseRecipes => 'you can cook';

  @override
  String get homeActionAdd => 'Add';

  @override
  String get homeActionScan => 'Scan';

  @override
  String get homeActionShoppingList => 'Shopping list';

  @override
  String get homeActionGenerate => 'Generate';

  @override
  String homeAttentionHeadline(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items need attention',
      one: '1 item needs attention',
      zero: 'No items need attention',
    );
    return '$_temp0';
  }

  @override
  String get homeStatusExpired => 'Expired';

  @override
  String get homeStatusToday => 'Today';

  @override
  String get homeStatusWeek => 'This week';

  @override
  String get homeStatusLater => 'Later';

  @override
  String get homeStatusNoDate => 'No date';

  @override
  String get homeQuantityNotSet => 'Quantity not set';

  @override
  String get homeExpiringSoon => 'Expiring soon';

  @override
  String get homeUseNow => 'Use now';

  @override
  String get homeTodaysMission => 'Today\'s rescue mission';

  @override
  String get homeViewRecipe => 'View recipe';

  @override
  String homeMissionDetails(String ingredients, int minutes) {
    return 'Uses $ingredients, $minutes min';
  }

  @override
  String get homeTipTitle => 'Kitchen tip';

  @override
  String get homeNextTip => 'Next tip';

  @override
  String get homeTipDo => 'Do';

  @override
  String get homeTipDont => 'Don\'t';

  @override
  String get homeTipSpeak => 'Read tip aloud';

  @override
  String get homeTipStop => 'Stop reading';

  @override
  String get homeSpeechUnavailable => 'Speech is unavailable right now.';

  @override
  String get homeSpeechError => 'Could not read the tip. Please try again.';

  @override
  String kitchenItemCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items',
      one: '1 item',
      zero: '0 items',
    );
    return '$_temp0';
  }

  @override
  String get kitchenTabInventory => 'Kitchen';

  @override
  String get kitchenTabExpiry => 'Expiry';

  @override
  String get kitchenEmptyTitle => 'Your kitchen is empty';

  @override
  String get kitchenEmptyMsg =>
      'Add ingredients or tap suggestions below to get started.';

  @override
  String get kitchenAddFirst => 'Add first ingredient';

  @override
  String get kitchenSortTitle => 'Sort ingredients';

  @override
  String get kitchenSortExpiring => 'Expiring first';

  @override
  String get kitchenSortRecent => 'Recently added';

  @override
  String get kitchenSortCategory => 'By category';

  @override
  String get kitchenSortName => 'Name A to Z';

  @override
  String get kitchenFilterTitle => 'Filter & Sort';

  @override
  String get kitchenResetFilters => 'Reset filters';

  @override
  String get kitchenSetDate => 'Set date';

  @override
  String get kitchenUseFirstList => 'Use-first list';

  @override
  String get priorityExpired => 'Expired';

  @override
  String get priorityCritical => 'Critical';

  @override
  String get priorityHigh => 'High';

  @override
  String get priorityMedium => 'Medium';

  @override
  String get priorityLow => 'Low';

  @override
  String get priorityUnknown => 'No date';

  @override
  String timeExpiredDaysAgo(int days) {
    return 'Expired ${days}d ago';
  }

  @override
  String get timeToday => 'Today';

  @override
  String get timeTomorrow => 'Tomorrow';

  @override
  String timeInDays(int days) {
    return 'In $days days';
  }

  @override
  String timeDaysLeft(int days) {
    return '${days}d left';
  }

  @override
  String get timeNoDate => 'No date';

  @override
  String get storageAll => 'All';

  @override
  String get storageFridge => 'Fridge';

  @override
  String get storageFreezer => 'Freezer';

  @override
  String get storagePantry => 'Pantry';

  @override
  String get catAll => 'All';

  @override
  String get catVegetables => 'Vegetables';

  @override
  String get catFruits => 'Fruits';

  @override
  String get catDairy => 'Dairy';

  @override
  String get catMeat => 'Meat';

  @override
  String get catGrains => 'Grains';

  @override
  String get catOthers => 'Others';

  @override
  String get unitPcs => 'pcs';

  @override
  String get unitG => 'g';

  @override
  String get unitKg => 'kg';

  @override
  String get unitMl => 'ml';

  @override
  String get unitL => 'l';

  @override
  String get unitCup => 'cup';

  @override
  String get unitTbsp => 'tbsp';

  @override
  String get unitTsp => 'tsp';

  @override
  String get unitPack => 'pack';

  @override
  String get recipesTitle => 'Rescue';

  @override
  String recipesItemsNeedAttention(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items need attention',
      one: '1 item needs attention',
      zero: 'Nothing expires today',
    );
    return '$_temp0';
  }

  @override
  String get recipesSegmentForYou => 'For you';

  @override
  String get recipesSegmentSaved => 'Saved';

  @override
  String get recipesSearchHint => 'Search or ask for a recipe';

  @override
  String get recipesUseFirst => 'Use first';

  @override
  String get recipesTapToPrioritize => 'Tap to prioritize';

  @override
  String get recipesMissionBadge => 'Today\'s Rescue Mission';

  @override
  String get recipesViewRecipe => 'View Recipe';

  @override
  String get recipesStartCooking => 'Start cooking';

  @override
  String get recipesTierCookNow => 'Cook now';

  @override
  String get recipesTierCookNowSub =>
      'All main ingredients available in your kitchen';

  @override
  String get recipesTierAlmost => 'Almost there';

  @override
  String get recipesTierAlmostSub => 'Only 1-2 ingredients missing';

  @override
  String get recipesTierUsesItems => 'Uses your items';

  @override
  String get recipesTierUsesItemsSub =>
      'Uses at least 1 ingredient from your kitchen';

  @override
  String get recipesTierIdeasLater => 'Ideas for later';

  @override
  String get recipesTierIdeasLaterSub => 'Needs grocery shopping';

  @override
  String get recipesNoMatches => 'No recipes match';

  @override
  String get recipesNoSavedTitle => 'No saved recipes yet';

  @override
  String get recipesNoSavedMsg =>
      'Tap the bookmark icon on any recipe card to save it for offline cooking.';

  @override
  String get detailTabOverview => 'Overview';

  @override
  String get detailTabIngredients => 'Ingredients';

  @override
  String get detailTabSteps => 'Steps';

  @override
  String get detailAdjustServings => 'Adjust Servings';

  @override
  String get detailScalesQuantities => 'Scales all ingredient quantities';

  @override
  String get detailLanguageLabel => 'Language:';

  @override
  String get detailAddMissing => 'Add missing';

  @override
  String get detailCopyList => 'Copy list';

  @override
  String get detailWatchVideo => 'Watch video (Opens YouTube)';

  @override
  String cookingStepOf(int current, int total) {
    return 'Step $current of $total';
  }

  @override
  String get cookingCommand => 'Command';

  @override
  String get cookingAskChef => 'Ask Chef';

  @override
  String get cookingPause => 'Pause';

  @override
  String get cookingResume => 'Resume';

  @override
  String get cookingFinish => 'Finish';

  @override
  String get cookingCompletedTitle => 'Recipe Completed!';

  @override
  String get cookingCompletedSub => 'Great job rescuing food today.';

  @override
  String get cookingBackToKitchen => 'Back to Kitchen';

  @override
  String get cookingVoiceMissing =>
      'Voice pack for this language is not installed.';

  @override
  String get cookingOpenSettings => 'Open Settings';

  @override
  String get profileTitle => 'Profile';

  @override
  String get profileAppLanguage => 'App Language';

  @override
  String get profileVoiceLanguages => 'Voice & Languages';

  @override
  String get profileFoodPrefs => 'Food Preferences';

  @override
  String get profileNotifications => 'Notifications';

  @override
  String get profileAppearance => 'Appearance';

  @override
  String get profileDataStorage => 'Data & Storage';

  @override
  String get profileAbout => 'About';
}
