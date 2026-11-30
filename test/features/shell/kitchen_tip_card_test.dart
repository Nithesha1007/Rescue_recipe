import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rescue_recipe/core/theme/app_theme.dart';
import 'package:rescue_recipe/features/shell/domain/entities/kitchen_tip.dart';
import 'package:rescue_recipe/features/shell/presentation/widgets/kitchen_tip_card.dart';

void main() {
  test('bundled kitchen tips provide the complete tip content', () {
    expect(KitchenTip.bundled, hasLength(12));
    for (final tip in KitchenTip.bundled) {
      expect(tip.title, isNotEmpty);
      expect(tip.doText, isNotEmpty);
      expect(tip.dontText, isNotEmpty);
      expect(tip.explanation, isNotEmpty);
      expect(tip.emoji, isNotEmpty);
    }
  });

  testWidgets('tip card shows both instructions and exposes speech and refresh',
      (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    var speakCount = 0;
    var nextCount = 0;
    final tip = KitchenTip.bundled.first;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2)),
          child: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: KitchenTipCard(
                tip: tip,
                onSpeak: () => speakCount++,
                onNext: () => nextCount++,
              ),
            ),
          ),
        ),
      ),
    );

    expect(find.text(tip.title), findsOneWidget);
    expect(find.text(tip.doText), findsOneWidget);
    expect(find.text(tip.dontText), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byTooltip('Read tip aloud'));
    await tester.tap(find.byTooltip('Next tip'));
    expect(speakCount, 1);
    expect(nextCount, 1);
  });
}
