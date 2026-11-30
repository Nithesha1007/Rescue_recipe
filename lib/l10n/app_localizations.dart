import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_hi.dart';
import 'app_localizations_ta.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
      : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
    delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('hi'),
    Locale('ta')
  ];

  /// No description provided for @appName.
  ///
  /// In en, this message translates to:
  /// **'RescueRecipe'**
  String get appName;

  /// No description provided for @appTagline.
  ///
  /// In en, this message translates to:
  /// **'Speak. Rescue. Cook.'**
  String get appTagline;

  /// No description provided for @expiryDisclaimer.
  ///
  /// In en, this message translates to:
  /// **'Expiry labels are approximate, check before use.'**
  String get expiryDisclaimer;

  /// No description provided for @navHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get navHome;

  /// No description provided for @navKitchen.
  ///
  /// In en, this message translates to:
  /// **'Kitchen'**
  String get navKitchen;

  /// No description provided for @navKitchenFull.
  ///
  /// In en, this message translates to:
  /// **'My Kitchen'**
  String get navKitchenFull;

  /// No description provided for @navRecipes.
  ///
  /// In en, this message translates to:
  /// **'Recipes'**
  String get navRecipes;

  /// No description provided for @navInsights.
  ///
  /// In en, this message translates to:
  /// **'Insights'**
  String get navInsights;

  /// No description provided for @navProfile.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get navProfile;

  /// No description provided for @commonSkip.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get commonSkip;

  /// No description provided for @commonBack.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get commonBack;

  /// No description provided for @commonNext.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get commonNext;

  /// No description provided for @commonGetStarted.
  ///
  /// In en, this message translates to:
  /// **'Get started'**
  String get commonGetStarted;

  /// No description provided for @commonCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get commonCancel;

  /// No description provided for @commonSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get commonSave;

  /// No description provided for @commonClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get commonClose;

  /// No description provided for @commonApply.
  ///
  /// In en, this message translates to:
  /// **'Apply'**
  String get commonApply;

  /// No description provided for @commonReset.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get commonReset;

  /// No description provided for @commonRetry.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get commonRetry;

  /// No description provided for @commonUndo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get commonUndo;

  /// No description provided for @commonDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get commonDelete;

  /// No description provided for @commonEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get commonEdit;

  /// No description provided for @commonAllow.
  ///
  /// In en, this message translates to:
  /// **'Allow'**
  String get commonAllow;

  /// No description provided for @commonAllowed.
  ///
  /// In en, this message translates to:
  /// **'Allowed'**
  String get commonAllowed;

  /// No description provided for @commonSeeAll.
  ///
  /// In en, this message translates to:
  /// **'See All'**
  String get commonSeeAll;

  /// No description provided for @commonClearAll.
  ///
  /// In en, this message translates to:
  /// **'Clear all'**
  String get commonClearAll;

  /// No description provided for @commonClearFilters.
  ///
  /// In en, this message translates to:
  /// **'Clear filters'**
  String get commonClearFilters;

  /// No description provided for @onboardingLangTitle.
  ///
  /// In en, this message translates to:
  /// **'Choose Your Language'**
  String get onboardingLangTitle;

  /// No description provided for @onboardingLangSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Pick the app language. You can change this anytime in Profile.'**
  String get onboardingLangSubtitle;

  /// No description provided for @onboardingGuideLangTitle.
  ///
  /// In en, this message translates to:
  /// **'Cooking guide language'**
  String get onboardingGuideLangTitle;

  /// No description provided for @onboardingVoiceLangTitle.
  ///
  /// In en, this message translates to:
  /// **'Voice input'**
  String get onboardingVoiceLangTitle;

  /// No description provided for @onboardingLangWelcomeEn.
  ///
  /// In en, this message translates to:
  /// **'Welcome'**
  String get onboardingLangWelcomeEn;

  /// No description provided for @onboardingLangWelcomeTa.
  ///
  /// In en, this message translates to:
  /// **'வணக்கம்'**
  String get onboardingLangWelcomeTa;

  /// No description provided for @onboardingLangWelcomeHi.
  ///
  /// In en, this message translates to:
  /// **'नमस्ते'**
  String get onboardingLangWelcomeHi;

  /// No description provided for @onboardingProfileTitle.
  ///
  /// In en, this message translates to:
  /// **'Your Kitchen Profile'**
  String get onboardingProfileTitle;

  /// No description provided for @onboardingProfileSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Tailor recipes and portions to your kitchen.'**
  String get onboardingProfileSubtitle;

  /// No description provided for @onboardingNameHint.
  ///
  /// In en, this message translates to:
  /// **'Your name (optional)'**
  String get onboardingNameHint;

  /// No description provided for @onboardingDietTitle.
  ///
  /// In en, this message translates to:
  /// **'Dietary preference'**
  String get onboardingDietTitle;

  /// No description provided for @onboardingAllergensTitle.
  ///
  /// In en, this message translates to:
  /// **'Allergens'**
  String get onboardingAllergensTitle;

  /// No description provided for @onboardingAllergenNote.
  ///
  /// In en, this message translates to:
  /// **'May miss hidden allergens, always check labels.'**
  String get onboardingAllergenNote;

  /// No description provided for @onboardingHouseholdTitle.
  ///
  /// In en, this message translates to:
  /// **'Household size'**
  String get onboardingHouseholdTitle;

  /// No description provided for @onboardingHouseholdPeople.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 person} other{{count} people}}'**
  String onboardingHouseholdPeople(int count);

  /// No description provided for @onboardingHowTitle.
  ///
  /// In en, this message translates to:
  /// **'How It Works'**
  String get onboardingHowTitle;

  /// No description provided for @onboardingHowSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Turn ingredients on hand into meals in 3 quick steps.'**
  String get onboardingHowSubtitle;

  /// No description provided for @onboardingStep1Title.
  ///
  /// In en, this message translates to:
  /// **'Speak your ingredients'**
  String get onboardingStep1Title;

  /// No description provided for @onboardingStep1Desc.
  ///
  /// In en, this message translates to:
  /// **'Say items naturally with dates like \"tomatoes for 3 days\".'**
  String get onboardingStep1Desc;

  /// No description provided for @onboardingStep2Title.
  ///
  /// In en, this message translates to:
  /// **'Smart rescue ranking'**
  String get onboardingStep2Title;

  /// No description provided for @onboardingStep2Desc.
  ///
  /// In en, this message translates to:
  /// **'Recipes using soon-to-expire food rise to the top first.'**
  String get onboardingStep2Desc;

  /// No description provided for @onboardingStep3Title.
  ///
  /// In en, this message translates to:
  /// **'Cook hands-free'**
  String get onboardingStep3Title;

  /// No description provided for @onboardingStep3Desc.
  ///
  /// In en, this message translates to:
  /// **'Follow spoken steps with timers and exact quantities.'**
  String get onboardingStep3Desc;

  /// No description provided for @onboardingPermTitle.
  ///
  /// In en, this message translates to:
  /// **'Ready to Rescue!'**
  String get onboardingPermTitle;

  /// No description provided for @onboardingPermSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Allow microphone and alerts for hands-free cooking and timely reminders. You can still continue without them.'**
  String get onboardingPermSubtitle;

  /// No description provided for @onboardingMicTitle.
  ///
  /// In en, this message translates to:
  /// **'Microphone'**
  String get onboardingMicTitle;

  /// No description provided for @onboardingMicReason.
  ///
  /// In en, this message translates to:
  /// **'Speak ingredients and control cooking hands-free'**
  String get onboardingMicReason;

  /// No description provided for @onboardingNotifTitle.
  ///
  /// In en, this message translates to:
  /// **'Expiry Alerts'**
  String get onboardingNotifTitle;

  /// No description provided for @onboardingNotifReason.
  ///
  /// In en, this message translates to:
  /// **'Get reminders before food reaches its date'**
  String get onboardingNotifReason;

  /// No description provided for @homeGreeting.
  ///
  /// In en, this message translates to:
  /// **'Hello, {name}'**
  String homeGreeting(String name);

  /// No description provided for @homeHeroQuestion.
  ///
  /// In en, this message translates to:
  /// **'What food needs rescuing today?'**
  String get homeHeroQuestion;

  /// No description provided for @homeSpeakIngredients.
  ///
  /// In en, this message translates to:
  /// **'Tap and speak your ingredients'**
  String get homeSpeakIngredients;

  /// No description provided for @homePulseTotal.
  ///
  /// In en, this message translates to:
  /// **'in your kitchen'**
  String get homePulseTotal;

  /// No description provided for @homePulseExpiring.
  ///
  /// In en, this message translates to:
  /// **'need action today'**
  String get homePulseExpiring;

  /// No description provided for @homePulseRecipes.
  ///
  /// In en, this message translates to:
  /// **'you can cook'**
  String get homePulseRecipes;

  /// No description provided for @homeActionAdd.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get homeActionAdd;

  /// No description provided for @homeActionScan.
  ///
  /// In en, this message translates to:
  /// **'Scan'**
  String get homeActionScan;

  /// No description provided for @homeActionShoppingList.
  ///
  /// In en, this message translates to:
  /// **'Shopping list'**
  String get homeActionShoppingList;

  /// No description provided for @homeActionGenerate.
  ///
  /// In en, this message translates to:
  /// **'Generate'**
  String get homeActionGenerate;

  /// No description provided for @homeAttentionHeadline.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No items need attention} =1{1 item needs attention} other{{count} items need attention}}'**
  String homeAttentionHeadline(int count);

  /// No description provided for @homeStatusExpired.
  ///
  /// In en, this message translates to:
  /// **'Expired'**
  String get homeStatusExpired;

  /// No description provided for @homeStatusToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get homeStatusToday;

  /// No description provided for @homeStatusWeek.
  ///
  /// In en, this message translates to:
  /// **'This week'**
  String get homeStatusWeek;

  /// No description provided for @homeStatusLater.
  ///
  /// In en, this message translates to:
  /// **'Later'**
  String get homeStatusLater;

  /// No description provided for @homeStatusNoDate.
  ///
  /// In en, this message translates to:
  /// **'No date'**
  String get homeStatusNoDate;

  /// No description provided for @homeQuantityNotSet.
  ///
  /// In en, this message translates to:
  /// **'Quantity not set'**
  String get homeQuantityNotSet;

  /// No description provided for @homeExpiringSoon.
  ///
  /// In en, this message translates to:
  /// **'Expiring soon'**
  String get homeExpiringSoon;

  /// No description provided for @homeUseNow.
  ///
  /// In en, this message translates to:
  /// **'Use now'**
  String get homeUseNow;

  /// No description provided for @homeTodaysMission.
  ///
  /// In en, this message translates to:
  /// **'Today\'s rescue mission'**
  String get homeTodaysMission;

  /// No description provided for @homeViewRecipe.
  ///
  /// In en, this message translates to:
  /// **'View recipe'**
  String get homeViewRecipe;

  /// No description provided for @homeMissionDetails.
  ///
  /// In en, this message translates to:
  /// **'Uses {ingredients}, {minutes} min'**
  String homeMissionDetails(String ingredients, int minutes);

  /// No description provided for @homeTipTitle.
  ///
  /// In en, this message translates to:
  /// **'Kitchen tip'**
  String get homeTipTitle;

  /// No description provided for @homeNextTip.
  ///
  /// In en, this message translates to:
  /// **'Next tip'**
  String get homeNextTip;

  /// No description provided for @homeTipDo.
  ///
  /// In en, this message translates to:
  /// **'Do'**
  String get homeTipDo;

  /// No description provided for @homeTipDont.
  ///
  /// In en, this message translates to:
  /// **'Don\'t'**
  String get homeTipDont;

  /// No description provided for @homeTipSpeak.
  ///
  /// In en, this message translates to:
  /// **'Read tip aloud'**
  String get homeTipSpeak;

  /// No description provided for @homeTipStop.
  ///
  /// In en, this message translates to:
  /// **'Stop reading'**
  String get homeTipStop;

  /// No description provided for @homeSpeechUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Speech is unavailable right now.'**
  String get homeSpeechUnavailable;

  /// No description provided for @homeSpeechError.
  ///
  /// In en, this message translates to:
  /// **'Could not read the tip. Please try again.'**
  String get homeSpeechError;

  /// No description provided for @kitchenItemCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{0 items} =1{1 item} other{{count} items}}'**
  String kitchenItemCount(int count);

  /// No description provided for @kitchenTabInventory.
  ///
  /// In en, this message translates to:
  /// **'Kitchen'**
  String get kitchenTabInventory;

  /// No description provided for @kitchenTabExpiry.
  ///
  /// In en, this message translates to:
  /// **'Expiry'**
  String get kitchenTabExpiry;

  /// No description provided for @kitchenEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Your kitchen is empty'**
  String get kitchenEmptyTitle;

  /// No description provided for @kitchenEmptyMsg.
  ///
  /// In en, this message translates to:
  /// **'Add ingredients or tap suggestions below to get started.'**
  String get kitchenEmptyMsg;

  /// No description provided for @kitchenAddFirst.
  ///
  /// In en, this message translates to:
  /// **'Add first ingredient'**
  String get kitchenAddFirst;

  /// No description provided for @kitchenSortTitle.
  ///
  /// In en, this message translates to:
  /// **'Sort ingredients'**
  String get kitchenSortTitle;

  /// No description provided for @kitchenSortExpiring.
  ///
  /// In en, this message translates to:
  /// **'Expiring first'**
  String get kitchenSortExpiring;

  /// No description provided for @kitchenSortRecent.
  ///
  /// In en, this message translates to:
  /// **'Recently added'**
  String get kitchenSortRecent;

  /// No description provided for @kitchenSortCategory.
  ///
  /// In en, this message translates to:
  /// **'By category'**
  String get kitchenSortCategory;

  /// No description provided for @kitchenSortName.
  ///
  /// In en, this message translates to:
  /// **'Name A to Z'**
  String get kitchenSortName;

  /// No description provided for @kitchenFilterTitle.
  ///
  /// In en, this message translates to:
  /// **'Filter & Sort'**
  String get kitchenFilterTitle;

  /// No description provided for @kitchenResetFilters.
  ///
  /// In en, this message translates to:
  /// **'Reset filters'**
  String get kitchenResetFilters;

  /// No description provided for @kitchenSetDate.
  ///
  /// In en, this message translates to:
  /// **'Set date'**
  String get kitchenSetDate;

  /// No description provided for @kitchenUseFirstList.
  ///
  /// In en, this message translates to:
  /// **'Use-first list'**
  String get kitchenUseFirstList;

  /// No description provided for @priorityExpired.
  ///
  /// In en, this message translates to:
  /// **'Expired'**
  String get priorityExpired;

  /// No description provided for @priorityCritical.
  ///
  /// In en, this message translates to:
  /// **'Critical'**
  String get priorityCritical;

  /// No description provided for @priorityHigh.
  ///
  /// In en, this message translates to:
  /// **'High'**
  String get priorityHigh;

  /// No description provided for @priorityMedium.
  ///
  /// In en, this message translates to:
  /// **'Medium'**
  String get priorityMedium;

  /// No description provided for @priorityLow.
  ///
  /// In en, this message translates to:
  /// **'Low'**
  String get priorityLow;

  /// No description provided for @priorityUnknown.
  ///
  /// In en, this message translates to:
  /// **'No date'**
  String get priorityUnknown;

  /// No description provided for @timeExpiredDaysAgo.
  ///
  /// In en, this message translates to:
  /// **'Expired {days}d ago'**
  String timeExpiredDaysAgo(int days);

  /// No description provided for @timeToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get timeToday;

  /// No description provided for @timeTomorrow.
  ///
  /// In en, this message translates to:
  /// **'Tomorrow'**
  String get timeTomorrow;

  /// No description provided for @timeInDays.
  ///
  /// In en, this message translates to:
  /// **'In {days} days'**
  String timeInDays(int days);

  /// No description provided for @timeDaysLeft.
  ///
  /// In en, this message translates to:
  /// **'{days}d left'**
  String timeDaysLeft(int days);

  /// No description provided for @timeNoDate.
  ///
  /// In en, this message translates to:
  /// **'No date'**
  String get timeNoDate;

  /// No description provided for @storageAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get storageAll;

  /// No description provided for @storageFridge.
  ///
  /// In en, this message translates to:
  /// **'Fridge'**
  String get storageFridge;

  /// No description provided for @storageFreezer.
  ///
  /// In en, this message translates to:
  /// **'Freezer'**
  String get storageFreezer;

  /// No description provided for @storagePantry.
  ///
  /// In en, this message translates to:
  /// **'Pantry'**
  String get storagePantry;

  /// No description provided for @catAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get catAll;

  /// No description provided for @catVegetables.
  ///
  /// In en, this message translates to:
  /// **'Vegetables'**
  String get catVegetables;

  /// No description provided for @catFruits.
  ///
  /// In en, this message translates to:
  /// **'Fruits'**
  String get catFruits;

  /// No description provided for @catDairy.
  ///
  /// In en, this message translates to:
  /// **'Dairy'**
  String get catDairy;

  /// No description provided for @catMeat.
  ///
  /// In en, this message translates to:
  /// **'Meat'**
  String get catMeat;

  /// No description provided for @catGrains.
  ///
  /// In en, this message translates to:
  /// **'Grains'**
  String get catGrains;

  /// No description provided for @catOthers.
  ///
  /// In en, this message translates to:
  /// **'Others'**
  String get catOthers;

  /// No description provided for @unitPcs.
  ///
  /// In en, this message translates to:
  /// **'pcs'**
  String get unitPcs;

  /// No description provided for @unitG.
  ///
  /// In en, this message translates to:
  /// **'g'**
  String get unitG;

  /// No description provided for @unitKg.
  ///
  /// In en, this message translates to:
  /// **'kg'**
  String get unitKg;

  /// No description provided for @unitMl.
  ///
  /// In en, this message translates to:
  /// **'ml'**
  String get unitMl;

  /// No description provided for @unitL.
  ///
  /// In en, this message translates to:
  /// **'l'**
  String get unitL;

  /// No description provided for @unitCup.
  ///
  /// In en, this message translates to:
  /// **'cup'**
  String get unitCup;

  /// No description provided for @unitTbsp.
  ///
  /// In en, this message translates to:
  /// **'tbsp'**
  String get unitTbsp;

  /// No description provided for @unitTsp.
  ///
  /// In en, this message translates to:
  /// **'tsp'**
  String get unitTsp;

  /// No description provided for @unitPack.
  ///
  /// In en, this message translates to:
  /// **'pack'**
  String get unitPack;

  /// No description provided for @recipesTitle.
  ///
  /// In en, this message translates to:
  /// **'Rescue'**
  String get recipesTitle;

  /// No description provided for @recipesItemsNeedAttention.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Nothing expires today} =1{1 item needs attention} other{{count} items need attention}}'**
  String recipesItemsNeedAttention(int count);

  /// No description provided for @recipesSegmentForYou.
  ///
  /// In en, this message translates to:
  /// **'For you'**
  String get recipesSegmentForYou;

  /// No description provided for @recipesSegmentSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get recipesSegmentSaved;

  /// No description provided for @recipesSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search or ask for a recipe'**
  String get recipesSearchHint;

  /// No description provided for @recipesUseFirst.
  ///
  /// In en, this message translates to:
  /// **'Use first'**
  String get recipesUseFirst;

  /// No description provided for @recipesTapToPrioritize.
  ///
  /// In en, this message translates to:
  /// **'Tap to prioritize'**
  String get recipesTapToPrioritize;

  /// No description provided for @recipesMissionBadge.
  ///
  /// In en, this message translates to:
  /// **'Today\'s Rescue Mission'**
  String get recipesMissionBadge;

  /// No description provided for @recipesViewRecipe.
  ///
  /// In en, this message translates to:
  /// **'View Recipe'**
  String get recipesViewRecipe;

  /// No description provided for @recipesStartCooking.
  ///
  /// In en, this message translates to:
  /// **'Start cooking'**
  String get recipesStartCooking;

  /// No description provided for @recipesTierCookNow.
  ///
  /// In en, this message translates to:
  /// **'Cook now'**
  String get recipesTierCookNow;

  /// No description provided for @recipesTierCookNowSub.
  ///
  /// In en, this message translates to:
  /// **'All main ingredients available in your kitchen'**
  String get recipesTierCookNowSub;

  /// No description provided for @recipesTierAlmost.
  ///
  /// In en, this message translates to:
  /// **'Almost there'**
  String get recipesTierAlmost;

  /// No description provided for @recipesTierAlmostSub.
  ///
  /// In en, this message translates to:
  /// **'Only 1-2 ingredients missing'**
  String get recipesTierAlmostSub;

  /// No description provided for @recipesTierUsesItems.
  ///
  /// In en, this message translates to:
  /// **'Uses your items'**
  String get recipesTierUsesItems;

  /// No description provided for @recipesTierUsesItemsSub.
  ///
  /// In en, this message translates to:
  /// **'Uses at least 1 ingredient from your kitchen'**
  String get recipesTierUsesItemsSub;

  /// No description provided for @recipesTierIdeasLater.
  ///
  /// In en, this message translates to:
  /// **'Ideas for later'**
  String get recipesTierIdeasLater;

  /// No description provided for @recipesTierIdeasLaterSub.
  ///
  /// In en, this message translates to:
  /// **'Needs grocery shopping'**
  String get recipesTierIdeasLaterSub;

  /// No description provided for @recipesNoMatches.
  ///
  /// In en, this message translates to:
  /// **'No recipes match'**
  String get recipesNoMatches;

  /// No description provided for @recipesNoSavedTitle.
  ///
  /// In en, this message translates to:
  /// **'No saved recipes yet'**
  String get recipesNoSavedTitle;

  /// No description provided for @recipesNoSavedMsg.
  ///
  /// In en, this message translates to:
  /// **'Tap the bookmark icon on any recipe card to save it for offline cooking.'**
  String get recipesNoSavedMsg;

  /// No description provided for @detailTabOverview.
  ///
  /// In en, this message translates to:
  /// **'Overview'**
  String get detailTabOverview;

  /// No description provided for @detailTabIngredients.
  ///
  /// In en, this message translates to:
  /// **'Ingredients'**
  String get detailTabIngredients;

  /// No description provided for @detailTabSteps.
  ///
  /// In en, this message translates to:
  /// **'Steps'**
  String get detailTabSteps;

  /// No description provided for @detailAdjustServings.
  ///
  /// In en, this message translates to:
  /// **'Adjust Servings'**
  String get detailAdjustServings;

  /// No description provided for @detailScalesQuantities.
  ///
  /// In en, this message translates to:
  /// **'Scales all ingredient quantities'**
  String get detailScalesQuantities;

  /// No description provided for @detailLanguageLabel.
  ///
  /// In en, this message translates to:
  /// **'Language:'**
  String get detailLanguageLabel;

  /// No description provided for @detailAddMissing.
  ///
  /// In en, this message translates to:
  /// **'Add missing'**
  String get detailAddMissing;

  /// No description provided for @detailCopyList.
  ///
  /// In en, this message translates to:
  /// **'Copy list'**
  String get detailCopyList;

  /// No description provided for @detailWatchVideo.
  ///
  /// In en, this message translates to:
  /// **'Watch video (Opens YouTube)'**
  String get detailWatchVideo;

  /// No description provided for @cookingStepOf.
  ///
  /// In en, this message translates to:
  /// **'Step {current} of {total}'**
  String cookingStepOf(int current, int total);

  /// No description provided for @cookingCommand.
  ///
  /// In en, this message translates to:
  /// **'Command'**
  String get cookingCommand;

  /// No description provided for @cookingAskChef.
  ///
  /// In en, this message translates to:
  /// **'Ask Chef'**
  String get cookingAskChef;

  /// No description provided for @cookingPause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get cookingPause;

  /// No description provided for @cookingResume.
  ///
  /// In en, this message translates to:
  /// **'Resume'**
  String get cookingResume;

  /// No description provided for @cookingFinish.
  ///
  /// In en, this message translates to:
  /// **'Finish'**
  String get cookingFinish;

  /// No description provided for @cookingCompletedTitle.
  ///
  /// In en, this message translates to:
  /// **'Recipe Completed!'**
  String get cookingCompletedTitle;

  /// No description provided for @cookingCompletedSub.
  ///
  /// In en, this message translates to:
  /// **'Great job rescuing food today.'**
  String get cookingCompletedSub;

  /// No description provided for @cookingBackToKitchen.
  ///
  /// In en, this message translates to:
  /// **'Back to Kitchen'**
  String get cookingBackToKitchen;

  /// No description provided for @cookingVoiceMissing.
  ///
  /// In en, this message translates to:
  /// **'Voice pack for this language is not installed.'**
  String get cookingVoiceMissing;

  /// No description provided for @cookingOpenSettings.
  ///
  /// In en, this message translates to:
  /// **'Open Settings'**
  String get cookingOpenSettings;

  /// No description provided for @profileTitle.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get profileTitle;

  /// No description provided for @profileAppLanguage.
  ///
  /// In en, this message translates to:
  /// **'App Language'**
  String get profileAppLanguage;

  /// No description provided for @profileVoiceLanguages.
  ///
  /// In en, this message translates to:
  /// **'Voice & Languages'**
  String get profileVoiceLanguages;

  /// No description provided for @profileFoodPrefs.
  ///
  /// In en, this message translates to:
  /// **'Food Preferences'**
  String get profileFoodPrefs;

  /// No description provided for @profileNotifications.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get profileNotifications;

  /// No description provided for @profileAppearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get profileAppearance;

  /// No description provided for @profileDataStorage.
  ///
  /// In en, this message translates to:
  /// **'Data & Storage'**
  String get profileDataStorage;

  /// No description provided for @profileAbout.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get profileAbout;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'hi', 'ta'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'hi':
      return AppLocalizationsHi();
    case 'ta':
      return AppLocalizationsTa();
  }

  throw FlutterError(
      'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
      'an issue with the localizations generation tool. Please file an issue '
      'on GitHub with a reproducible sample app and the gen-l10n configuration '
      'that was used.');
}
