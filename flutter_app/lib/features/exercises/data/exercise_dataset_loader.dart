import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/exercise_template.dart';
import '../presentation/exercise_localization.dart';
import 'exercise_catalog.dart';

Map<String, TalktoFitExerciseMeta> _talktofitMetaCache =
    const <String, TalktoFitExerciseMeta>{};
Map<String, LegacyExerciseAlias> _legacyAliasesCache =
    const <String, LegacyExerciseAlias>{};

/// Synchronous access to loaded TalktoFit metadata (mistakes) keyed by clip ID.
Map<String, TalktoFitExerciseMeta> get talktofitExerciseMetaByClipId =>
    _talktofitMetaCache;

/// Synchronous access to loaded legacy `exercise-dataset:XXXX` aliases.
Map<String, LegacyExerciseAlias> get legacyExerciseAliases =>
    _legacyAliasesCache;

/// Builds a template lookup map that includes active TalktoFit exercises,
/// user-saved custom exercises, and legacy `exercise-dataset:XXXX` fallbacks so
/// historical workouts keep accurate muscles, names, 1RM, and 3D clips.
Map<String, ExerciseTemplate> buildExerciseLookup({
  required Iterable<ExerciseTemplate> datasetTemplates,
  required Iterable<ExerciseTemplate> savedTemplates,
  Map<String, LegacyExerciseAlias>? aliases,
}) {
  final effectiveAliases = aliases ?? _legacyAliasesCache;
  final map = <String, ExerciseTemplate>{
    for (final alias in effectiveAliases.values)
      alias.legacyId: alias.toFallbackTemplate(),
    for (final template in datasetTemplates) template.id: template,
    for (final template in savedTemplates) template.id: template,
  };
  return map;
}

class ExerciseDatasetLoader {
  const ExerciseDatasetLoader();

  Future<List<ExerciseTemplate>> load({AssetBundle? bundle}) async {
    final assetBundle = bundle ?? rootBundle;
    await loadExerciseNameTranslations(bundle: assetBundle);
    await _loadLegacyAliases(assetBundle);

    final raw = await assetBundle.loadString(
      'assets/exercises/data/talktofit_exercises.json',
    );
    final decoded = jsonDecode(raw);
    if (decoded is! List) throw const FormatException('3D 动作库 JSON 必须是数组');

    final templates = <ExerciseTemplate>[];
    final meta = <String, TalktoFitExerciseMeta>{};

    for (final item in decoded.whereType<Map>()) {
      final record = Map<String, dynamic>.from(item);
      final template = exerciseTemplateFromTalktoFit(record);
      if (template.name.trim().isEmpty) continue;
      templates.add(template);

      final clipId = (record['id'] as String? ?? '').trim();
      if (clipId.isNotEmpty) {
        final rawMistakes = record['mistakes'] as List<dynamic>? ?? const [];
        final mistakes = rawMistakes
            .whereType<Map>()
            .map(
              (m) => TalktoFitMistake.fromJson(Map<String, dynamic>.from(m)),
            )
            .where((m) => m.id.isNotEmpty)
            .toList(growable: false);
        meta[clipId] = TalktoFitExerciseMeta(
          clipId: clipId,
          mistakes: mistakes,
        );
      }
    }

    _talktofitMetaCache = Map<String, TalktoFitExerciseMeta>.unmodifiable(meta);
    return List<ExerciseTemplate>.unmodifiable(templates);
  }

  Future<void> _loadLegacyAliases(AssetBundle bundle) async {
    if (_legacyAliasesCache.isNotEmpty) return;
    try {
      final raw = await bundle.loadString(
        'assets/exercises/data/legacy_exercise_aliases.json',
      );
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return;
      final parsed = <String, LegacyExerciseAlias>{};
      for (final entry in decoded.entries) {
        final key = entry.key;
        final val = entry.value;
        if (key is String && val is Map) {
          parsed[key] = LegacyExerciseAlias.fromJson(
            key,
            Map<String, dynamic>.from(val),
          );
        }
      }
      _legacyAliasesCache = Map<String, LegacyExerciseAlias>.unmodifiable(
        parsed,
      );
    } on Object {
      // Optional asset in unit tests with custom bundles.
    }
  }
}

final exerciseDatasetProvider = FutureProvider<List<ExerciseTemplate>>(
  (ref) => const ExerciseDatasetLoader().load(),
);
