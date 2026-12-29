import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import 'ingredient_visual.dart';

/// Delegates to [IngredientVisual] for backward compatibility across callers.
class IngredientThumb extends StatelessWidget {
  const IngredientThumb({
    super.key,
    required this.name,
    this.size = 44,
    this.radius = AppRadius.md,
  });

  final String name;
  final double size;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return IngredientVisual(
      name: name,
      size: size,
      radius: radius,
    );
  }
}
