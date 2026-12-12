import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/exercise_template.dart';
import '../presentation/exercise_localization.dart';
import 'exercise_catalog.dart';

class ExerciseDatasetLoader {
  const ExerciseDatasetLoader();

  Future<List<ExerciseTemplate>> load() async {
    await loadExerciseNameTranslations();
    final raw = await rootBundle.loadString(
      'assets/exercises/data/exercises.json',
    );
    final decoded = jsonDecode(raw);
    if (decoded is! List) throw const FormatException('动作库 JSON 必须是数组');
    return decoded
        .whereType<Map>()
        .map(
          (record) =>
              exerciseTemplateFromDataset(Map<String, dynamic>.from(record)),
        )
        .where((exercise) => exercise.name.trim().isNotEmpty)
        .toList(growable: false);
  }
}

final exerciseDatasetProvider = FutureProvider<List<ExerciseTemplate>>(
  (ref) => const ExerciseDatasetLoader().load(),
);
