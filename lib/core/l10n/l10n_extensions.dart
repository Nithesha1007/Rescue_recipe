import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../features/ingredients/domain/entities/ingredient.dart';
import '../../features/settings/domain/entities/user_preferences.dart';
import '../../l10n/app_localizations.dart';
import '../domain/expiry_priority.dart';
import '../domain/ingredient_vocabulary.dart';

extension L10nBuildContextX on BuildContext {
  /// Safe accessor for [AppLocalizations] that falls back to English in
  /// isolated widget tests where delegates might not be mounted.
  AppLocalizations get l10n =>
      Localizations.of<AppLocalizations>(this, AppLocalizations) ??
      lookupAppLocalizations(const Locale('en'));

  String get languageCode =>
      Localizations.maybeLocaleOf(this)?.languageCode ?? 'en';
}

abstract final class L10nFormatters {
  static String priorityLabel(AppLocalizations l10n, ExpiryPriority p) =>
      switch (p) {
        ExpiryPriority.expired => l10n.priorityExpired,
        ExpiryPriority.critical => l10n.priorityCritical,
        ExpiryPriority.high => l10n.priorityHigh,
        ExpiryPriority.medium => l10n.priorityMedium,
        ExpiryPriority.low => l10n.priorityLow,
        ExpiryPriority.unknown => l10n.priorityUnknown,
      };

  static String timeText(AppLocalizations l10n, int? days) {
    if (days == null) return l10n.timeNoDate;
    if (days < 0) return l10n.timeExpiredDaysAgo(-days);
    if (days == 0) return l10n.timeToday;
    if (days == 1) return l10n.timeTomorrow;
    return l10n.timeInDays(days);
  }

  static String shortTimeLeft(AppLocalizations l10n, int? days) {
    if (days == null) return l10n.timeNoDate;
    if (days < 0) return l10n.priorityExpired;
    if (days == 0) return l10n.timeToday;
    if (days == 1) return l10n.timeTomorrow;
    return l10n.timeDaysLeft(days);
  }

  static String storageLabel(AppLocalizations l10n, StorageLocation loc) =>
      switch (loc) {
        StorageLocation.fridge => l10n.storageFridge,
        StorageLocation.freezer => l10n.storageFreezer,
        StorageLocation.pantry => l10n.storagePantry,
      };

  static String unitLabel(AppLocalizations l10n, String unit) =>
      switch (unit.toLowerCase()) {
        'pcs' || 'pc' => l10n.unitPcs,
        'g' => l10n.unitG,
        'kg' => l10n.unitKg,
        'ml' => l10n.unitMl,
        'l' => l10n.unitL,
        'cup' || 'cups' => l10n.unitCup,
        'tbsp' => l10n.unitTbsp,
        'tsp' => l10n.unitTsp,
        'pack' || 'packs' => l10n.unitPack,
        _ => unit,
      };

  static String ingredientName(BuildContext context, String name) =>
      IngredientVocabulary.localizedDisplayName(name, context.languageCode);

  static String formatDate(BuildContext context, DateTime date) =>
      DateFormat.yMMMd(context.languageCode).format(date);

  static String formatNumber(BuildContext context, num value) =>
      NumberFormat.decimalPattern(context.languageCode).format(value);

  static String appLanguageName(AppLanguage lang) => lang.nativeName;
}
