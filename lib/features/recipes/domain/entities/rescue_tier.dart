import 'package:equatable/equatable.dart';

import 'ranked_recipe.dart';

/// The 4 distinct availability tiers for recipe rescue recommendations:
/// - [cookNow]: 100% of required non-staple ingredients on hand.
/// - [almostThere]: 1-2 required ingredients missing.
/// - [usesYourItems]: At least 1 user active item is used.
/// - [ideasForLater]: 0 active items used or high missing count (bundled/shopping ideas).
enum RescueTierType {
  cookNow('Cook now', 'All main ingredients available in your kitchen'),
  almostThere('Almost there', 'Only 1-2 ingredients missing'),
  usesYourItems('Uses your items', 'Uses at least 1 ingredient from your kitchen'),
  ideasForLater('Ideas for later', 'Needs grocery shopping');

  const RescueTierType(this.title, this.subtitle);
  final String title;
  final String subtitle;
}

class RecipeTierSection extends Equatable {
  const RecipeTierSection({
    required this.type,
    required this.recipes,
  });

  final RescueTierType type;
  final List<RankedRecipe> recipes;

  String get title => type.title;
  String get subtitle => type.subtitle;

  @override
  List<Object?> get props => [type, recipes];
}
