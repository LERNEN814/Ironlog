// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../../core/models/exercise_template.dart';
import '../../../core/models/workout_routine_template.dart';
import '../../../core/models/workout_session.dart';
import '../../../core/providers/repository_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/ui/glass/glass_card.dart';
import '../../../core/ui/motion/entrance.dart';
import '../../../core/ui/motion/pressable_scale.dart';
import '../../../core/ui/motion/spring_page_route.dart';
import '../../exercises/data/exercise_dataset_loader.dart';
import '../../exercises/presentation/exercise_localization.dart';
import 'routine_name_dialog.dart';
import 'workout_launcher.dart';
import 'workout_setup_page.dart';

/// Tab 1 (`训练`) workout hub featuring paused-session recovery, primary
/// free-workout launch, and simplified split routines (`WorkoutRoutineTemplate`).
class WorkoutTabPage extends ConsumerWidget {
  const WorkoutTabPage({super.key});

  static const Uuid _uuid = Uuid();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AppColors.of(context);
    final sessions =
        ref.watch(workoutSessionsProvider).valueOrNull ??
        const <WorkoutSession>[];
    final routines =
        ref.watch(workoutRoutineTemplatesProvider).valueOrNull ??
        const <WorkoutRoutineTemplate>[];
    final savedTemplates =
        ref.watch(exerciseTemplatesProvider).valueOrNull ??
        const <ExerciseTemplate>[];
    final datasetTemplates =
        ref.watch(exerciseDatasetProvider).valueOrNull ??
        const <ExerciseTemplate>[];

    final namesById = <String, String>{
      for (final t in datasetTemplates) t.id: t.name,
      for (final t in savedTemplates) t.id: t.name,
    };

    final pausedSessions =
        sessions.where((session) => session.isUnfinished).toList(growable: false)
          ..sort((a, b) => b.startedAt.compareTo(a.startedAt));

