import '../../../../core/domain/expiry_priority.dart';
import '../../../ingredients/domain/entities/ingredient.dart';
import '../../../settings/domain/entities/cuisine_tag.dart';
import '../entities/diet_tag.dart';
import '../entities/ranked_recipe.dart';
import '../entities/recipe.dart';
import '../entities/recipe_ingredient.dart';
import '../entities/rescue_tier.dart';
import 'ingredient_matcher.dart';
import 'reason_validator.dart';

/// Pure Dart ranking engine implementing the 4-tier Rescue-First system:
/// 1. "Cook now": All required non-staple ingredients available (missing == 0).
/// 2. "Almost there": 1 to 2 required ingredients missing.
/// 3. "Uses your items": At least 1 active inventory item used (missing > 2).
/// 4. "Ideas for later": Zero active items used, needs grocery shopping.
class RescueFirstRanker {
  RescueFirstRanker._();

  static const double coverageWeight = 0.45;
  static const double availabilityWeight = 0.30;
  static const double speedWeight = 0.15;
  static const double preferenceWeight = 0.10;

  static const int weightCritical = 3;
  static const int weightHigh = 2;
  static const int weightMedium = 1;

  static int priorityWeight(ExpiryPriority priority) {
    switch (priority) {
      case ExpiryPriority.critical:
        return weightCritical;
      case ExpiryPriority.high:
        return weightHigh;
      case ExpiryPriority.medium:
        return weightMedium;
      default:
        return 0;
    }
  }

  /// Categorizes ranked recipes into the 4 user-facing tiers.
  static Map<RescueTierType, List<RankedRecipe>> categorizeTiers(List<RankedRecipe> rankedList) {
    final Map<RescueTierType, List<RankedRecipe>> tiers = {
      RescueTierType.cookNow: <RankedRecipe>[],
      RescueTierType.almostThere: <RankedRecipe>[],
      RescueTierType.usesYourItems: <RankedRecipe>[],
      RescueTierType.ideasForLater: <RankedRecipe>[],
    };

    for (final r in rankedList) {
      final missingCount = r.missingIngredients.length + r.needMoreIngredients.length;
      final usedCount = r.recipe.ingredients.length - r.missingIngredients.length;

      if (missingCount == 0 && usedCount > 0) {
        tiers[RescueTierType.cookNow]!.add(r);
      } else if (missingCount >= 1 && missingCount <= 2 && usedCount > 0) {
        tiers[RescueTierType.almostThere]!.add(r);
      } else if (usedCount > 0 && r.availabilityScore > 0) {
        tiers[RescueTierType.usesYourItems]!.add(r);
      } else {
        tiers[RescueTierType.ideasForLater]!.add(r);
      }
    }

    return tiers;
  }

