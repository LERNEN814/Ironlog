// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/domain_enums.dart';
import '../../../core/models/exercise_template.dart';
import '../../../core/models/workout_session.dart';
import '../../../core/providers/repository_providers.dart';
import '../../../core/providers/settings_providers.dart';
import '../../../core/settings/app_settings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/ui/glass/glass_card.dart';
import '../../../core/ui/glass/glass_sheet.dart';
import '../../analytics/domain/one_rm_calculator.dart';
import '../../heatmap/domain/ironlog_muscle_mapping.dart';
import '../../heatmap/presentation/gymmane/body_art.dart';
import '../../heatmap/presentation/gymmane/body_map.dart';
import '../data/exercise_catalog.dart';
import '../data/exercise_dataset_loader.dart';
import 'exercise_localization.dart';
import 'exercise_media_stage.dart';

const String _defaultMediaAttribution = talktofitAttribution;
const double _kgToLb = 2.2046226218;

/// Presents the Liquid Glass detail sheet for [exercise], featuring a white
/// studio GIF stage, target/secondary muscle preview, instruction steps,
/// 1RM summary, pin toggle, optional workout-add CTA, and attribution.
Future<void> showExerciseDetailSheet({
  required BuildContext context,
  required ExerciseTemplate exercise,
  VoidCallback? onAddToWorkout,
}) {
  return showIronGlassSheet<void>(
    context: context,
    builder: (sheetContext) => _ExerciseDetailSheetBody(
      exercise: exercise,
      onAddToWorkout: onAddToWorkout,
    ),
  );
}

class _ExerciseDetailSheetBody extends ConsumerWidget {
  const _ExerciseDetailSheetBody({required this.exercise, this.onAddToWorkout});

  final ExerciseTemplate exercise;
  final VoidCallback? onAddToWorkout;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AppColors.of(context);
    final settings =
        ref.watch(appSettingsProvider).valueOrNull ?? AppSettings.defaults;
    final sessions =
        ref.watch(workoutSessionsProvider).valueOrNull ??
        const <WorkoutSession>[];

    final isPinned = canonicalPinnedIds(
      settings.pinnedExerciseIds,
    ).contains(exercise.id);
    final localizedName = localizedExerciseName(exercise.name);
    final showRawName =
        localizedName.trim().toLowerCase() !=
        exercise.name.trim().toLowerCase();
    final equipmentLabel = localizedEquipment(exercise.equipment);
    final bodyPartRaw = exercise.bodyPart?.trim();
    final bodyPartLabel = bodyPartRaw != null && bodyPartRaw.isNotEmpty
        ? localizedBodyPartName(bodyPartRaw)
        : null;
    final attribution = exercise.attribution?.trim().isNotEmpty == true
        ? exercise.attribution!.trim()
        : _defaultMediaAttribution;
    final has3dClip =
        extractTalktoFitClipId(
          exercise,
          legacyAliases: legacyExerciseAliases,
        ) !=
        null;

