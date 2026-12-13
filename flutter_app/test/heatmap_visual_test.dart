// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ironlog/core/theme/app_theme.dart';
import 'package:ironlog/features/heatmap/domain/ironlog_muscle_mapping.dart';
import 'package:ironlog/features/heatmap/domain/muscle_region.dart';
import 'package:ironlog/features/heatmap/presentation/gymmane/body_art.dart';
import 'package:ironlog/features/heatmap/presentation/gymmane/body_map.dart';
import 'package:ironlog/features/heatmap/presentation/gymmane/calendar_heatmap.dart';
import 'package:ironlog/features/heatmap/presentation/gymmane/heat_palette.dart';
import 'package:ironlog/features/heatmap/presentation/widgets/muscle_heatmap.dart';

void main() {
  const scores = <String, double>{
    'deltoids': .65,
    'pectorals': .82,
    'abs': .45,
    'quadriceps': .72,
    'trapezius': .58,
    'lats': .76,
    'glutes': .88,
    'hamstrings': .67,
    'calves': .32,
  };

  test('all 14 unified regions have valid paths and in-bounds focus points', () {
    const design = MuscleRegion.designSize;
    expect(muscleRegions, hasLength(orderedGymManeMuscleIds.length));
    for (final region in muscleRegions) {
      final path = region.builder();
      expect(path.getBounds().isEmpty, isFalse, reason: region.regionId);
      expect(
        muscleAt(region.focus, art: maleBody),
        region.gymManeId,
        reason: '${region.regionId} focus must resolve via muscleAt',
      );
      expect(region.focus.dx, inInclusiveRange(0, design.width));
      expect(region.focus.dy, inInclusiveRange(0, design.height));
    }
  });

  testWidgets('MuscleHeatmap uses a single unified BodyPainter', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(360, 780));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: MuscleHeatmap(scores: <String, double>{})),
      ),
    );
    await tester.pump();

    final painters = tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((paint) => paint.painter)
        .whereType<BodyPainter>()
        .toList(growable: false);
    expect(painters, hasLength(1));
  });

  testWidgets(
    'MuscleHeatmap maintains exact hit-test alignment across narrow, compact, square, and wide containers',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(540, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final containerSizes = <Size>[
        const Size(260, 180),
        const Size(320, 185), // compact height used inside WorkoutSetupPage
        const Size(300, 300),
        const Size(460, 380),
      ];
      final targetGroups = <String>['pectorals', 'quadriceps', 'lats', 'glutes'];

      for (final containerSize in containerSizes) {
        final tapped = <String>[];
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: containerSize.width,
                  height: containerSize.height,
                  child: MuscleHeatmap(
                    scores: scores,
                    pickerMode: true,
                    showViewLabels: false,
                    onRegionTap: (region) => tapped.add(region.groupId),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        final canvasRect = tester.getRect(
          find.descendant(
            of: find.byType(MuscleHeatmap),
            matching: find.byType(AspectRatio),
          ),
        );
        expect(
          canvasRect.width / canvasRect.height,
          closeTo(kBodyW / kBodyH, 0.02),
          reason: 'Aspect ratio mismatch at $containerSize',
        );

        for (final groupId in targetGroups) {
          final region = muscleRegions.firstWhere((r) => r.groupId == groupId);
          final tapPoint = Offset(
            canvasRect.left +
                region.focus.dx * canvasRect.width / MuscleRegion.designSize.width,
            canvasRect.top +
                region.focus.dy *
                    canvasRect.height /
                    MuscleRegion.designSize.height,
          );
          await tester.tapAt(tapPoint);
          await tester.pump();
          expect(
            tapped.last,
            groupId,
            reason:
                'Expected $groupId tap hit inside $containerSize (canvas $canvasRect)',
          );
        }
      }
    },
  );

  testWidgets(
    'MuscleHeatmap renders male/female art and all 4 tones cleanly in light and dark themes',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 780));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      for (final theme in [AppTheme.light(), AppTheme.dark()]) {
        for (final sex in ['male', 'female']) {
          for (final tone in kHeatTones) {
            await tester.pumpWidget(
              MaterialApp(
                theme: theme,
                home: Scaffold(
                  body: Center(
                    child: SizedBox(
                      width: 336,
                      child: MuscleHeatmap(
                        scores: scores,
                        selectedRegionId: 'pectorals',
                        bodyArtSex: sex,
                        tone: tone,
                        showLegend: true,
                      ),
                    ),
                  ),
                ),
              ),
            );
            await tester.pump();
            expect(tester.takeException(), isNull);
          }
        }
      }
    },
  );

  testWidgets('BodyZoneArt and CalendarHeatmap render cleanly', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const BodyZoneArt(
                  muscles: ['chest'],
                  secondaryMuscles: ['triceps'],
                  height: 150,
                ),
                SizedBox(
                  width: 320,
                  child: CalendarHeatmap(
                    levels: List<int>.generate(84, (i) => i % 5),
                    firstDay: DateTime.utc(2026, 9, 1),
                    labels: true,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
