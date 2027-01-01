import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/export/platform_export_service.dart';
import '../../../core/models/domain_enums.dart';
import '../../../core/models/exercise_set.dart';
import '../../../core/models/exercise_template.dart';
import '../../../core/models/workout_session.dart';
import '../../../core/providers/export_providers.dart';
import '../../../core/providers/settings_providers.dart';
import '../../../core/settings/app_settings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../exercises/data/exercise_catalog.dart';
import '../../exercises/data/exercise_dataset_loader.dart';
import '../../exercises/presentation/exercise_localization.dart';
import '../../exercises/presentation/exercise_media_stage.dart';
import '../../heatmap/application/muscle_load_aggregator.dart';
import '../../heatmap/presentation/widgets/muscle_heatmap.dart';
import '../../workout/application/weight_utils.dart';

/// Computes normalized single-session muscle load scores (`0..1`) keyed by
/// IronLog canonical muscle IDs.
///
/// Falls back to completed-set counts when volume is zero (e.g. bodyweight
/// sessions) so the share poster heatmap always reflects stimulated muscles.
Map<String, double> computeSessionMuscleScores({
  required WorkoutSession session,
  required Map<String, ExerciseTemplate> exercisesById,
}) {
  final volumeScores = aggregateMuscleScores(
    sessions: [session],
    templates: exercisesById.values,
  );
  if (volumeScores.values.any((value) => value > 0)) return volumeScores;

  final completedSets = session.sets.where((set) => set.completed).toList();
  final sourceSets = completedSets.isNotEmpty ? completedSets : session.sets;
  final counts = <String, double>{};
  for (final set in sourceSets) {
    final targetIds =
        exercisesById[set.exerciseId]?.targetMuscleIds ?? const <String>[];
    if (targetIds.isEmpty) continue;
    final perMuscle = 1.0 / targetIds.length;
    for (final muscleId in targetIds) {
      counts[muscleId] = (counts[muscleId] ?? 0) + perMuscle;
    }
  }
  if (counts.isEmpty) return const <String, double>{};
  final maxCount = counts.values.reduce(math.max);
  if (maxCount <= 0) return const <String, double>{};
  return {
    for (final entry in counts.entries)
      entry.key: (entry.value / maxCount).clamp(0.0, 1.0).toDouble(),
  };
}

/// Long-poster widget rendering a completed workout in the same card language
/// as the calendar detail drawer, followed by a single-session muscle load
/// heatmap card.
class WorkoutSharePoster extends StatelessWidget {
  const WorkoutSharePoster({
    super.key,
    required this.session,
    required this.exercisesById,
    required this.weightUnit,
    required this.bodyArtSex,
    required this.heatmapTone,
  });

  final WorkoutSession session;
  final Map<String, ExerciseTemplate> exercisesById;
  final WeightUnit weightUnit;
  final String bodyArtSex;
  final String heatmapTone;

  static const double logicalWidth = 400;
  static const double exerciseIconSize = 46;

  static const List<String> _weekdaysZh = <String>[
    '周一',
    '周二',
    '周三',
    '周四',
    '周五',
    '周六',
    '周日',
  ];

