// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../../core/models/exercise_template.dart';
import '../../../core/models/workout_session.dart';
import '../../exercises/data/exercise_catalog.dart';
import '../../exercises/data/exercise_dataset_loader.dart';

/// Deduplicates [templates] by non-empty ID while preserving first occurrence.
List<ExerciseTemplate> uniqueExerciseTemplatesById(
  Iterable<ExerciseTemplate> templates,
) {
  final byId = <String, ExerciseTemplate>{};
  for (final template in templates) {
    if (template.id.trim().isEmpty) continue;
    byId.putIfAbsent(template.id, () => template);
  }
  return byId.values.toList(growable: false);
}

/// Trims and deduplicates string identifiers, dropping blank entries.
List<String> uniqueNonEmptyIds(Iterable<String> values) {
  final unique = <String>{};
  for (final value in values) {
    final normalized = value.trim();
    if (normalized.isNotEmpty) unique.add(normalized);
  }
  return unique.toList(growable: false);
}

/// Orders [templates] according to persisted [order] IDs, appending remaining
/// templates sorted by creation timestamp.
List<ExerciseTemplate> orderExerciseTemplates(
  List<ExerciseTemplate> templates,
  List<String> order,
) {
  final byId = {
    for (final template in uniqueExerciseTemplatesById(templates))
      template.id: template,
  };
  final ordered = <ExerciseTemplate>[];
  for (final id in order) {
    final template = byId.remove(id);
    if (template != null) ordered.add(template);
  }
  final remaining = byId.values.toList()
    ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
  return [...ordered, ...remaining];
}

/// Filters [sessions] by optional [dateRange], [actionId], and target [muscleId].
List<WorkoutSession> filterWorkoutSessions({
  required List<WorkoutSession> sessions,
  required List<ExerciseTemplate> templates,
  DateTimeRange? dateRange,
  String? actionId,
  String? muscleId,
  Map<String, LegacyExerciseAlias>? legacyAliases,
}) {
  bool matchesDate(DateTime date) {
    if (dateRange == null) return true;
    final local = date.toLocal();
    final start = DateTime(
      dateRange.start.year,
      dateRange.start.month,
      dateRange.start.day,
    );
    final end = DateTime(
      dateRange.end.year,
      dateRange.end.month,
      dateRange.end.day,
      23,
      59,
      59,
      999,
    );
    return !local.isBefore(start) && !local.isAfter(end);
  }

  final targetCanonicalAction = actionId == null
      ? null
      : canonicalTalktoFitIdFor(actionId, aliases: legacyAliases);

  return sessions.where((session) {
    if (!matchesDate(session.startedAt)) return false;
    if (actionId != null &&
        session.sets.every(
          (set) =>
              set.exerciseId != actionId &&
              canonicalTalktoFitIdFor(
                    set.exerciseId,
                    aliases: legacyAliases,
                  ) !=
                  targetCanonicalAction,
        )) {
      return false;
    }
    if (muscleId != null) {
      final exerciseIds = <String>{
        for (final set in session.sets) ...[
          set.exerciseId,
          canonicalTalktoFitIdFor(set.exerciseId, aliases: legacyAliases),
        ],
      };
      final hasMuscle = templates.any(
        (template) =>
            (exerciseIds.contains(template.id) ||
                exerciseIds.contains(
                  canonicalTalktoFitIdFor(
                    template.id,
                    aliases: legacyAliases,
                  ),
                )) &&
            uniqueNonEmptyIds(template.targetMuscleIds).contains(muscleId),
      );
      if (!hasMuscle) return false;
    }
    return true;
  }).toList();
}