  /// Ranks [recipes] against active [inventory] items using [dietPreference] and [cuisinePreference].
  /// Never returns empty if [recipes] is non-empty unless excluded by strict diet preferences.
  static List<RankedRecipe> rank({
    required List<Recipe> recipes,
    required List<Ingredient> inventory,
    required DietTag dietPreference,
    CuisineTag cuisinePreference = CuisineTag.any,
    DateTime? today,
    bool allowIdeasForLater = true,
  }) {
    final now = today ?? DateTime.now();
    final todayDate = DateTime(now.year, now.month, now.day);

    // Filter to active, non-expired inventory items only
    final List<Ingredient> activeInventory = inventory.where((item) {
      if (item.status != IngredientStatus.active) return false;
      final priority = item.priority(today: todayDate);
      return priority != ExpiryPriority.expired;
    }).toList();

    // Identify all expiring items (Critical, High, Medium)
    final List<Ingredient> expiringItems = activeInventory.where((item) {
      final p = item.priority(today: todayDate);
      return p == ExpiryPriority.critical ||
          p == ExpiryPriority.high ||
          p == ExpiryPriority.medium;
    }).toList();

    final int totalExpiringWeight = expiringItems.fold<int>(
      0,
      (sum, item) => sum + priorityWeight(item.priority(today: todayDate)),
    );

    final List<RankedRecipe> rankedList = <RankedRecipe>[];

    for (final recipe in recipes) {
      // Preference filter: if a diet is selected, exclude non-matching recipes entirely
      if (dietPreference != DietTag.none) {
        if (!recipe.dietTags.contains(dietPreference)) {
          continue;
        }
      }

      // Check ingredient matching
      final Set<Ingredient> usedActiveIngredients = <Ingredient>{};
      final Set<Ingredient> usedExpiringIngredients = <Ingredient>{};
      final List<RecipeIngredient> missingIngredients = <RecipeIngredient>[];
      final List<RecipeIngredient> needMoreIngredients = <RecipeIngredient>[];
      int requiredCount = 0;
      double availableRequiredCount = 0.0;

      for (final ing in recipe.ingredients) {
        final matchResult = IngredientMatcher.evaluateMatch(ing, activeInventory);

        if (matchResult.inventoryItem != null) {
          usedActiveIngredients.add(matchResult.inventoryItem!);
          final p = matchResult.inventoryItem!.priority(today: todayDate);
          if (p == ExpiryPriority.critical ||
              p == ExpiryPriority.high ||
              p == ExpiryPriority.medium) {
            usedExpiringIngredients.add(matchResult.inventoryItem!);
          }
        }

        // Count non-optional, non-pantry-staple ingredients for availability
        if (!ing.isOptional && !ing.isPantryStaple) {
          requiredCount++;
          if (matchResult.status == MatchStatus.available) {
            availableRequiredCount += 1.0;
          } else if (matchResult.status == MatchStatus.needMore) {
            availableRequiredCount += 0.5; // partial credit
            needMoreIngredients.add(ing);
          } else {
            missingIngredients.add(ing);
          }
        }
      }

      // 1. Availability calculation
      final double availabilityScore = requiredCount == 0
          ? 1.0
          : (availableRequiredCount / requiredCount).clamp(0.0, 1.0);

      // Rule: When strictDrop is requested (or non-empty active inventory),
      // recipes with 0 active ingredients or availability < 0.4 are only retained if allowIdeasForLater is true
      if (usedActiveIngredients.isEmpty && !allowIdeasForLater) {
        continue;
      }
      if (availabilityScore < 0.4 && !allowIdeasForLater) {
        continue;
      }

      // 2. Coverage calculation
      final int usedExpiringWeight = usedExpiringIngredients.fold<int>(
        0,
        (sum, item) => sum + priorityWeight(item.priority(today: todayDate)),
      );

      final double coverageScore = totalExpiringWeight == 0
          ? 0.0
          : (usedExpiringWeight / totalExpiringWeight).clamp(0.0, 1.0);

      // 3. Speed calculation: clamp(1 - (minutes - 10) / 50, 0, 1)
      final double speedScore = (1.0 - (recipe.minutes - 10) / 50.0).clamp(0.0, 1.0);

      // 4. Preference score: Average of diet and cuisine components
      final double dietComponent = dietPreference == DietTag.none ? 0.5 : 1.0;
      final double preferenceScore;
      if (cuisinePreference == CuisineTag.any) {
        preferenceScore = dietComponent;
      } else {
        final recCuisine = recipe.cuisine?.toLowerCase() ?? '';
        final prefCuisine = cuisinePreference.displayName.toLowerCase();
        final double cuisineComponent = (recCuisine.contains(prefCuisine) || prefCuisine.contains(recCuisine))
            ? 1.0
            : 0.2;
        preferenceScore = (dietComponent + cuisineComponent) / 2.0;
      }

      // Total Score - Base calculation
      double totalScore = (coverageWeight * coverageScore) +
          (availabilityWeight * availabilityScore) +
          (speedWeight * speedScore) +
          (preferenceWeight * preferenceScore);

      // Tier-based score anchoring to guarantee proper ordering:
      // Cook now (missing == 0 & used > 0) -> +2.0 bonus
      // Almost there (missing 1-2 & used > 0) -> +1.0 bonus
      // Uses your items (used > 0) -> +0.3 bonus
      // Ideas for later (used == 0) -> no bonus
      if (missingIngredients.isEmpty && needMoreIngredients.isEmpty && usedActiveIngredients.isNotEmpty) {
        totalScore += 2.0;
      } else if ((missingIngredients.length + needMoreIngredients.length) <= 2 && usedActiveIngredients.isNotEmpty) {
        totalScore += 1.0;
      } else if (usedActiveIngredients.isNotEmpty) {
        totalScore += 0.3;
      }

      // Matched expiring items details
      final List<MatchedExpiringIngredient> matchedExpiring =
          usedExpiringIngredients.map((item) {
        return MatchedExpiringIngredient(
          name: item.name,
          priority: item.priority(today: todayDate),
        );
      }).toList();

      // Badges
      final List<RankedBadge> badges = <RankedBadge>[];

      if (usedExpiringIngredients.isNotEmpty) {
        badges.add(RankedBadge(
          badge: RecipeBadge.usesExpiring,
          label: 'Uses ${usedExpiringIngredients.length} expiring',
        ));
      }

      if (missingIngredients.isEmpty && needMoreIngredients.isEmpty && usedActiveIngredients.isNotEmpty) {
        badges.add(const RankedBadge(
          badge: RecipeBadge.allOnHand,
          label: 'All on hand',
        ));
      } else if (missingIngredients.isNotEmpty || needMoreIngredients.isNotEmpty) {
        final count = missingIngredients.length + needMoreIngredients.length;
        if (usedActiveIngredients.isEmpty) {
          badges.add(const RankedBadge(
            badge: RecipeBadge.missing,
            label: 'Needs shopping',
          ));
        } else {
          badges.add(RankedBadge(
            badge: RecipeBadge.missing,
            label: 'Missing $count item${count > 1 ? 's' : ''}',
          ));
        }
      }

      if (recipe.minutes <= 20) {
        badges.add(RankedBadge(
          badge: RecipeBadge.quick,
          label: '${recipe.minutes} mins',
        ));
      }

      final coveredCount = usedExpiringIngredients.length;
      final totalCount = expiringItems.length;

      // Construct verified reason
      final rawReason = _buildSpecificReason(
        recipe: recipe,
        usedExpiringItems: usedExpiringIngredients.toList(),
        today: todayDate,
        isAllOnHand: missingIngredients.isEmpty && needMoreIngredients.isEmpty,
        usedActiveCount: usedActiveIngredients.length,
      );
      final validatedReason = ReasonValidator.sanitize(rawReason);

      rankedList.add(RankedRecipe(
        recipe: recipe,
        totalScore: totalScore,
        coverageScore: coverageScore,
        availabilityScore: availabilityScore,
        speedScore: speedScore,
        preferenceScore: preferenceScore,
        matchedExpiringIngredients: matchedExpiring,
        missingIngredients: missingIngredients,
        needMoreIngredients: needMoreIngredients,
        coveredExpiringCount: coveredCount,
        totalExpiringCount: totalCount,
        reason: validatedReason,
        badges: badges,
      ));
    }

    // Sort by totalScore descending
    rankedList.sort((a, b) => b.totalScore.compareTo(a.totalScore));

    // Add 'Rescue-first' badge to top candidate if it covers expiring ingredients
    if (rankedList.isNotEmpty && rankedList.first.coveredExpiringCount > 0) {
      final top = rankedList.first;
      final updatedBadges = [
        const RankedBadge(badge: RecipeBadge.rescueFirst, label: 'Rescue-first'),
        ...top.badges.where((b) => b.badge != RecipeBadge.rescueFirst),
      ];

      rankedList[0] = RankedRecipe(
        recipe: top.recipe,
        totalScore: top.totalScore,
        coverageScore: top.coverageScore,
        availabilityScore: top.availabilityScore,
        speedScore: top.speedScore,
        preferenceScore: top.preferenceScore,
        matchedExpiringIngredients: top.matchedExpiringIngredients,
        missingIngredients: top.missingIngredients,
        needMoreIngredients: top.needMoreIngredients,
        coveredExpiringCount: top.coveredExpiringCount,
        totalExpiringCount: top.totalExpiringCount,
        reason: top.reason,
        badges: updatedBadges,
      );
    }

    return rankedList;
  }

  static String _buildSpecificReason({
    required Recipe recipe,
    required List<Ingredient> usedExpiringItems,
    required DateTime today,
    required bool isAllOnHand,
    required int usedActiveCount,
  }) {
    if (usedExpiringItems.isNotEmpty) {
      final parts = usedExpiringItems.take(2).map((item) {
        final p = item.priority(today: today);
        final label = p.name.substring(0, 1).toUpperCase() + p.name.substring(1);
        return '${item.displayName} ($label priority)';
      }).join(' and ');

      return 'Rescues your $parts';
    }

    if (isAllOnHand && usedActiveCount > 0) {
      return 'Makes the most of what you already have.';
    }

    if (usedActiveCount > 0) {
      return 'Uses your active ingredients with minimal extra items needed';
    }

    return 'Delicious dish idea for your kitchen inspiration';
  }
}