    final oneRmSummary = OneRmCalculator.summarizeExercise(
      sessions,
      exercise.id,
    );
    final mappedMuscles = mapExerciseTargetMuscles(exercise.targetMuscleIds);
    final hasMappedMuscles =
        mappedMuscles.primary.isNotEmpty || mappedMuscles.secondary.isNotEmpty;
    final maxSheetHeight = MediaQuery.sizeOf(context).height * 0.84;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxSheetHeight),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 6, 18, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(localizedName, style: AppTypography.sectionTitle),
                      if (showRawName) ...[
                        const SizedBox(height: 2),
                        Text(
                          exercise.name,
                          style: AppTypography.caption.copyWith(
                            color: colors.textSecondary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  key: const Key('exercise-detail-pin-button'),
                  tooltip: isPinned ? '取消置顶' : '置顶为常用动作',
                  onPressed: () async {
                    HapticFeedback.selectionClick();
                    final current =
                        ref.read(appSettingsProvider).valueOrNull ??
                        AppSettings.defaults;
                    await ref
                        .read(appSettingsProvider.notifier)
                        .togglePinnedExercise(current, exercise.id);
                  },
                  icon: Icon(
                    isPinned ? Icons.push_pin_rounded : Icons.push_pin_outlined,
                    color: isPinned ? colors.accent : colors.textSecondary,
                  ),
                ),
                IconButton(
                  tooltip: '关闭',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: Icon(Icons.close_rounded, color: colors.textSecondary),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (has3dClip)
              ExerciseMediaStage(
                exercise: exercise,
                animate: true,
                size: 276,
              )
            else
              Center(
                child: ExerciseMediaStage(
                  exercise: exercise,
                  animate: true,
                  size: 220,
                ),
              ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _InfoPill(
                  icon: Icons.fitness_center_rounded,
                  label: equipmentLabel,
                  accent: colors.accent,
                ),
                if (bodyPartLabel != null)
                  _InfoPill(
                    icon: Icons.accessibility_new_rounded,
                    label: bodyPartLabel,
                    accent: colors.recoveryLow,
                  ),
                if (isPinned)
                  _InfoPill(
                    icon: Icons.push_pin_rounded,
                    label: '已置顶',
                    accent: colors.accent,
                  ),
              ],
            ),
            if (exercise.targetMuscleIds.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text('目标与辅助肌群', style: AppTypography.cardTitle),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (var i = 0; i < exercise.targetMuscleIds.length; i++)
                    _MuscleChip(
                      label: localizedMuscleName(exercise.targetMuscleIds[i]),
                      isPrimary: i == 0,
                    ),
                ],
              ),
              if (hasMappedMuscles) ...[
                const SizedBox(height: 12),
                GlassCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 14,
                  ),
                  borderRadius: BorderRadius.circular(18),
                  child: Center(
                    child: BodyZoneArt(
                      muscles: mappedMuscles.primary,
                      secondaryMuscles: mappedMuscles.secondary,
                      height: 168,
                      tone: settings.heatmapTone,
                      art: bodyArtFor(settings.bodyArtSex),
                    ),
                  ),
                ),
              ],
            ],
            const SizedBox(height: 16),
            _OneRmMiniCard(
              summary: oneRmSummary,
              weightUnit: settings.weightUnit,
            ),
            if (exercise.instructionSteps.isNotEmpty || !has3dClip) ...[
              const SizedBox(height: 16),
              Text('动作说明', style: AppTypography.cardTitle),
              const SizedBox(height: 8),
              if (exercise.instructionSteps.isEmpty)
                Text(
                  '暂无动作说明',
                  style: AppTypography.body.copyWith(color: colors.textSecondary),
                )
              else
                for (var i = 0; i < exercise.instructionSteps.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 22,
                          height: 22,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: colors.accent.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '${i + 1}',
                            style: AppTypography.tabularNumbers(
                              AppTypography.label.copyWith(color: colors.accent),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            exercise.instructionSteps[i],
                            style: AppTypography.body,
                          ),
                        ),
                      ],
                    ),
                  ),
            ],
            if (onAddToWorkout != null) ...[
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: () {
                  HapticFeedback.selectionClick();
                  Navigator.of(context).pop();
                  onAddToWorkout!.call();
                },
                icon: const Icon(Icons.add_rounded),
                label: const Text('加入本次训练'),
                style: FilledButton.styleFrom(
                  backgroundColor: colors.accent,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 12),
            Text(
              attribution,
              textAlign: TextAlign.center,
              style: AppTypography.caption.copyWith(
                color: colors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoPill extends StatelessWidget {
  const _InfoPill({
    required this.icon,
    required this.label,
    required this.accent,
  });

  final IconData icon;
  final String label;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: accent.withValues(alpha: 0.28)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: accent),
            const SizedBox(width: 5),
            Text(
              label,
              style: AppTypography.caption.copyWith(
                color: colors.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MuscleChip extends StatelessWidget {
  const _MuscleChip({required this.label, required this.isPrimary});

  final String label;
  final bool isPrimary;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final chipColor = isPrimary ? colors.accent : colors.textSecondary;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: chipColor.withValues(alpha: isPrimary ? 0.16 : 0.10),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        child: Text(
          isPrimary ? '主肌群 · $label' : '辅助 · $label',
          style: AppTypography.caption.copyWith(
            color: isPrimary ? colors.accent : colors.textSecondary,
            fontWeight: isPrimary ? FontWeight.w600 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

class _OneRmMiniCard extends StatelessWidget {
  const _OneRmMiniCard({required this.summary, required this.weightUnit});

  final ExerciseOneRmSummary? summary;
  final WeightUnit weightUnit;

  String _formatWeight(double kg) {
    final value = weightUnit == WeightUnit.lb ? kg * _kgToLb : kg;
    final unitLabel = weightUnit == WeightUnit.lb ? 'lb' : 'kg';
    return '${value.toStringAsFixed(1)} $unitLabel';
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final currentSummary = summary;

    return GlassCard(
      padding: const EdgeInsets.all(14),
      borderRadius: BorderRadius.circular(18),
      child: currentSummary == null
          ? Row(
              children: [
                Icon(
                  Icons.insights_rounded,
                  color: colors.textSecondary,
                  size: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '暂无综合 1RM 记录，完成一次训练后自动计算',
                    style: AppTypography.caption.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
                ),
              ],
            )
          : Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '综合推算 1RM',
                        style: AppTypography.caption.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _formatWeight(currentSummary.peak.compositeKg),
                        style: AppTypography.tabularNumbers(
                          AppTypography.sectionTitle.copyWith(
                            color: colors.accent,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '最近 ${_formatWeight(currentSummary.latest.compositeKg)}',
                      style: AppTypography.tabularNumbers(
                        AppTypography.caption.copyWith(
                          color: colors.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '区间 ${_formatWeight(currentSummary.latest.confidenceLowKg)} – ${_formatWeight(currentSummary.latest.confidenceHighKg)}',
                      style: AppTypography.tabularNumbers(
                        AppTypography.label.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
    );
  }
}
