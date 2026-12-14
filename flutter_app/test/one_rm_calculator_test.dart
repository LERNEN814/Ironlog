import 'package:flutter_test/flutter_test.dart';
import 'package:ironlog/core/models/domain_enums.dart';
import 'package:ironlog/core/models/exercise_set.dart';
import 'package:ironlog/core/models/workout_session.dart';
import 'package:ironlog/features/analytics/domain/one_rm_calculator.dart';
import 'package:ironlog/features/analytics/domain/personal_records.dart';

void main() {
  ExerciseSet makeSet({
    required String id,
    String exerciseId = 'bench',
    int setIndex = 0,
    int reps = 8,
    double weight = 80,
    WeightUnit unit = WeightUnit.kg,
    double? rpe,
    SetType setType = SetType.working,
    bool completed = true,
  }) {
    return ExerciseSet(
      id: id,
      exerciseId: exerciseId,
      setIndex: setIndex,
      reps: reps,
      weight: weight,
      unit: unit,
      rpe: rpe,
      setType: setType,
      completed: completed,
    );
  }

  WorkoutSession makeSession({
    required String id,
    required DateTime startedAt,
    required List<ExerciseSet> sets,
    String status = 'completed',
  }) {
    return WorkoutSession(
      id: id,
      startedAt: startedAt,
      endedAt: startedAt.add(const Duration(minutes: 45)),
      sets: sets,
      status: status,
    );
  }

  test('1x1 @ 100kg returns 100.0 across all formulas', () {
    for (final formula in OneRmFormula.values) {
      expect(
        OneRmCalculator.formulaKg(formula, 100.0, 1.0),
        closeTo(100.0, 1e-6),
      );
    }

    final session = makeSession(
      id: 's-1x1',
      startedAt: DateTime(2026, 3, 1),
      sets: [makeSet(id: '1', reps: 1, weight: 100)],
    );
    final estimate = OneRmCalculator.estimateSession(session, 'bench');
    expect(estimate, isNotNull);
    expect(estimate!.topSetWeightKg, 100.0);
    expect(estimate.topSetReps, 1);
    expect(estimate.qualifyingSetCount, 1);
    expect(estimate.singleSetCompositeKg, closeTo(100.0, 1e-6));
    expect(estimate.compositeKg, closeTo(100.0, 1e-6));
    expect(estimate.multiSetBonusKg, closeTo(0.0, 1e-6));
    expect(estimate.confidenceLowKg, closeTo(100.0, 1e-6));
    expect(estimate.confidenceHighKg, closeTo(100.0, 1e-6));
    expect(estimate.breakdown, hasLength(OneRmFormula.values.length));
    for (final item in estimate.breakdown) {
      expect(item.singleSetKg, closeTo(100.0, 1e-6));
      expect(item.adjustedKg, closeTo(100.0, 1e-6));
    }
  });

  test(
    'distinguishes 1x12 @ 80kg vs 5x12 @ 80kg with bounded multi-set bonus',
    () {
      final oneSetSession = makeSession(
        id: 's-1x12',
        startedAt: DateTime(2026, 3, 1),
        sets: [makeSet(id: 's1', reps: 12, weight: 80)],
      );
      final fiveSetSession = makeSession(
        id: 's-5x12',
        startedAt: DateTime(2026, 3, 2),
        sets: [
          for (var i = 0; i < 5; i++)
            makeSet(id: 'f$i', setIndex: i, reps: 12, weight: 80),
        ],
      );

      final single = OneRmCalculator.estimateSession(oneSetSession, 'bench');
      final multi = OneRmCalculator.estimateSession(fiveSetSession, 'bench');

      expect(single, isNotNull);
      expect(single!.qualifyingSetCount, 1);
      expect(single.multiSetBonusKg, closeTo(0.0, 1e-6));
      expect(single.compositeKg, closeTo(109.49, 0.1));

      expect(multi, isNotNull);
      expect(multi!.qualifyingSetCount, 5);
      expect(multi.compositeKg, closeTo(114.78, 0.1));
      expect(multi.multiSetBonusKg, closeTo(5.29, 0.1));
      expect(multi.multiSetBonusKg, greaterThan(4.5));
      expect(multi.confidenceLowKg, lessThanOrEqualTo(multi.compositeKg));
      expect(multi.confidenceHighKg, greaterThanOrEqualTo(multi.compositeKg));
    },
  );

  test(
    'legacy v1.0.5 set with unit lb yields identical kg 1RM without double conversion',
    () {
      final kgSession = makeSession(
        id: 's-kg',
        startedAt: DateTime(2026, 3, 1),
        sets: [
          makeSet(id: 'k1', reps: 8, weight: 80, unit: WeightUnit.kg),
        ],
      );
      final lbSession = makeSession(
        id: 's-lb',
        startedAt: DateTime(2026, 3, 1),
        sets: [
          makeSet(id: 'l1', reps: 8, weight: 80, unit: WeightUnit.lb),
        ],
      );

      final kgEstimate = OneRmCalculator.estimateSession(kgSession, 'bench');
      final lbEstimate = OneRmCalculator.estimateSession(lbSession, 'bench');

      expect(kgEstimate, isNotNull);
      expect(lbEstimate, isNotNull);
      expect(lbEstimate!.compositeKg, closeTo(kgEstimate!.compositeKg, 1e-6));
      expect(lbEstimate.topSetWeightKg, 80.0);
    },
  );

  test(
    'caps multi-set bonus at +3.0 reps for 10x12, clamps reps 35 to 30, returns null for warmup-only, and reconciles explicit RPE',
    () {
      // 10x12 @ 80kg: 1.45 * ln(10) = 3.3387 -> capped at +3.0 effective reps (rSustained = 15.0)
      final tenSetSession = makeSession(
        id: 's-10x12',
        startedAt: DateTime(2026, 3, 1),
        sets: [
          for (var i = 0; i < 10; i++)
            makeSet(id: 't$i', setIndex: i, reps: 12, weight: 80),
        ],
      );
      final tenSet = OneRmCalculator.estimateSession(tenSetSession, 'bench');
      expect(tenSet, isNotNull);
      expect(tenSet!.qualifyingSetCount, 10);

      final cappedSingle = makeSession(
        id: 's-1x15',
        startedAt: DateTime(2026, 3, 1),
        sets: [makeSet(id: 'c1', reps: 15, weight: 80)],
      );
      final expectedCapped = OneRmCalculator.estimateSession(
        cappedSingle,
        'bench',
      );
      expect(tenSet.compositeKg, closeTo(expectedCapped!.compositeKg, 1e-6));

      // reps: 35 clamps to 30 so Brzycki does not divide by zero
      final highRepSession = makeSession(
        id: 's-35',
        startedAt: DateTime(2026, 3, 1),
        sets: [makeSet(id: 'hr', reps: 35, weight: 60)],
      );
      final highRep = OneRmCalculator.estimateSession(highRepSession, 'bench');
      expect(highRep, isNotNull);
      expect(highRep!.compositeKg.isFinite, isTrue);
      final clamped30Session = makeSession(
        id: 's-30',
        startedAt: DateTime(2026, 3, 1),
        sets: [makeSet(id: 'c30', reps: 30, weight: 60)],
      );
      final clamped30 = OneRmCalculator.estimateSession(
        clamped30Session,
        'bench',
      );
      expect(highRep.compositeKg, closeTo(clamped30!.compositeKg, 1e-6));

      // Warmup-only (or uncompleted) session returns null
      final warmupOnlySession = makeSession(
        id: 's-warmup',
        startedAt: DateTime(2026, 3, 1),
        sets: [
          makeSet(id: 'w1', reps: 10, weight: 60, setType: SetType.warmup),
          makeSet(id: 'w2', reps: 8, weight: 80, completed: false),
        ],
      );
      expect(OneRmCalculator.estimateSession(warmupOnlySession, 'bench'), isNull);

      // Explicit RPE 7 on 5x12 @ 80kg: rirExplicit = 3.0, r1 = 15.0,
      // cappedBonus = 1.45 * ln(5) = 2.3337, deltaFinal = max(0, 2.3337 - 0.75 * 3.0) = 0.0837
      final rpeSession = makeSession(
        id: 's-rpe',
        startedAt: DateTime(2026, 3, 1),
        sets: [
          for (var i = 0; i < 5; i++)
            makeSet(id: 'r$i', setIndex: i, reps: 12, weight: 80, rpe: 7.0),
        ],
      );
      final rpeEstimate = OneRmCalculator.estimateSession(rpeSession, 'bench');
      expect(rpeEstimate, isNotNull);
      // Should be slightly above singleSetCompositeKg (at r1=15), NOT double-counted by +2.33 reps
      expect(rpeEstimate!.multiSetBonusKg, greaterThan(0.0));
      expect(rpeEstimate.multiSetBonusKg, lessThan(0.5));
    },
  );

  test('rep-range weights sum to 1.0 across all rep brackets', () {
    for (final reps in [1.0, 5.0, 5.1, 10.0, 10.1, 20.0]) {
      final weights = OneRmCalculator.formulaWeightsForReps(reps);
      expect(weights.keys, containsAll(OneRmFormula.values));
      final sum = weights.values.fold<double>(0.0, (a, b) => a + b);
      expect(sum, closeTo(1.0, 1e-9));
    }
  });

  test(
    'summarizeExercise tracks peak vs latest and detectNewOneRmPrs / detectNewWeightPrs behave accurately',
    () {
      final s1 = makeSession(
        id: 's1',
        startedAt: DateTime(2026, 1, 1),
        sets: [makeSet(id: 's1-1', exerciseId: 'bench', reps: 5, weight: 90)],
      );
      // Peak 1RM session (100x5 > 90x5 and > 102.5x1)
      final s2 = makeSession(
        id: 's2',
        startedAt: DateTime(2026, 1, 15),
        sets: [makeSet(id: 's2-1', exerciseId: 'bench', reps: 5, weight: 100)],
      );
      // Latest session: heavier single (102.5x1 -> Weight PR, lower e1RM than 100x5)
      final s3 = makeSession(
        id: 's3',
        startedAt: DateTime(2026, 2, 1),
        sets: [makeSet(id: 's3-1', exerciseId: 'bench', reps: 1, weight: 102.5)],
      );
      // Unsorted input & an active session that should be ignored by summarizeExercise
      final activeSession = makeSession(
        id: 's-active',
        startedAt: DateTime(2026, 2, 10),
        status: 'active',
        sets: [makeSet(id: 'sa-1', exerciseId: 'bench', reps: 10, weight: 150)],
      );

      final summary = OneRmCalculator.summarizeExercise(
        [s3, activeSession, s1, s2],
        'bench',
      );
      expect(summary, isNotNull);
      expect(summary!.exerciseId, 'bench');
      expect(summary.history.map((e) => e.sessionId), ['s1', 's2', 's3']);
      expect(summary.peak.sessionId, 's2');
      expect(summary.latest.sessionId, 's3');

      // s3 beats weight PR over [s1, s2], but does NOT beat 1RM PR over [s1, s2]
      final weightPrsOnS3 = detectNewWeightPrs(
        session: s3,
        priorSessions: [s1, s2],
      );
      final oneRmPrsOnS3 = detectNewOneRmPrs(
        session: s3,
        priorSessions: [s1, s2],
      );
      expect(weightPrsOnS3, {'bench'});
      expect(oneRmPrsOnS3, isEmpty);

      // Volume/rep PR session beats 1RM PR without beating absolute weight PR
      final s4 = makeSession(
        id: 's4',
        startedAt: DateTime(2026, 2, 5),
        sets: [
          for (var i = 0; i < 3; i++)
            makeSet(
              id: 's4-$i',
              exerciseId: 'bench',
              setIndex: i,
              reps: 8,
              weight: 100,
            ),
          makeSet(id: 's4-sq', exerciseId: 'squat', reps: 5, weight: 120),
        ],
      );
      final weightPrsOnS4 = detectNewWeightPrs(
        session: s4,
        priorSessions: [s1, s2, s3],
      );
      final oneRmPrsOnS4 = detectNewOneRmPrs(
        session: s4,
        priorSessions: [s1, s2, s3],
      );
      expect(weightPrsOnS4, {'squat'});
      expect(oneRmPrsOnS4.keys, containsAll(['bench', 'squat']));
      expect(oneRmPrsOnS4['bench']!.sessionId, 's4');
    },
  );

  test(
    'qualifying set filter enforces 0.90*wTop, 0.75*rTop, and ignores warmups/other exercises',
    () {
      final session = makeSession(
        id: 's-qual',
        startedAt: DateTime(2026, 3, 5),
        sets: [
          // Anchor: 100kg x 8
          makeSet(id: 'a', setIndex: 0, reps: 8, weight: 100),
          // Qualifying boundary: 90kg (0.90*100) x 6 (0.75*8)
          makeSet(id: 'q1', setIndex: 1, reps: 6, weight: 90),
          // Below weight threshold: 89.9kg x 8
          makeSet(id: 'nq-w', setIndex: 2, reps: 8, weight: 89.9),
          // Below rep threshold: 100kg x 5 (< 6)
          makeSet(id: 'nq-r', setIndex: 3, reps: 5, weight: 100),
          // Warmup and incomplete ignored
          makeSet(
            id: 'wu',
            setIndex: 4,
            reps: 8,
            weight: 100,
            setType: SetType.warmup,
          ),
          makeSet(
            id: 'inc',
            setIndex: 5,
            reps: 8,
            weight: 100,
            completed: false,
          ),
          // Different exercise ignored
          makeSet(
            id: 'other',
            exerciseId: 'squat',
            setIndex: 0,
            reps: 8,
            weight: 120,
          ),
          // Drop and failure sets ARE eligible
          makeSet(
            id: 'fail',
            setIndex: 6,
            reps: 7,
            weight: 95,
            setType: SetType.failure,
          ),
        ],
      );

      final estimate = OneRmCalculator.estimateSession(session, 'bench');
      expect(estimate, isNotNull);
      expect(estimate!.topSetWeightKg, 100.0);
      expect(estimate.topSetReps, 8);
      // Anchor + q1 + fail = 3 qualifying sets
      expect(estimate.qualifyingSetCount, 3);
    },
  );

  test('applies rep-range fatigue factor alpha for <=3 and 4..7 reps', () {
    final singleLow = OneRmCalculator.estimateSession(
      makeSession(
        id: 'low-1',
        startedAt: DateTime(2026, 3, 1),
        sets: [makeSet(id: '1', reps: 3, weight: 100)],
      ),
      'bench',
    )!;
    final multiLow = OneRmCalculator.estimateSession(
      makeSession(
        id: 'low-3',
        startedAt: DateTime(2026, 3, 2),
        sets: [
          for (var i = 0; i < 3; i++)
            makeSet(id: 'l$i', setIndex: i, reps: 3, weight: 100),
        ],
      ),
      'bench',
    )!;
    // rTop <= 3 -> alpha = 0.70, delta = 0.70 * 1.45 * ln(3) = 1.1151
    final expectedLowBonus = OneRmCalculator.estimateSession(
      makeSession(
        id: 'low-ref',
        startedAt: DateTime(2026, 3, 2),
        sets: [makeSet(id: 'lr', reps: 3, weight: 100, rpe: 10.0)],
      ),
      'bench',
    )!;
    expect(multiLow.qualifyingSetCount, 3);
    expect(multiLow.multiSetBonusKg, greaterThan(0.0));
    expect(multiLow.compositeKg, greaterThan(singleLow.compositeKg));
    expect(expectedLowBonus.multiSetBonusKg, closeTo(0.0, 1e-6));

    final multiMid = OneRmCalculator.estimateSession(
      makeSession(
        id: 'mid-3',
        startedAt: DateTime(2026, 3, 3),
        sets: [
          for (var i = 0; i < 3; i++)
            makeSet(id: 'm$i', setIndex: i, reps: 5, weight: 100),
        ],
      ),
      'bench',
    )!;
    // Verify 3x5 (alpha=0.85) adds more effective-rep bonus than 3x3 (alpha=0.70)
    expect(multiMid.qualifyingSetCount, 3);
    expect(multiMid.multiSetBonusKg, greaterThan(multiLow.multiSetBonusKg));
  });

  test('summarizeExercise returns null when no completed eligible sessions exist', () {
    final activeOnly = [
      makeSession(
        id: 'active',
        startedAt: DateTime(2026, 3, 1),
        status: 'active',
        sets: [makeSet(id: '1', reps: 5, weight: 100)],
      ),
      makeSession(
        id: 'warmup',
        startedAt: DateTime(2026, 3, 2),
        sets: [makeSet(id: '2', reps: 5, weight: 60, setType: SetType.warmup)],
      ),
    ];
    expect(OneRmCalculator.summarizeExercise(activeOnly, 'bench'), isNull);
  });

  test('isPerSideWeight doubles effectiveWeight, volume, PR, and 1RM estimates', () {
    final unilateral = makeSession(
      id: 'db-1',
      startedAt: DateTime(2026, 4, 1),
      sets: [
        const ExerciseSet(
          id: 'u1',
          exerciseId: 'db-press',
          setIndex: 0,
          reps: 10,
          weight: 22.5,
          completed: true,
          isPerSideWeight: true,
        ),
      ],
    );
    final totalLogged = makeSession(
      id: 'db-2',
      startedAt: DateTime(2026, 4, 1),
      sets: [
        const ExerciseSet(
          id: 't1',
          exerciseId: 'db-press',
          setIndex: 0,
          reps: 10,
          weight: 45.0,
          completed: true,
          isPerSideWeight: false,
        ),
      ],
    );

    expect(unilateral.sets.single.effectiveWeight, closeTo(45.0, 1e-6));
    expect(unilateral.totalVolume, closeTo(450.0, 1e-6));
    expect(personalRecordsByExercise([unilateral])['db-press'], closeTo(45.0, 1e-6));

    final uniEst = OneRmCalculator.estimateSession(unilateral, 'db-press')!;
    final totEst = OneRmCalculator.estimateSession(totalLogged, 'db-press')!;
    expect(uniEst.topSetWeightKg, closeTo(45.0, 1e-6));
    expect(uniEst.compositeKg, closeTo(totEst.compositeKg, 1e-6));
  });
}
