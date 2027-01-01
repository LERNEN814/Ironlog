import 'dart:convert';
import 'dart:isolate';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/exercise_template.dart';
import '../../heatmap/domain/ironlog_muscle_mapping.dart';
import '../presentation/exercise_localization.dart';
import 'exercise_catalog.dart';

Map<String, TalktoFitExerciseMeta> _talktofitMetaCache =
    const <String, TalktoFitExerciseMeta>{};
Map<String, LegacyExerciseAlias> _legacyAliasesCache =
    const <String, LegacyExerciseAlias>{};

/// Synchronous access to loaded TalktoFit metadata (mistakes & muscle shares)
/// keyed by clip ID.
Map<String, TalktoFitExerciseMeta> get talktofitExerciseMetaByClipId =>
    _talktofitMetaCache;

/// Synchronous access to loaded legacy `exercise-dataset:XXXX` aliases.
Map<String, LegacyExerciseAlias> get legacyExerciseAliases =>
    _legacyAliasesCache;

/// Maps a legacy `exercise-dataset:XXXX` ID to its canonical `talktofit:<clipId>`
/// ID when an alias exists; otherwise returns [exerciseId] unchanged.
String canonicalTalktoFitIdFor(
  String exerciseId, {
  Map<String, LegacyExerciseAlias>? aliases,
}) {
  final effectiveAliases = aliases ?? _legacyAliasesCache;
  final alias = effectiveAliases[exerciseId];
  final talktofitId = alias?.talktofitId?.trim();
  if (talktofitId != null && talktofitId.isNotEmpty) {
    return 'talktofit:$talktofitId';
  }
  return exerciseId;
}

/// Expands [pinnedIds] to include both raw stored IDs and their canonical
/// `talktofit:<clipId>` equivalents so pin badges stay consistent across tabs
/// after legacy exercise migration.
Set<String> canonicalPinnedIds(
  Iterable<String> pinnedIds, {
  Map<String, LegacyExerciseAlias>? aliases,
}) => <String>{
  for (final id in pinnedIds) ...[
    id,
    canonicalTalktoFitIdFor(id, aliases: aliases),
  ],
};

/// Merges [dataset] and [saved] templates for **browsing and picking**
/// (`ExerciseExplorerPage`, `WorkoutSetupPage`, swap/add sheets).
///
/// When the 680-exercise TalktoFit catalog is loaded, retired legacy
/// `exercise-dataset:*` templates and any aliased historical IDs (such as
/// unlocalized imported `custom-*` cardio/strength duplicates mapped in
/// `legacy_exercise_aliases.json`) saved from older versions are excluded from
/// browse/pick lists so users only see the unified 3D catalog plus their own
/// unmapped custom exercises. Historical sessions remain fully resolvable via
/// [buildExerciseLookup].
List<ExerciseTemplate> mergeBrowsableExercises({
  required Iterable<ExerciseTemplate> dataset,
  required Iterable<ExerciseTemplate> saved,
  Map<String, LegacyExerciseAlias>? aliases,
}) {
  final effectiveAliases = aliases ?? _legacyAliasesCache;
  final datasetList = dataset.toList(growable: false);
  final hasTalktoFitCatalog = datasetList.any(
    (e) => e.id.startsWith('talktofit:'),
  );
  final byId = <String, ExerciseTemplate>{
    for (final exercise in datasetList) exercise.id: exercise,
  };
  for (final exercise in saved) {
    final canonicalId = canonicalTalktoFitIdFor(
      exercise.id,
      aliases: effectiveAliases,
    );
    if (hasTalktoFitCatalog &&
        (exercise.id.startsWith('exercise-dataset:') ||
            canonicalId != exercise.id)) {
      continue;
    }
    byId[exercise.id] = exercise;
  }
  return byId.values.toList(growable: false);
}

/// Canonicalizes a user's saved library list (`过去使用过的动作`), upgrading
/// retired `exercise-dataset:*` and aliased legacy entries to their matching
/// `talktofit:*` templates from [dataset] while keeping genuine unmapped
/// custom exercises intact.
List<ExerciseTemplate> canonicalizeLibraryExercises({
  required Iterable<ExerciseTemplate> dataset,
  required Iterable<ExerciseTemplate> saved,
  Map<String, LegacyExerciseAlias>? aliases,
}) {
  final effectiveAliases = aliases ?? _legacyAliasesCache;
  final datasetById = <String, ExerciseTemplate>{
    for (final e in dataset) e.id: e,
  };
  final hasTalktoFitCatalog = datasetById.keys.any(
    (id) => id.startsWith('talktofit:'),
  );
  final result = <String, ExerciseTemplate>{};
  for (final exercise in saved) {
    final canonicalId = canonicalTalktoFitIdFor(
      exercise.id,
      aliases: effectiveAliases,
    );
    if (hasTalktoFitCatalog &&
        (exercise.id.startsWith('exercise-dataset:') ||
            canonicalId != exercise.id)) {
      final replacement = datasetById[canonicalId];
      if (replacement != null) {
        result[replacement.id] = replacement;
      }
      continue;
    }
    result[exercise.id] = exercise;
  }
  return result.values.toList(growable: false);
}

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