  List<String> _orderedExerciseIds() {
    final ordered = <String>[];
    final seen = <String>{};
    for (final id in session.exerciseOrder) {
      if (id.trim().isNotEmpty && seen.add(id)) {
        ordered.add(id);
      }
    }
    for (final set in session.sets) {
      if (set.exerciseId.trim().isNotEmpty && seen.add(set.exerciseId)) {
        ordered.add(set.exerciseId);
      }
    }
    return ordered;
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final localStart = session.startedAt.toLocal();
    final weekday = _weekdaysZh[(localStart.weekday - 1).clamp(0, 6)];
    final dateText = DateFormat('yyyy年M月d日').format(localStart);
    final timeText = DateFormat('HH:mm').format(localStart);

    final durationMinutes = session.endedAt
        ?.difference(session.startedAt)
        .inMinutes
        .clamp(1, 600);

    final setsByExercise = <String, List<ExerciseSet>>{};
    for (final set in session.sets) {
      setsByExercise.putIfAbsent(set.exerciseId, () => []).add(set);
    }
    final orderedIds = _orderedExerciseIds();
    final completedSetsCount = session.sets.where((s) => s.completed).length;
    final totalSetsCount =
        completedSetsCount > 0 ? completedSetsCount : session.sets.length;

    final sessionScores = computeSessionMuscleScores(
      session: session,
      exercisesById: exercisesById,
    );
    final rankedMuscles = sessionScores.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final cardFill = isDark
        ? colors.cardSurface.withValues(alpha: 0.96)
        : colors.cardSurface;

    return Container(
      width: logicalWidth,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: isDark
              ? [const Color(0xFF101521), const Color(0xFF0A0D14)]
              : [const Color(0xFFF6F7FB), const Color(0xFFECEFF6)],
        ),
      ),
      padding: const EdgeInsets.fromLTRB(18, 22, 18, 22),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header banner
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: colors.accent.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: colors.accent.withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.fitness_center_rounded,
                      size: 14,
                      color: colors.accent,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      'IronLog',
                      style: AppTypography.label.copyWith(
                        color: colors.accent,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.4,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              Text(
                '$dateText · $weekday',
                style: AppTypography.caption.copyWith(
                  color: colors.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Summary card
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: cardFill,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: colors.cardBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('训练记录分享', style: AppTypography.sectionTitle),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _PosterPill(label: timeText, color: colors.textSecondary),
                    if (durationMinutes != null)
                      _PosterPill(
                        label: '$durationMinutes 分钟',
                        color: colors.textSecondary,
                      ),
                    _PosterPill(
                      label: '${orderedIds.length} 动作 · $totalSetsCount 组',
                      color: colors.recoveryLow,
                    ),
                    _PosterPill(
                      label:
                          '总容量 ${formatVolumeLabel(session.totalVolume, weightUnit)}',
                      color: colors.accent,
                    ),
                    if (session.sleepQuality != null)
                      _PosterPill(
                        label: '睡 ${session.sleepQuality}',
                        color: colors.recoveryLow,
                      ),
                    if (session.energyLevel != null)
                      _PosterPill(
                        label: '精 ${session.energyLevel}',
                        color: colors.accent,
                      ),
                  ],
                ),
                if (session.notes != null &&
                    session.notes!.trim().isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    session.notes!.trim(),
                    style: AppTypography.caption.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          // Exercise cards in drawer style
          for (var i = 0; i < orderedIds.length; i++) ...[
            if (i > 0) const SizedBox(height: 10),
            _PosterExerciseCard(
              exerciseId: orderedIds[i],
              template: exercisesById[orderedIds[i]],
              sets: List<ExerciseSet>.of(
                setsByExercise[orderedIds[i]] ?? const <ExerciseSet>[],
              )..sort((a, b) => a.setIndex.compareTo(b.setIndex)),
              weightUnit: weightUnit,
              colors: colors,
              cardFill: cardFill,
            ),
          ],
          const SizedBox(height: 14),
          // Single-session muscle load heatmap card
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: cardFill,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: colors.cardBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.local_fire_department_rounded,
                      size: 18,
                      color: colors.accent,
                    ),
                    const SizedBox(width: 6),
                    Text('本次训练肌肉负荷', style: AppTypography.cardTitle),
                  ],
                ),
                const SizedBox(height: 10),
                MuscleHeatmap(
                  key: const Key('share-poster-muscle-heatmap'),
                  scores: sessionScores,
                  bodyArtSex: bodyArtSex,
                  tone: heatmapTone,
                  showViewLabels: false,
                  showLegend: true,
                ),
                if (rankedMuscles.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final entry in rankedMuscles.take(6))
                        _PosterPill(
                          label:
                              '${localizedMuscleName(entry.key)} ${(entry.value * 100).round()}%',
                          color: entry.value >= 0.7
                              ? colors.accent
                              : colors.textSecondary,
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
          Center(
            child: Text(
              'IronLog · 力量训练记录与肌群负荷分析',
              style: AppTypography.label.copyWith(
                color: colors.textSecondary.withValues(alpha: 0.8),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PosterExerciseCard extends StatelessWidget {
  const _PosterExerciseCard({
    required this.exerciseId,
    required this.template,
    required this.sets,
    required this.weightUnit,
    required this.colors,
    required this.cardFill,
  });

  final String exerciseId;
  final ExerciseTemplate? template;
  final List<ExerciseSet> sets;
  final WeightUnit weightUnit;
  final AppColors colors;
  final Color cardFill;

  @override
  Widget build(BuildContext context) {
    final activeSets = sets.where((set) => set.completed).toList();
    final displaySets = activeSets.isNotEmpty ? activeSets : sets;
    final volume = displaySets.fold<double>(0, (sum, s) => sum + s.volume);
    final maxWeight = displaySets.fold<double>(
      0,
      (best, s) => s.effectiveWeight > best ? s.effectiveWeight : best,
    );
    final usesPerSide = displaySets.any((s) => s.isPerSideWeight);
    final title = template != null
        ? localizedExerciseName(template!.name)
        : exerciseId;
    final subtitle = template == null
        ? ''
        : [
            localizedEquipment(template!.equipment),
            localizedMuscleNames(template!.targetMuscleIds),
          ].where((part) => part.isNotEmpty).join(' · ');

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cardFill,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (template != null)
                ExerciseMediaStage(
                  exercise: template!,
                  animate: false,
                  show3dBadge: false,
                  size: WorkoutSharePoster.exerciseIconSize,
                )
              else
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: colors.accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.fitness_center_rounded,
                    size: 20,
                    color: colors.accent,
                  ),
                ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodyStrong,
                    ),
                    if (subtitle.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.caption.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              _PosterPill(
                label: '${displaySets.length} 组',
                color: colors.textSecondary,
              ),
              _PosterPill(
                label: '最高 ${formatWeightLabel(maxWeight, weightUnit)}',
                color: colors.accent,
              ),
              _PosterPill(
                label: '容量 ${formatVolumeLabel(volume, weightUnit)}',
                color: colors.recoveryLow,
              ),
              if (usesPerSide)
                _PosterPill(label: '单边 ×2', color: colors.recoveryMid),
            ],
          ),
          if (displaySets.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              displaySets
                  .map((s) {
                    final display = kgToDisplayWeight(s.weight, weightUnit);
                    final weightText =
                        (display - display.roundToDouble()).abs() < 0.05
                        ? display.round().toString()
                        : display.toStringAsFixed(1);
                    return '$weightText${s.isPerSideWeight ? '(单边)' : ''}×${s.reps}';
                  })
                  .join('  ·  '),
              style: AppTypography.tabularNumbers(
                AppTypography.caption.copyWith(color: colors.textSecondary),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _PosterPill extends StatelessWidget {
  const _PosterPill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: AppTypography.tabularNumbers(
          AppTypography.label.copyWith(color: color),
        ),
      ),
    );
  }
}

/// Renders [WorkoutSharePoster] off-screen at full unbounded height, encodes it
/// to PNG, saves it directly to the device gallery (`Pictures/IronLog`), and
/// returns the [PlatformFileSaveResult].
Future<PlatformFileSaveResult> captureAndSaveWorkoutPoster({
  required BuildContext context,
  required WidgetRef ref,
  required WorkoutSession session,
  required Map<String, ExerciseTemplate> exercisesById,
  required WeightUnit weightUnit,
}) async {
  final settings =
      ref.read(appSettingsProvider).valueOrNull ?? AppSettings.defaults;
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) {
    return const PlatformFileSaveResult(
      status: PlatformFileSaveStatus.failed,
      errorMessage: '无法创建图片渲染层',
    );
  }

  final theme = Theme.of(context);
  final mediaQuery = MediaQuery.of(context);
  final dpr = mediaQuery.devicePixelRatio;

  // Precache every bundled 3D keyframe thumbnail referenced by this session
  // using the exact ResizeImage key that ExerciseMediaStage renders so the
  // offscreen RepaintBoundary paints crisp icons on the very first capture.
  final thumbPaths = <String>{};
  for (final id in {
    ...session.exerciseOrder,
    ...session.sets.map((s) => s.exerciseId),
  }) {
    final template = exercisesById[id];
    if (template == null) continue;
    final path = talktofitThumbAssetPath(
      template,
      legacyAliases: legacyExerciseAliases,
    );
    if (path != null) thumbPaths.add(path);
  }
  await Future.wait([
    for (final path in thumbPaths)
      precacheImage(
        ExerciseMediaStage.thumbnailImageProvider(
          path,
          size: WorkoutSharePoster.exerciseIconSize,
          devicePixelRatio: dpr,
        ),
        context,
        onError: (_, _) {},
      ),
  ]);
  if (!context.mounted) {
    return const PlatformFileSaveResult(
      status: PlatformFileSaveStatus.cancelled,
    );
  }

  final boundaryKey = GlobalKey();

  final entry = OverlayEntry(
    builder: (_) => Positioned(
      left: -10000,
      top: 0,
      child: IgnorePointer(
        child: MediaQuery(
          data: mediaQuery.copyWith(
            size: const Size(WorkoutSharePoster.logicalWidth, 2400),
            textScaler: TextScaler.noScaling,
          ),
          child: Theme(
            data: theme,
            child: Material(
              type: MaterialType.transparency,
              child: RepaintBoundary(
                key: boundaryKey,
                child: WorkoutSharePoster(
                  session: session,
                  exercisesById: exercisesById,
                  weightUnit: weightUnit,
                  bodyArtSex: settings.bodyArtSex,
                  heatmapTone: settings.heatmapTone,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  overlay.insert(entry);
  try {
    // Allow two frames for layout + SVG/image painting to settle.
    await _waitForNextFrame();
    await _waitForNextFrame();

    final renderObject = boundaryKey.currentContext?.findRenderObject();
    if (renderObject is! RenderRepaintBoundary) {
      return const PlatformFileSaveResult(
        status: PlatformFileSaveStatus.failed,
        errorMessage: '海报渲染节点未就绪',
      );
    }

    final logicalHeight = renderObject.size.height;
    // Guard against exceeding typical mobile GPU max texture height (8192px)
    // when a workout has many exercises.
    final pixelRatio = logicalHeight > 0
        ? math.min(2.5, 7600.0 / logicalHeight).clamp(1.25, 2.5)
        : 2.0;

    final image = await renderObject.toImage(pixelRatio: pixelRatio);
    ByteData? byteData;
    try {
      byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    } finally {
      image.dispose();
    }

    if (byteData == null || byteData.lengthInBytes == 0) {
      return const PlatformFileSaveResult(
        status: PlatformFileSaveStatus.failed,
        errorMessage: '图片编码失败',
      );
    }

    final pngBytes = byteData.buffer.asUint8List(
      byteData.offsetInBytes,
      byteData.lengthInBytes,
    );
    final stamp = DateFormat('yyyyMMdd-HHmm').format(session.startedAt.toLocal());
    final fileName = 'ironlog-workout-$stamp.png';

    return await ref
        .read(platformExportServiceProvider)
        .saveImageToGallery(bytes: pngBytes, fileName: fileName);
  } on Object catch (e) {
    return PlatformFileSaveResult(
      status: PlatformFileSaveStatus.failed,
      errorMessage: '$e',
    );
  } finally {
    entry.remove();
  }
}

Future<void> _waitForNextFrame() {
  final completer = Completer<void>();
  WidgetsBinding.instance.scheduleFrame();
  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!completer.isCompleted) completer.complete();
  });
  return completer.future;
}
