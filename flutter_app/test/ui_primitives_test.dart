import 'dart:math' as math;
import 'dart:ui' as ui;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_liquid_glasses/flutter_liquid_glasses.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ironlog/core/theme/app_colors.dart';
import 'package:ironlog/core/theme/app_theme.dart';
import 'package:ironlog/core/theme/app_typography.dart';
import 'package:ironlog/core/ui/glass/glass_card.dart';
import 'package:ironlog/core/ui/glass/glass_nav_bar.dart';
import 'package:ironlog/core/ui/glass/glass_sheet.dart';
import 'package:ironlog/core/ui/glass/iron_glass_surface.dart';
import 'package:ironlog/core/ui/motion/iron_springs.dart';
import 'package:ironlog/core/ui/motion/pressable_scale.dart';
import 'package:ironlog/core/ui/motion/spring_page_route.dart';

void main() {
  test(
    'AppTheme resolves system, light, and dark modes with matching brightness and AppColors extension',
    () {
      expect(AppTheme.resolveThemeMode('system'), ThemeMode.system);
      expect(AppTheme.resolveThemeMode('light'), ThemeMode.light);
      expect(AppTheme.resolveThemeMode('dark'), ThemeMode.dark);
      expect(AppTheme.resolveThemeMode('unknown'), ThemeMode.system);

      final lightTheme = AppTheme.light();
      final darkTheme = AppTheme.dark();

      expect(lightTheme.brightness, Brightness.light);
      expect(darkTheme.brightness, Brightness.dark);

      final lightColors = lightTheme.extension<AppColors>();
      final darkColors = darkTheme.extension<AppColors>();

      expect(lightColors, isNotNull);
      expect(darkColors, isNotNull);
      expect(lightColors!.canvas, const Color(0xFFF4F6FA));
      expect(darkColors!.canvas, const Color(0xFF0B0E14));
      expect(lightTheme.scaffoldBackgroundColor, lightColors.canvas);
      expect(darkTheme.scaffoldBackgroundColor, darkColors.canvas);
      expect(lightColors.accent, isNot(equals(darkColors.accent)));

      final numericStyle = AppTypography.tabularNumbers(AppTypography.body);
      expect(
        numericStyle.fontFeatures,
        contains(const ui.FontFeature.tabularFigures()),
      );
    },
  );

  testWidgets(
    'IronGlassSurface floating & card tiers and GlassNavBar render cleanly in headless test host',
    (tester) async {
      var selectedIndex = 0;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          themeMode: ThemeMode.light,
          home: StatefulBuilder(
            builder: (context, setState) {
              return Scaffold(
                body: Stack(
                  children: [
                    ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        const GlassCard(child: Text('Card Tier Content')),
                        const SizedBox(height: 12),
                        IronGlassSurface(
                          tier: IronGlassTier.floating,
                          padding: const EdgeInsets.all(16),
                          child: const Text('Floating Tier Content'),
                        ),
                        const SizedBox(height: 12),
                        ElevatedButton(
                          onPressed: () {
                            showIronGlassSheet<void>(
                              context: context,
                              builder: (context) => const Padding(
                                padding: EdgeInsets.all(16),
                                child: Text('Sheet Body'),
                              ),
                            );
                          },
                          child: const Text('Open Sheet'),
                        ),
                      ],
                    ),
                    Positioned(
                      left: 16,
                      right: 16,
                      bottom: 16,
                      child: GlassNavBar(
                        currentIndex: selectedIndex,
                        onTap: (index) => setState(() => selectedIndex = index),
                        items: const [
                          GlassNavItem(
                            icon: Icons.home_outlined,
                            activeIcon: Icons.home,
                            label: '首页',
                          ),
                          GlassNavItem(
                            icon: Icons.fitness_center_outlined,
                            activeIcon: Icons.fitness_center,
                            label: '训练',
                          ),
                          GlassNavItem(
                            icon: Icons.grid_view_outlined,
                            activeIcon: Icons.grid_view_rounded,
                            label: '动作',
                          ),
                          GlassNavItem(
                            icon: Icons.bar_chart_outlined,
                            activeIcon: Icons.bar_chart,
                            label: '数据',
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Card Tier Content'), findsOneWidget);
      expect(find.text('Floating Tier Content'), findsOneWidget);
      expect(find.text('首页'), findsOneWidget);
      expect(find.text('训练'), findsOneWidget);
      expect(find.text('动作'), findsOneWidget);
      expect(find.text('数据'), findsOneWidget);
      // In headless test host (no Impeller shaders) and on card tier, GlassSurface
      // should not be mounted.
      expect(find.byType(GlassSurface), findsNothing);

      await tester.tap(find.text('训练'));
      await tester.pumpAndSettle();
      expect(selectedIndex, 1);

      await tester.tap(find.text('Open Sheet'));
      await tester.pumpAndSettle();
      expect(find.text('Sheet Body'), findsOneWidget);
    },
  );

  testWidgets('PressableScale & SpringPageRoute respect MediaQuery.disableAnimations', (
    tester,
  ) async {
    double ratioOf(SpringDescription spring) =>
        spring.damping / (2 * math.sqrt(spring.mass * spring.stiffness));

    expect(ratioOf(IronSprings.standard), closeTo(1.0, 0.01));
    expect(ratioOf(IronSprings.interactive), closeTo(0.8, 0.01));

    // 1. Enabled animations: PressableScale animates scale and SpringPageRoute uses SlideTransition.
    var animatedTapCount = 0;
    await tester.pumpWidget(
      MaterialApp(
        key: const ValueKey('app-animated'),
        theme: AppTheme.dark(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: false),
          child: child!,
        ),
        home: Builder(
          builder: (context) => Scaffold(
            body: Column(
              children: [
                PressableScale(
                  key: const Key('pressable-animated'),
                  onTap: () => animatedTapCount++,
                  child: const SizedBox(
                    width: 120,
                    height: 48,
                    child: Text('Press Me'),
                  ),
                ),
                ElevatedButton(
                  onPressed: () {
                    Navigator.of(context).push(
                      SpringPageRoute<void>(
                        builder: (_) =>
                            const Scaffold(body: Text('Next Page')),
                      ),
                    );
                  },
                  child: const Text('Go Next'),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(const Key('pressable-animated'))),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    final scaleDuringPress = tester
        .widgetList<Transform>(
          find.descendant(
            of: find.byKey(const Key('pressable-animated')),
            matching: find.byType(Transform),
          ),
        )
        .first
        .transform
        .storage[0];
    expect(scaleDuringPress, lessThan(1.0));

    await gesture.up();
    await tester.pumpAndSettle();
    expect(animatedTapCount, 1);

    await tester.tap(find.text('Go Next'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    expect(find.text('Next Page'), findsOneWidget);
    expect(
      find.ancestor(
        of: find.text('Next Page'),
        matching: find.byType(SlideTransition),
      ),
      findsOneWidget,
    );
    await tester.pumpAndSettle();

    // 2. Disabled animations: PressableScale stays at scale 1.0 and SpringPageRoute degrades to cross-fade (no SlideTransition).
    var reducedTapCount = 0;
    await tester.pumpWidget(
      MaterialApp(
        key: const ValueKey('app-reduced'),
        theme: AppTheme.dark(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        ),
        home: Builder(
          builder: (context) => Scaffold(
            body: Column(
              children: [
                PressableScale(
                  key: const Key('pressable-reduced'),
                  onTap: () => reducedTapCount++,
                  child: const SizedBox(
                    width: 120,
                    height: 48,
                    child: Text('Press Reduced'),
                  ),
                ),
                ElevatedButton(
                  onPressed: () {
                    Navigator.of(context).push(
                      SpringPageRoute<void>(
                        builder: (_) =>
                            const Scaffold(body: Text('Reduced Next')),
                      ),
                    );
                  },
                  child: const Text('Go Reduced'),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    final reducedGesture = await tester.startGesture(
      tester.getCenter(find.byKey(const Key('pressable-reduced'))),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    final reducedTransforms = tester.widgetList<Transform>(
      find.descendant(
        of: find.byKey(const Key('pressable-reduced')),
        matching: find.byType(Transform),
      ),
    );
    for (final transform in reducedTransforms) {
      expect(transform.transform.storage[0], closeTo(1.0, 1e-6));
      expect(transform.transform.storage[5], closeTo(1.0, 1e-6));
    }

    await reducedGesture.up();
    await tester.pumpAndSettle();
    expect(reducedTapCount, 1);

    await tester.tap(find.text('Go Reduced'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('Reduced Next'), findsOneWidget);
    expect(
      find.ancestor(
        of: find.text('Reduced Next'),
        matching: find.byType(SlideTransition),
      ),
      findsNothing,
    );
    expect(
      find.ancestor(
        of: find.text('Reduced Next'),
        matching: find.byType(FadeTransition),
      ),
      findsWidgets,
    );
    await tester.pumpAndSettle();
  });

  testWidgets(
    'PressableScale springs back to 1.0 when disabled or callbacks cleared mid-press',
    (tester) async {
      var enabled = true;
      VoidCallback? onTap = () {};
      late StateSetter updateHost;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: false),
            child: child!,
          ),
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                updateHost = setState;
                return PressableScale(
                  key: const Key('pressable-mid-disable'),
                  enabled: enabled,
                  onTap: onTap,
                  child: const SizedBox(
                    width: 120,
                    height: 48,
                    child: Text('Hold Me'),
                  ),
                );
              },
            ),
          ),
        ),
      );

      double readScale() => tester
          .widgetList<Transform>(
            find.descendant(
              of: find.byKey(const Key('pressable-mid-disable')),
              matching: find.byType(Transform),
            ),
          )
          .first
          .transform
          .storage[0];

      // Case 1: disabled mid-press
      final gesture1 = await tester.startGesture(
        tester.getCenter(find.byKey(const Key('pressable-mid-disable'))),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(readScale(), lessThan(1.0));

      updateHost(() => enabled = false);
      await tester.pumpAndSettle();
      expect(readScale(), closeTo(1.0, 1e-4));
      await gesture1.up();
      await tester.pumpAndSettle();

      // Case 2: callbacks cleared mid-press
      updateHost(() {
        enabled = true;
        onTap = () {};
      });
      await tester.pumpAndSettle();

      final gesture2 = await tester.startGesture(
        tester.getCenter(find.byKey(const Key('pressable-mid-disable'))),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(readScale(), lessThan(1.0));

      updateHost(() => onTap = null);
      await tester.pumpAndSettle();
      expect(readScale(), closeTo(1.0, 1e-4));
      await gesture2.up();
      await tester.pumpAndSettle();

      // Case 3: onLongPress-only disabled mid-press
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: false),
            child: child!,
          ),
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                updateHost = setState;
                return PressableScale(
                  key: const Key('pressable-mid-disable'),
                  enabled: enabled,
                  onLongPress: () {},
                  child: const SizedBox(
                    width: 120,
                    height: 48,
                    child: Text('Hold Long'),
                  ),
                );
              },
            ),
          ),
        ),
      );

      final gesture3 = await tester.startGesture(
        tester.getCenter(find.byKey(const Key('pressable-mid-disable'))),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(readScale(), lessThan(1.0));

      updateHost(() => enabled = false);
      await tester.pumpAndSettle();
      expect(readScale(), closeTo(1.0, 1e-4));
      await gesture3.up();
      await tester.pumpAndSettle();
    },
  );
}
