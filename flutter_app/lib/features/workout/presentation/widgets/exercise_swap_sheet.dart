// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/models/exercise_template.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/ui/glass/glass_card.dart';
import '../../../../core/ui/glass/glass_sheet.dart';
import '../../../exercises/data/exercise_catalog.dart';
import '../../../exercises/presentation/exercise_localization.dart';
import '../../../exercises/presentation/exercise_media_stage.dart';
import '../../application/exercise_ranking.dart';

/// Presents the Liquid Glass in-workout exercise replacement sheet.
Future<ExerciseTemplate?> showExerciseSwapSheet({
  required BuildContext context,
  required ExerciseTemplate currentExercise,
  required List<ExerciseTemplate> availableExercises,
  Set<String> excludedIds = const <String>{},
  required Set<String> pinnedIds,
  required Map<String, ExerciseUsageStats> usageStats,
}) {
  return showIronGlassSheet<ExerciseTemplate>(
    context: context,
    builder: (sheetContext) => ExerciseSwapSheet(
      currentExercise: currentExercise,
      availableExercises: availableExercises,
      excludedIds: excludedIds,
      pinnedIds: pinnedIds,
      usageStats: usageStats,
    ),
  );
}

/// Modal content letting the user swap the active exercise while defaulting
/// to exercises sharing the same primary target muscle.
class ExerciseSwapSheet extends StatefulWidget {
  const ExerciseSwapSheet({
    super.key,
    required this.currentExercise,
    required this.availableExercises,
    this.excludedIds = const <String>{},
    required this.pinnedIds,
    required this.usageStats,
  });

  final ExerciseTemplate currentExercise;
  final List<ExerciseTemplate> availableExercises;
  final Set<String> excludedIds;
  final Set<String> pinnedIds;
  final Map<String, ExerciseUsageStats> usageStats;

  @override
  State<ExerciseSwapSheet> createState() => _ExerciseSwapSheetState();
}

class _ExerciseSwapSheetState extends State<ExerciseSwapSheet> {
  final TextEditingController _queryController = TextEditingController();
  late String? _primaryMuscle;
  late bool _sameMuscleOnly;
  String _search = '';

  @override
  void initState() {
    super.initState();
    _primaryMuscle = _resolvePrimaryMuscle(widget.currentExercise);
    _sameMuscleOnly = _primaryMuscle != null;
  }

  @override
  void dispose() {
    _queryController.dispose();
    super.dispose();
  }

  static String? _normalizeMuscle(String? raw) {
    final trimmed = raw?.trim().toLowerCase();
    if (trimmed == null || trimmed.isEmpty) return null;
    return exerciseMuscleAliases[trimmed] ?? trimmed;
  }

  static String? _resolvePrimaryMuscle(ExerciseTemplate exercise) {
    for (final raw in exercise.targetMuscleIds) {
      final normalized = _normalizeMuscle(raw);
      if (normalized != null) return normalized;
    }
    return _normalizeMuscle(exercise.bodyPart);
  }

  bool _matchesPrimaryMuscle(ExerciseTemplate candidate, String primary) {
    for (final raw in candidate.targetMuscleIds) {
      if (_normalizeMuscle(raw) == primary) return true;
    }
    return _normalizeMuscle(candidate.bodyPart) == primary;
  }

  List<ExerciseTemplate> get _candidates {
    final query = _search.trim().toLowerCase();
    final filtered = widget.availableExercises.where((exercise) {
      if (exercise.id == widget.currentExercise.id ||
          widget.excludedIds.contains(exercise.id)) {
        return false;
      }
      if (_sameMuscleOnly &&
          _primaryMuscle != null &&
          !_matchesPrimaryMuscle(exercise, _primaryMuscle!)) {
        return false;
      }
      if (query.isEmpty) return true;
      final searchable = [
        localizedExerciseSearchText(exercise.name),
        exercise.name.toLowerCase(),
        localizedEquipment(exercise.equipment),
        exercise.equipment?.toLowerCase() ?? '',
        localizedMuscleNames(exercise.targetMuscleIds),
        exercise.targetMuscleIds.join(' '),
      ].join(' ').toLowerCase();
      return searchable.contains(query);
    });

    return rankExercisesForSelection(
      exercises: filtered,
      pinnedIds: widget.pinnedIds,
      stats: widget.usageStats,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final candidates = _candidates;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.78;
    final primaryLabel = _primaryMuscle != null
        ? localizedMuscleName(_primaryMuscle!)
        : null;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('替换动作', style: AppTypography.sectionTitle),
                      const SizedBox(height: 2),
                      Text(
                        '当前：${localizedExerciseName(widget.currentExercise.name)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.caption.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: '关闭',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: Icon(Icons.close_rounded, color: colors.textSecondary),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _queryController,
              onChanged: (value) => setState(() => _search = value),
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search_rounded),
                hintText: '搜索替代动作、器械或肌群',
                isDense: true,
                filled: true,
                fillColor: colors.cardSurface,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                if (primaryLabel != null)
                  ChoiceChip(
                    label: Text('仅同目标肌群（$primaryLabel）'),
                    selected: _sameMuscleOnly,
                    selectedColor: colors.accent.withValues(alpha: 0.18),
                    onSelected: (_) {
                      HapticFeedback.selectionClick();
                      setState(() => _sameMuscleOnly = true);
                    },
                  ),
                ChoiceChip(
                  label: const Text('全部动作'),
                  selected: !_sameMuscleOnly,
                  selectedColor: colors.accent.withValues(alpha: 0.18),
                  onSelected: (_) {
                    HapticFeedback.selectionClick();
                    setState(() => _sameMuscleOnly = false);
                  },
                ),
              ],
            ),
            const SizedBox(height: 10),
            Flexible(
              child: candidates.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 28),
                        child: Text(
                          '没有匹配的替代动作，可切换至“全部动作”或清空搜索词。',
                          textAlign: TextAlign.center,
                          style: AppTypography.caption.copyWith(
                            color: colors.textSecondary,
                          ),
                        ),
                      ),
                    )
                  : ListView.separated(
                      shrinkWrap: true,
                      itemCount: candidates.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final item = candidates[index];
                        final isPinned = widget.pinnedIds.contains(item.id);
                        final usageCount =
                            widget.usageStats[item.id]?.usageCount ?? 0;
                        return GlassCard(
                          borderRadius: BorderRadius.circular(18),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          onTap: () {
                            HapticFeedback.selectionClick();
                            Navigator.of(context).pop(item);
                          },
                          child: Row(
                            children: [
                              ExerciseMediaStage(
                                exercise: item,
                                animate: false,
                                size: 52,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            localizedExerciseName(item.name),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: AppTypography.bodyStrong,
                                          ),
                                        ),
                                        if (isPinned)
                                          Icon(
                                            Icons.push_pin_rounded,
                                            size: 14,
                                            color: colors.accent,
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      [
                                        localizedEquipment(item.equipment),
                                        if (item.targetMuscleIds.isNotEmpty)
                                          localizedMuscleNames(
                                            item.targetMuscleIds,
                                          ),
                                        if (usageCount > 0) '已练 $usageCount 次',
                                      ].join(' · '),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTypography.caption.copyWith(
                                        color: colors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 6),
                              Icon(
                                Icons.swap_horiz_rounded,
                                color: colors.accent,
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
