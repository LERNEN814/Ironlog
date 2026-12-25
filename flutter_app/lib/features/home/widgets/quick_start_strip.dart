// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../../core/models/workout_routine_template.dart';
import '../../../core/models/workout_session.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/ui/glass/glass_card.dart';
import '../../../core/ui/motion/pressable_scale.dart';

/// Home quick-start section featuring paused workout resumption, a primary
/// free-workout CTA, and horizontal split routine chips.
class QuickStartStrip extends StatelessWidget {
  const QuickStartStrip({
    super.key,
    this.pausedSession,
    this.routines = const <WorkoutRoutineTemplate>[],
    this.onResumePaused,
    this.onStartFreeWorkout,
    this.onStartRoutine,
  });

  final WorkoutSession? pausedSession;
  final List<WorkoutRoutineTemplate> routines;
  final VoidCallback? onResumePaused;
  final VoidCallback? onStartFreeWorkout;
  final ValueChanged<WorkoutRoutineTemplate>? onStartRoutine;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (pausedSession != null) ...[
          _PausedSessionBanner(
            session: pausedSession!,
            colors: colors,
            onResume: onResumePaused,
          ),
          const SizedBox(height: 12),
        ],
        _FreeWorkoutCta(colors: colors, onTap: onStartFreeWorkout),
        const SizedBox(height: 14),
        Row(
          children: [
            Text('基础分化计划', style: AppTypography.sectionTitle),
            const Spacer(),
            if (routines.isNotEmpty)
              Text(
                '${routines.length} 个计划',
                style: AppTypography.caption.copyWith(
                  color: colors.textSecondary,
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        if (routines.isEmpty)
          GlassCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            borderRadius: BorderRadius.circular(20),
            child: Row(
              children: [
                Icon(
                  Icons.view_agenda_outlined,
                  size: 18,
                  color: colors.textSecondary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '暂无分化计划，可在训练页快速创建推 / 拉 / 腿分化',
                    style: AppTypography.caption.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          )
        else
          SizedBox(
            height: 62,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: routines.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (context, index) {
                final routine = routines[index];
                return _RoutineChip(
                  routine: routine,
                  colors: colors,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    onStartRoutine?.call(routine);
                  },
                );
              },
            ),
          ),
      ],
    );
  }
}

class _PausedSessionBanner extends StatelessWidget {
  const _PausedSessionBanner({
    required this.session,
    required this.colors,
    this.onResume,
  });

  final WorkoutSession session;
  final AppColors colors;
  final VoidCallback? onResume;

  @override
  Widget build(BuildContext context) {
    final completedSets = session.sets.where((set) => set.completed).length;
    final totalSets = session.sets.length;
    final startedLabel = DateFormat(
      'MM月dd日 · HH:mm',
    ).format(session.startedAt.toLocal());

    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      borderRadius: BorderRadius.circular(22),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: colors.accent.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(Icons.pause_circle_outline_rounded, color: colors.accent),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('未完成的训练', style: AppTypography.cardTitle),
                const SizedBox(height: 2),
                Text(
                  '$startedLabel · $completedSets/$totalSets 组',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.tabularNumbers(
                    AppTypography.caption.copyWith(color: colors.textSecondary),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          FilledButton(
            onPressed: onResume,
            style: FilledButton.styleFrom(
              backgroundColor: colors.accent,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: const Text('继续训练'),
          ),
        ],
      ),
    );
  }
}

class _FreeWorkoutCta extends StatelessWidget {
  const _FreeWorkoutCta({required this.colors, this.onTap});

  final AppColors colors;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final trailingTint = Color.lerp(colors.accent, const Color(0xFFFF8F4A), 0.55)!;

    return PressableScale(
      haptic: true,
      heavyHaptic: true,
      accentGlow: true,
      glowColor: Colors.white,
      glowBorderRadius: BorderRadius.circular(24),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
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
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.22),
                borderRadius: BorderRadius.circular(15),
              ),
              child: const Icon(
                Icons.play_arrow_rounded,
                color: Colors.white,
                size: 28,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '自由开始训练',
                    style: AppTypography.cardTitle.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '自选常用动作或从空白模板直接开练',
                    style: AppTypography.caption.copyWith(
                      color: Colors.white.withValues(alpha: 0.9),
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.arrow_forward_rounded,
              color: Colors.white,
            ),
          ],
        ),
      ),
    );
  }
}

class _RoutineChip extends StatelessWidget {
  const _RoutineChip({
    required this.routine,
    required this.colors,
    required this.onTap,
  });

  final WorkoutRoutineTemplate routine;
  final AppColors colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final exerciseCount = routine.exercises.length;
    final subtitle = exerciseCount > 0 ? '$exerciseCount 个动作' : '点击开练';

    return GlassCard(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.bolt_rounded, size: 18, color: colors.accent),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                routine.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.bodyStrong,
              ),
              Text(
                subtitle,
                style: AppTypography.tabularNumbers(
                  AppTypography.label.copyWith(color: colors.textSecondary),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
