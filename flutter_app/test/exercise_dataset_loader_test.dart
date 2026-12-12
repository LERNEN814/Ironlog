import 'package:flutter_test/flutter_test.dart';

import 'package:ironlog/features/exercises/data/exercise_catalog.dart';

void main() {
  test('maps dataset metadata to stable IronLog fields', () {
    final template = exerciseTemplateFromDataset({
      'id': '0025',
      'name': 'barbell bench press',
      'category': 'chest',
      'equipment': 'barbell',
      'target': 'pectorals',
      'secondary_muscles': ['triceps', 'delts'],
      'instruction_steps': {
        'zh': ['平躺并推起杠铃。'],
      },
      'image': 'images/0025-EIeI8Vf.jpg',
      'gif_url': 'videos/0025-EIeI8Vf.gif',
      'attribution': '© Gym visual — https://gymvisual.com/',
    });

    expect(template.id, 'exercise-dataset:0025');
    expect(template.targetMuscleIds, ['pectorals', 'triceps', 'deltoids']);
    expect(template.mediaGifPath, 'assets/exercises/videos/0025-EIeI8Vf.gif');
    expect(template.instructionSteps.single, '平躺并推起杠铃。');
  });

  test('normalizes upstream body-part categories for the template editor', () {
    final template = exerciseTemplateFromDataset({
      'id': '0007',
      'name': 'alternate lateral pulldown',
      'category': 'back',
      'target': 'lats',
      'secondary_muscles': const ['biceps'],
    });

    expect(template.category, 'strength');
    expect(supportedExerciseCategories, contains(template.category));
  });
}
