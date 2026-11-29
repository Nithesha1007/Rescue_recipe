import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rescue_recipe/core/theme/app_theme.dart';
import 'package:rescue_recipe/features/recipes/presentation/widgets/recipe_filter_bottom_sheet.dart';
import 'package:rescue_recipe/features/settings/domain/entities/cuisine_tag.dart';
import 'package:rescue_recipe/features/recipes/domain/entities/diet_tag.dart';

void main() {
  testWidgets('RecipeFilterBottomSheet displays properly inside a modal sheet at 320dp',
      (tester) async {
    tester.view.physicalSize = const Size(320 * 2, 640 * 2);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    bool applied = false;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: RecipeFilterBottomSheet(
            initialTime: 30,
            initialDiet: DietTag.vegetarian,
            initialCuisine: CuisineTag.any,
            initialExclude: null,
            onApply: ({maxMinutes, diet, cuisine, excludeIngredient, reset = false}) {
              applied = true;
            },
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('Filter Recipes'), findsOneWidget);
    expect(find.text('Max Cooking Time'), findsOneWidget);
    expect(find.text('Apply'), findsOneWidget);
    expect(find.text('Reset'), findsOneWidget);

    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();

    expect(applied, isTrue);
  });
}
