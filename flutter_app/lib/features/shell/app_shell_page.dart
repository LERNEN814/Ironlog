import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/ui/glass/glass_card.dart';
import '../../core/ui/glass/glass_nav_bar.dart';
import '../../core/ui/glass/iron_glass_surface.dart';
import '../exercises/presentation/exercise_explorer_page.dart';
import '../home/home_page.dart';
import '../workout/application/rest_timer_controller.dart';

/// Root 4-tab application shell with a floating Liquid Glass navigation capsule
/// and a persistent rest-timer status slot above the bar.
class AppShellPage extends ConsumerStatefulWidget {
  const AppShellPage({super.key, this.initialTab = 0});

  final int initialTab;

  static AppShellPageState? maybeOf(BuildContext context) =>
      context.findAncestorStateOfType<AppShellPageState>();

  @override
  ConsumerState<AppShellPage> createState() => AppShellPageState();
}

class AppShellPageState extends ConsumerState<AppShellPage> {
  static const List<GlassNavItem> _navItems = <GlassNavItem>[
    GlassNavItem(
      icon: Icons.home_outlined,
      activeIcon: Icons.home_rounded,
      label: '首页',
    ),
    GlassNavItem(
      icon: Icons.fitness_center_outlined,
      activeIcon: Icons.fitness_center_rounded,
      label: '训练',
    ),
    GlassNavItem(
      icon: Icons.grid_view_outlined,
      activeIcon: Icons.grid_view_rounded,
      label: '动作',
    ),
    GlassNavItem(
      icon: Icons.bar_chart_outlined,
      activeIcon: Icons.bar_chart_rounded,
      label: '数据',
    ),
  ];

  late int _currentIndex;
  String? _exerciseMuscleFilter;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialTab.clamp(0, _navItems.length - 1);
  }

  /// Switches the active tab index clamped to `0..3`.
  void selectTab(int index) {
    final next = index.clamp(0, _navItems.length - 1);
    if (_currentIndex == next) return;
    setState(() => _currentIndex = next);
  }

  /// Navigates to the Exercise Explorer tab with [muscleId] pre-applied.
  void openExercisesForMuscle(String muscleId) {
    setState(() {
      _exerciseMuscleFilter = muscleId;
      _currentIndex = 2;
    });
  }

  /// Navigates to the Workout tab.
  void openWorkoutTab() => selectTab(1);

  /// Navigates to the Analytics tab for body-weight and history review.
  void openBodyWeightAnalytics() => selectTab(3);

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final restState = ref.watch(restTimerProvider);

    return Scaffold(
      extendBody: true,
      body: Stack(
        fit: StackFit.expand,
        children: [
          _AmbientBackdrop(colors: colors),
          IndexedStack(
            index: _currentIndex,
            children: [
              HomePage(
                onExploreMuscle: openExercisesForMuscle,
                onStartFreeWorkout: openWorkoutTab,
                onResumePausedSession: (_) => openWorkoutTab(),
                onStartRoutine: (_) => openWorkoutTab(),
                onOpenBodyWeightAnalytics: openBodyWeightAnalytics,
              ),
              _ShellTabPlaceholder(
                icon: Icons.fitness_center_rounded,
                title: '训练中心',
                subtitle: '自由开练、分化计划与组间歇计时将在完整训练流接入。',
                colors: colors,
              ),
              ExerciseExplorerPage(initialMuscleFilter: _exerciseMuscleFilter),
              _ShellTabPlaceholder(
                icon: Icons.bar_chart_rounded,
                title: '数据中心',
                subtitle: '训练日历、多算法 1RM 与体重趋势将在数据模块接入。',
                colors: colors,
              ),
            ],
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (restState.isRunning) ...[
              _FloatingRestStatusPill(
                remainingSeconds: restState.remainingSeconds,
                colors: colors,
                onTap: openWorkoutTab,
                onSkip: () => ref.read(restTimerProvider.notifier).skip(),
              ),
              const SizedBox(height: 10),
            ],
            GlassNavBar(
              currentIndex: _currentIndex,
              onTap: selectTab,
              items: _navItems,
            ),
          ],
        ),
      ),
    );
  }
}

class _AmbientBackdrop extends StatelessWidget {
  const _AmbientBackdrop({required this.colors});

  final AppColors colors;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.canvas,
          gradient: RadialGradient(
            center: const Alignment(0.85, -0.75),
            radius: 1.15,
            colors: [
              colors.accent.withValues(alpha: isDark ? 0.12 : 0.08),
              colors.canvas,
            ],
          ),
        ),
      ),
    );
  }
}

class _FloatingRestStatusPill extends StatelessWidget {
  const _FloatingRestStatusPill({
    required this.remainingSeconds,
    required this.colors,
    required this.onTap,
    required this.onSkip,
  });

  final int remainingSeconds;
  final AppColors colors;
  final VoidCallback onTap;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    final minutes = remainingSeconds ~/ 60;
    final seconds = remainingSeconds % 60;
    final formatted =
        '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';

    return GestureDetector(
      onTap: onTap,
      child: IronGlassSurface(
        tier: IronGlassTier.floating,
        borderRadius: BorderRadius.circular(24),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            Icon(Icons.timer_outlined, size: 18, color: colors.accent),
            const SizedBox(width: 8),
            Text('组间休息', style: AppTypography.bodyStrong),
            const Spacer(),
            Text(
              formatted,
              style: AppTypography.tabularNumbers(
                AppTypography.cardTitle.copyWith(color: colors.accent),
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              tooltip: '跳过休息',
              visualDensity: VisualDensity.compact,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              onPressed: onSkip,
              icon: Icon(
                Icons.close_rounded,
                size: 18,
                color: colors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ShellTabPlaceholder extends StatelessWidget {
  const _ShellTabPlaceholder({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.colors,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final AppColors colors;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: GlassCard(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 40, color: colors.accent),
                const SizedBox(height: 12),
                Text(title, style: AppTypography.sectionTitle),
                const SizedBox(height: 6),
                Text(
                  subtitle,
                  textAlign: TextAlign.center,
                  style: AppTypography.caption.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