    return SafeArea(
      bottom: false,
      child: RiseScope(
        id: 'ironlog-workout-tab',
        child: CustomScrollView(
          key: const PageStorageKey('workout-tab-scroll'),
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 136),
              sliver: SliverList(
                delegate: SliverChildListDelegate(
                  riseAll([
                Row(
                  children: [
                    Text('训练中心', style: AppTypography.pageTitle),
                    const Spacer(),
                    if (routines.isNotEmpty)
                      Text(
                        '${routines.length} 个分化计划',
                        style: AppTypography.caption.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                _FreeWorkoutHeroCta(
                  colors: colors,
                  onTap: () => launchFreeWorkoutFlow(context, ref),
                ),
                if (pausedSessions.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  Text('未完成的训练', style: AppTypography.sectionTitle),
                  const SizedBox(height: 10),
                  for (final session in pausedSessions) ...[
                    _PausedWorkoutCard(
                      session: session,
                      namesById: namesById,
                      colors: colors,
                      onResume: () =>
                          resumePausedWorkoutFlow(context, ref, session),
                      onDiscard: () =>
                          _confirmDiscardSession(context, ref, session),
                    ),
                    const SizedBox(height: 10),
                  ],
                ],
                const SizedBox(height: 18),
                Row(
                  children: [
                    Text('基础分化计划', style: AppTypography.sectionTitle),
                    const Spacer(),
                    TextButton.icon(
                      onPressed: () => _createSplitRoutine(context, ref),
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('新建分化'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (routines.isEmpty)
                  GlassCard(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('还没有分化计划', style: AppTypography.cardTitle),
                        const SizedBox(height: 4),
                        Text(
                          '创建“推 / 拉 / 腿”等常用分化组合，以后一键开练，无需每次重选动作。',
                          style: AppTypography.caption.copyWith(
                            color: colors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          onPressed: () => _createSplitRoutine(context, ref),
                          icon: const Icon(Icons.add_rounded),
                          label: const Text('创建分化计划'),
                        ),
                      ],
                    ),
                  )
                else
                  for (final routine in routines) ...[
                    _SplitRoutineCard(
                      routine: routine,
                      colors: colors,
                      onStart: () =>
                          launchRoutineWorkoutFlow(context, ref, routine),
                      onEdit: () => _editSplitRoutine(context, ref, routine),
                      onRename: () =>
                          _renameSplitRoutine(context, ref, routine),
                      onDelete: () =>
                          _deleteSplitRoutine(context, ref, routine),
                    ),
                    const SizedBox(height: 10),
                  ],
              ])),
            ),
          ),
        ],
      ),
      ),
    );
  }

  Future<void> _createSplitRoutine(BuildContext context, WidgetRef ref) async {
    final catalog = await loadWorkoutExerciseCatalog(ref);
    if (!context.mounted) return;
    final exercises = await Navigator.of(context)
        .push<List<WorkoutRoutineExercise>>(
          SpringPageRoute<List<WorkoutRoutineExercise>>(
            builder: (_) => WorkoutSetupPage(
              availableExercises: catalog.all,
              libraryExercises: catalog.library,
              title: '新建分化计划',
              confirmLabelBuilder: (count) =>
                  count == 0 ? '请先选择动作' : '下一步：命名计划（$count 个动作）',
            ),
          ),
        );
    if (exercises == null || exercises.isEmpty || !context.mounted) return;
    final name = await showDialog<String>(
      context: context,
      builder: (_) => const RoutineNameDialog(
        title: '分化计划名称',
        hintText: '例如：推日训练',
        labelText: '计划名称',
      ),
    );
    if (name == null || !context.mounted) return;
    await persistWorkoutExerciseSnapshots(ref, exercises);
    final now = DateTime.now().toUtc();
    await ref
        .read(workoutRoutineTemplatesProvider.notifier)
        .save(
          WorkoutRoutineTemplate(
            id: _uuid.v4(),
            name: name,
            exercises: exercises,
            createdAt: now,
            updatedAt: now,
          ),
        );
  }

  Future<void> _editSplitRoutine(
    BuildContext context,
    WidgetRef ref,
    WorkoutRoutineTemplate routine,
  ) async {
    final catalog = await loadWorkoutExerciseCatalog(ref);
    if (!context.mounted) return;
    final updatedExercises = await Navigator.of(context)
        .push<List<WorkoutRoutineExercise>>(
          SpringPageRoute<List<WorkoutRoutineExercise>>(
            builder: (_) => WorkoutSetupPage(
              availableExercises: catalog.all,
              libraryExercises: catalog.library,
              initialSelected: routine.exercises,
              title: '编辑 ${routine.name}',
              confirmLabelBuilder: (count) =>
                  count == 0 ? '至少保留一个动作' : '保存计划（$count 个动作）',
            ),
          ),
        );
    if (updatedExercises == null ||
        updatedExercises.isEmpty ||
        !context.mounted) {
      return;
    }
    await persistWorkoutExerciseSnapshots(ref, updatedExercises);
    await ref
        .read(workoutRoutineTemplatesProvider.notifier)
        .save(
          routine.copyWith(
            exercises: updatedExercises,
            updatedAt: DateTime.now().toUtc(),
          ),
        );
  }

  Future<void> _renameSplitRoutine(
    BuildContext context,
    WidgetRef ref,
    WorkoutRoutineTemplate routine,
  ) async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => RoutineNameDialog(
        title: '重命名分化计划',
        initialText: routine.name,
        hintText: '输入新的计划名称',
        labelText: '计划名称',
      ),
    );
    if (name == null || name == routine.name || !context.mounted) return;
    await ref
        .read(workoutRoutineTemplatesProvider.notifier)
        .save(routine.copyWith(name: name, updatedAt: DateTime.now().toUtc()));
  }

  Future<void> _deleteSplitRoutine(
    BuildContext context,
    WidgetRef ref,
    WorkoutRoutineTemplate routine,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('删除分化计划？'),
        content: Text('删除“${routine.name}”不会影响已完成的训练日志。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await ref.read(workoutRoutineTemplatesProvider.notifier).delete(routine.id);
  }

  Future<void> _confirmDiscardSession(
    BuildContext context,
    WidgetRef ref,
    WorkoutSession session,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('丢弃未完成的训练？'),
        content: const Text('丢弃后该次暂停记录将被移除且无法恢复。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('丢弃'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await ref.read(workoutSessionsProvider.notifier).delete(session.id);
  }
}

class _FreeWorkoutHeroCta extends StatelessWidget {
  const _FreeWorkoutHeroCta({required this.colors, required this.onTap});

  final AppColors colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final trailingTint = Color.lerp(
      colors.accent,
      const Color(0xFFFF8F4A),
      0.55,
    )!;

    return PressableScale(
      haptic: true,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [colors.accent, trailingTint],
          ),
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: colors.accent.withValues(alpha: 0.28),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.22),
                borderRadius: BorderRadius.circular(15),
              ),
              child: const Icon(
                Icons.play_arrow_rounded,
                color: Colors.white,
                size: 30,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '自由开始训练',
                    style: AppTypography.sectionTitle.copyWith(
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '常用与置顶动作排最前，随选随练',
                    style: AppTypography.caption.copyWith(
                      color: Colors.white.withValues(alpha: 0.9),
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.arrow_forward_rounded, color: Colors.white),
          ],
        ),
      ),
    );
  }
}

