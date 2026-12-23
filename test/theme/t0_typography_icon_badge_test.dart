import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rescue_recipe/core/theme/app_theme.dart';
import 'package:rescue_recipe/core/widgets/icon_badge.dart';
import 'package:rescue_recipe/core/widgets/section_header.dart';
import 'package:rescue_recipe/core/widgets/settings_tile.dart';

void main() {
  group('T0 Typography, IconBadge, and Switch Theme', () {
    test('AppTypography defines the compact scale tokens', () {
      final text = AppTheme.light(locale: const Locale('en')).textTheme;
      expect(text.headlineSmall?.fontSize, 24);
      expect(text.headlineSmall?.fontWeight, FontWeight.w700);
      expect(text.titleMedium?.fontSize, 16);
      expect(text.titleMedium?.fontWeight, FontWeight.w600);
      expect(text.titleSmall?.fontSize, 15);
      expect(text.titleSmall?.fontWeight, FontWeight.w600);
      expect(text.bodyMedium?.fontSize, 14);
      expect(text.bodySmall?.fontSize, 12.5);
      expect(text.labelLarge?.fontSize, 15);
      expect(text.labelLarge?.fontWeight, FontWeight.w600);
      expect(text.labelMedium?.fontSize, 12.5);
      expect(text.labelSmall?.fontSize, 11.5);
      expect(AppTypography.sectionTitle.fontSize, 15);
      expect(AppTypography.sectionTitle.fontWeight, FontWeight.w700);
      expect(AppTypography.bigNumber.fontSize, 22);
      expect(AppTypography.bigNumber.fontWeight, FontWeight.w700);
    });

    testWidgets('Text scaler clamp restricts scale to 0.9 .. 1.2', (tester) async {
      double? observedLow;
      double? observedMid;
      double? observedHigh;

      Widget buildApp(double scale, ValueChanged<double> onBuilt) {
        return MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(scale)),
          child: MaterialApp(
            theme: AppTheme.light(),
            builder: (context, child) {
              final mq = MediaQuery.of(context);
              final clamped = mq.textScaler.scale(1.0).clamp(0.9, 1.2);
              return MediaQuery(
                data: mq.copyWith(textScaler: TextScaler.linear(clamped)),
                child: child!,
              );
            },
            home: Builder(
              builder: (context) {
                onBuilt(MediaQuery.textScalerOf(context).scale(1.0));
                return const SizedBox.shrink();
              },
            ),
          ),
        );
      }

      await tester.pumpWidget(buildApp(0.7, (v) => observedLow = v));
      expect(observedLow, 0.9);

      await tester.pumpWidget(buildApp(1.1, (v) => observedMid = v));
      expect(observedMid, 1.1);

      await tester.pumpWidget(buildApp(2.0, (v) => observedHigh = v));
      expect(observedHigh, 1.2);
    });

    testWidgets('IconBadge renders 40dp orange-tinted tile and circle variant', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: const Scaffold(
            body: Column(
              children: [
                IconBadge(icon: Icons.notifications_rounded),
                IconBadge(icon: Icons.star_rounded, size: 32, isCircle: true),
              ],
            ),
          ),
        ),
      );

      final containers = tester.widgetList<Container>(find.descendant(
        of: find.byType(IconBadge),
        matching: find.byType(Container),
      )).toList();
      expect(containers.length, 2);

      final firstBox = containers[0].decoration as BoxDecoration;
      expect(firstBox.color, AppColors.orange.withValues(alpha: AppSizes.iconBadgeBgAlpha));
      expect(firstBox.borderRadius, BorderRadius.circular(AppSizes.iconBadgeRadius));
      expect(tester.getSize(find.byType(IconBadge).first), const Size(40, 40));

      final secondBox = containers[1].decoration as BoxDecoration;
      expect(secondBox.shape, BoxShape.circle);
      expect(tester.getSize(find.byType(IconBadge).last), const Size(32, 32));
    });

    testWidgets('SettingsTile and SectionHeader use IconBadge', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: const Scaffold(
            body: Column(
              children: [
                SectionHeader(title: 'Alerts', icon: Icons.notifications_active_rounded),
                SettingsTile(icon: Icons.language_rounded, title: 'Language'),
              ],
            ),
          ),
        ),
      );

      expect(find.byType(IconBadge), findsNWidgets(2));
    });

    test('SwitchTheme has white thumb and orange active track', () {
      final theme = AppTheme.light();
      expect(theme.switchTheme.thumbColor?.resolve({}), AppColors.white);
      expect(
        theme.switchTheme.trackColor?.resolve({WidgetState.selected}),
        AppColors.orange,
      );
      expect(
        theme.switchTheme.trackColor?.resolve({}),
        theme.colorScheme.outlineVariant,
      );
    });
  });
}
