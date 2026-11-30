import 'package:flutter/material.dart';
import 'package:rescue_recipe/features/recipes/presentation/widgets/rescue_visual.dart';

import '../../domain/entities/ranked_recipe.dart';


/// Kept for compatibility: now renders the new mission card.
class RescueMissionHeroCard extends StatelessWidget {
  const RescueMissionHeroCard({
    super.key,
    required this.rankedRecipe,
    required this.photoUrl,
    required this.onViewRecipe,
    required this.onStartCooking,
  });

  final RankedRecipe rankedRecipe;
  final String? photoUrl;
  final VoidCallback onViewRecipe;
  final VoidCallback onStartCooking;

  @override
  Widget build(BuildContext context) {
    return RescueHeroCardV2(
      rankedRecipe: rankedRecipe,
      photoUrl: photoUrl,
      onViewRecipe: onViewRecipe,
      onStartCooking: onStartCooking,
    );
  }
}