class _PausedWorkoutCard extends StatelessWidget {
  const _PausedWorkoutCard({
    required this.session,
    required this.namesById,
    required this.colors,
    required this.onResume,
    required this.onDiscard,
  });

  final WorkoutSession session;
  final Map<String, String> namesById;
  final AppColors colors;
  final VoidCallback onResume;
  final VoidCallback onDiscard;

  @override
  Widget build(BuildContext context) {
    final completedSets = session.sets.where((set) => set.completed).length;
    final totalSets = session.sets.length;
    final startedLabel = DateFormat('MM月dd日 · HH:mm')
        .format(session.startedAt.toLocal());
    final exerciseIds = <String>{
      ...session.exerciseOrder,
      ...session.sets.map((s) => s.exerciseId),
    }.where((id) => id.trim().isNotEmpty);
    final previewNames = exerciseIds
        .take(3)
        .map((id) => localizedExerciseName(namesById[id] ?? id))
        .join('、');

    return GlassCard(
      padding: const EdgeInsets.all(14),
      borderRadius: BorderRadius.circular(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.pause_circle_outline_rounded,
                color: colors.accent,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(startedLabel, style: AppTypography.cardTitle),
              ),
              Text(
                '$completedSets/$totalSets 组',
                style: AppTypography.tabularNumbers(
                  AppTypography.caption.copyWith(color: colors.textSecondary),
                ),
              ),
            ],
          ),
          if (previewNames.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              previewNames,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.caption.copyWith(
                color: colors.textSecondary,
              ),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              OutlinedButton(onPressed: onDiscard, child: const Text('丢弃')),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  onPressed: onResume,
                  style: FilledButton.styleFrom(
                    backgroundColor: colors.accent,
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('继续训练'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SplitRoutineCard extends StatelessWidget {
  const _SplitRoutineCard({
    required this.routine,
    required this.colors,
    required this.onStart,
    required this.onEdit,
    required this.onRename,
    required this.onDelete,
  });

  final WorkoutRoutineTemplate routine;
  final AppColors colors;
  final VoidCallback onStart;
  final VoidCallback onEdit;
  final VoidCallback onRename;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final preview = routine.exercises
        .take(4)
        .map((e) => localizedExerciseName(e.exerciseSnapshot.name))
        .join(' · ');

    return GlassCard(
      onTap: () {
        HapticFeedback.selectionClick();
        onStart();
      },
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
      borderRadius: BorderRadius.circular(20),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: colors.accent.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(Icons.bolt_rounded, color: colors.accent),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(routine.name, style: AppTypography.cardTitle),
                const SizedBox(height: 2),
                Text(
                  routine.exercises.isEmpty
                      ? '暂无动作，点击配置后开练'
                      : '${routine.exercises.length} 个动作 · $preview',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.caption.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          FilledButton.tonal(
            onPressed: onStart,
            style: FilledButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            ),
            child: const Text('开练'),
          ),
          PopupMenuButton<String>(
            tooltip: '更多操作',
            onSelected: (value) {
              switch (value) {
                case 'edit':
                  onEdit();
                case 'rename':
                  onRename();
                case 'delete':
                  onDelete();
              }
            },
            itemBuilder: (context) => const [
              PopupMenuItem(value: 'edit', child: Text('编辑动作')),
              PopupMenuItem(value: 'rename', child: Text('重命名')),
              PopupMenuItem(value: 'delete', child: Text('删除')),
            ],
          ),
        ],
      ),
    );
  }
}
