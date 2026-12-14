import 'package:flutter_test/flutter_test.dart';

import 'package:ironlog/core/models/exercise_template.dart';
import 'package:ironlog/features/exercises/domain/exercise_search.dart';
import 'package:ironlog/features/exercises/presentation/exercise_localization.dart';

ExerciseTemplate _ex({
  required String id,
  required String name,
  String? bodyPart,
  String? equipment,
  List<String> muscles = const <String>[],
}) {
  final now = DateTime.utc(2026, 12, 1);
  return ExerciseTemplate(
    id: id,
    name: name,
    bodyPart: bodyPart,
    equipment: equipment,
    targetMuscleIds: muscles,
    createdAt: now,
    updatedAt: now,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<ExerciseTemplate> catalog;

  setUp(() async {
    await loadExerciseNameTranslations();
    catalog = [
      _ex(
        id: 'exercise-dataset:0025',
        name: 'barbell bench press',
        bodyPart: 'chest',
        equipment: 'barbell',
        muscles: const ['pectorals', 'triceps'],
      ),
      _ex(
        id: 'exercise-dataset:0289',
        name: 'dumbbell bench press',
        bodyPart: 'chest',
        equipment: 'dumbbell',
        muscles: const ['pectorals', 'triceps'],
      ),
      _ex(
        id: 'exercise-dataset:0314',
        name: 'dumbbell incline bench press',
        bodyPart: 'chest',
        equipment: 'dumbbell',
        muscles: const ['pectorals', 'delts'],
      ),
      _ex(
        id: 'exercise-dataset:0238',
        name: 'cable straight arm pulldown',
        bodyPart: 'back',
        equipment: 'cable',
        muscles: const ['lats'],
      ),
      _ex(
        id: 'exercise-dataset:0203',
        name: 'cable rear delt row (with rope)',
        bodyPart: 'shoulders',
        equipment: 'cable',
        muscles: const ['delts'],
      ),
      _ex(
        id: 'exercise-dataset:0085',
        name: 'barbell romanian deadlift',
        bodyPart: 'upper legs',
        equipment: 'barbell',
        muscles: const ['glutes', 'hamstrings'],
      ),
      _ex(
        id: 'exercise-dataset:1409',
        name: 'barbell glute bridge',
        bodyPart: 'upper legs',
        equipment: 'barbell',
        muscles: const ['glutes'],
      ),
    ];
  });

  test('empty query preserves incoming ranking order', () {
    final result = searchExercises(candidates: catalog, query: '   ');
    expect(result.map((e) => e.id).toList(), catalog.map((e) => e.id).toList());
  });

  test('supports unordered multi-token queries', () {
    final result = searchExercises(candidates: catalog, query: '哑铃 上斜');
    expect(result, isNotEmpty);
    expect(result.first.id, 'exercise-dataset:0314');
  });

  test('supports Chinese semantic fitness queries and combined concepts', () {
    final chestDb = searchExercises(candidates: catalog, query: '哑铃练胸');
    expect(chestDb, isNotEmpty);
    expect(chestDb.first.equipment, 'dumbbell');
    expect(chestDb.first.bodyPart, 'chest');

    final lats = searchExercises(candidates: catalog, query: '练背');
    expect(lats.map((e) => e.id), contains('exercise-dataset:0238'));

    final rearDelt = searchExercises(candidates: catalog, query: '后束');
    expect(rearDelt.first.id, 'exercise-dataset:0203');

    final glute = searchExercises(candidates: catalog, query: '翘臀');
    expect(
      glute.map((e) => e.id),
      containsAll(['exercise-dataset:1409', 'exercise-dataset:0085']),
    );

    final rdl = searchExercises(candidates: catalog, query: 'rdl');
    expect(rdl.first.id, 'exercise-dataset:0085');
  });

  test('supports ordered Chinese subsequence and English fuzzy typos', () {
    final subseq = searchExercises(candidates: catalog, query: '直臂压');
    expect(subseq, isNotEmpty);
    expect(subseq.first.id, 'exercise-dataset:0238');

    final typo = searchExercises(candidates: catalog, query: 'benhc press');
    expect(typo, isNotEmpty);
    expect(
      typo.take(3).map((e) => e.name),
      contains('barbell bench press'),
    );
  });
}