class _ParsedDatasetPayload {
  const _ParsedDatasetPayload({
    required this.templates,
    required this.meta,
    required this.aliases,
  });

  final List<ExerciseTemplate> templates;
  final Map<String, TalktoFitExerciseMeta> meta;
  final Map<String, LegacyExerciseAlias>? aliases;
}

_ParsedDatasetPayload _parseDatasetInIsolate(
  String exercisesRaw,
  String? aliasesRaw,
) {
  final decoded = jsonDecode(exercisesRaw);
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

      final rawShares = record['muscle_shares'] as List<dynamic>? ?? const [];
      final shares = <String, double>{};
      for (final entry in rawShares.whereType<Map>()) {
        final name = (entry['name'] as String? ?? '').trim();
        final rawShare = entry['share'];
        if (name.isEmpty || rawShare is! num) continue;
        final normalizedAlias =
            exerciseMuscleAliases[name.toLowerCase()] ?? name.toLowerCase();
        final gymId = toGymManeMuscleId(normalizedAlias);
        if (gymId == null) continue;
        final value = rawShare.toDouble().clamp(0.05, 1.0);
        final prev = shares[gymId] ?? 0.0;
        if (value > prev) {
          shares[gymId] = value;
        }
      }

      meta[clipId] = TalktoFitExerciseMeta(
        clipId: clipId,
        mistakes: mistakes,
        muscleShares: Map<String, double>.unmodifiable(shares),
      );
    }
  }

  Map<String, LegacyExerciseAlias>? aliases;
  if (aliasesRaw != null && aliasesRaw.isNotEmpty) {
    final decodedAliases = jsonDecode(aliasesRaw);
    if (decodedAliases is Map) {
      final parsed = <String, LegacyExerciseAlias>{};
      for (final entry in decodedAliases.entries) {
        final key = entry.key;
        final val = entry.value;
        if (key is String && val is Map) {
          parsed[key] = LegacyExerciseAlias.fromJson(
            key,
            Map<String, dynamic>.from(val),
          );
        }
      }
      aliases = Map<String, LegacyExerciseAlias>.unmodifiable(parsed);
    }
  }

  return _ParsedDatasetPayload(
    templates: List<ExerciseTemplate>.unmodifiable(templates),
    meta: Map<String, TalktoFitExerciseMeta>.unmodifiable(meta),
    aliases: aliases,
  );
}

class ExerciseDatasetLoader {
  const ExerciseDatasetLoader();

  Future<List<ExerciseTemplate>> load({AssetBundle? bundle}) async {
    final assetBundle = bundle ?? rootBundle;
    final needAliases = _legacyAliasesCache.isEmpty;

    final results = await Future.wait<Object?>([
      loadExerciseNameTranslations(bundle: assetBundle),
      assetBundle.loadString('assets/exercises/data/talktofit_exercises.json'),
      if (needAliases)
        assetBundle
            .loadString('assets/exercises/data/legacy_exercise_aliases.json')
            .then<String?>((v) => v)
            .catchError((Object _) => null)
      else
        Future<String?>.value(null),
    ]);

    final rawExercises = results[1]! as String;
    final rawAliases = results[2] as String?;

    // Offload heavy JSON decoding to a background isolate on native mobile
    // builds while keeping web / custom test bundles zero-overhead.
    final _ParsedDatasetPayload payload;
    if (!kIsWeb && bundle == null) {
      payload = await Isolate.run(
        () => _parseDatasetInIsolate(rawExercises, rawAliases),
      );
    } else {
      payload = _parseDatasetInIsolate(rawExercises, rawAliases);
    }

    _talktofitMetaCache = payload.meta;
    if (payload.aliases != null) {
      _legacyAliasesCache = payload.aliases!;
    }
    return payload.templates;
  }
}

final exerciseDatasetProvider = FutureProvider<List<ExerciseTemplate>>(
  (ref) => const ExerciseDatasetLoader().load(),
);
