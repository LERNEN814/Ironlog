// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/ui/glass/edge_blur.dart';
import '../../core/ui/glass/glass_nav_bar.dart';
import '../../core/ui/motion/rest_glow.dart';
import '../../core/ui/motion/spring_page_route.dart';
import '../analytics/presentation/analytics_tab_page.dart';
import '../exercises/presentation/exercise_explorer_page.dart';
import '../home/home_page.dart';
import '../settings/settings_page.dart';
import '../workout/application/rest_timer_controller.dart';
import '../workout/presentation/widgets/rest_timer_capsule.dart';
import '../workout/presentation/workout_launcher.dart';
import '../workout/presentation/workout_tab_page.dart';

/// Root 4-tab application shell with a floating Liquid Glass navigation capsule,
/// GymMane-style directional tab physics, bottom edge blur, rest-finish glow,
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

  final GlobalKey<RestGlowState> _restGlowKey = GlobalKey<RestGlowState>();
  late int _currentIndex;
  late int _previousIndex;
  bool _forward = true;
  int _analyticsSegment = 0;
  String? _exerciseMuscleFilter;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialTab.clamp(0, _navItems.length - 1);
    _previousIndex = _currentIndex;
  }

  /// Switches the active tab index clamped to `0..3` with directional motion.
  void selectTab(int index) {
    final next = index.clamp(0, _navItems.length - 1);
    if (_currentIndex == next) return;
    setState(() {
      _forward = next >= _currentIndex;
      _previousIndex = _currentIndex;
      _currentIndex = next;
    });
  }

  /// Navigates to the Exercise Explorer tab with [muscleId] pre-applied.
  void openExercisesForMuscle(String muscleId) {
    setState(() {
      _exerciseMuscleFilter = muscleId;
      _forward = 2 >= _currentIndex;
      _previousIndex = _currentIndex;
      _currentIndex = 2;
    });
  }

  /// Navigates to the Workout tab.
  void openWorkoutTab() => selectTab(1);

  /// Navigates to the Analytics tab switched to the Body Weight & Trends view.
  void openBodyWeightAnalytics() {
    setState(() {
      _analyticsSegment = 2;
      _forward = 3 >= _currentIndex;
      _previousIndex = _currentIndex;
      _currentIndex = 3;
    });
  }

  /// Pushes the Settings page using the standard spring page transition.
  void openSettings() {
    Navigator.of(context).push<void>(
      SpringPageRoute<void>(builder: (_) => const SettingsPage()),
    );
  }

  Widget _buildTab(int index) {
    switch (index) {
      case 0:
        return HomePage(
          key: const ValueKey('tab-0-home'),
          onExploreMuscle: openExercisesForMuscle,
          onStartFreeWorkout: () => launchFreeWorkoutFlow(context, ref),
          onResumePausedSession: (session) =>
              resumePausedWorkoutFlow(context, ref, session),
          onStartRoutine: (routine) =>
              launchRoutineWorkoutFlow(context, ref, routine),
          onOpenBodyWeightAnalytics: openBodyWeightAnalytics,
          onOpenSettings: openSettings,
        );
      case 1:
        return const WorkoutTabPage(key: ValueKey('tab-1-workout'));
      case 2:
        return ExerciseExplorerPage(
          key: const ValueKey('tab-2-exercises'),
          initialMuscleFilter: _exerciseMuscleFilter,
          onMuscleFilterChanged: (value) {
            if (_exerciseMuscleFilter != value) {
              setState(() => _exerciseMuscleFilter = value);
            }
          },
        );
      case 3:
      default:
        return AnalyticsTabPage(
          key: const ValueKey('tab-3-analytics'),
          initialSegment: _analyticsSegment,
          onSegmentChanged: (segment) {
            if (_analyticsSegment != segment) {
              setState(() => _analyticsSegment = segment);
            }
          },
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final restState = ref.watch(restTimerProvider);
    final disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    ref.listen<RestTimerState>(restTimerProvider, (previous, next) {
      if (previous != null && !previous.justFinished && next.justFinished) {
        _restGlowKey.currentState?.flash();
      }
    });

    final dir = _forward ? 1.0 : -1.0;

    return Scaffold(
      extendBody: true,
      body: Stack(
        fit: StackFit.expand,
        children: [
          _AmbientBackdrop(colors: colors),
          AnimatedSwitcher(
            duration: disableAnimations
                ? Duration.zero
                : const Duration(milliseconds: 380),
            switchInCurve: const Interval(0.3, 1, curve: Curves.easeOutCubic),
            switchOutCurve: const Interval(0.7, 1, curve: Curves.easeInCubic),
            layoutBuilder: (currentChild, previousChildren) => Stack(
              children: <Widget>[
                for (final prev in previousChildren)
                  Positioned.fill(key: prev.key, child: prev),
                if (currentChild != null)
                  Positioned.fill(key: currentChild.key, child: currentChild),
              ],
            ),
            transitionBuilder: (child, animation) {
              if (disableAnimations) return child;
              final childTag = (child.key as ValueKey<int>?)?.value;
              final incoming = childTag == _currentIndex;
              return AnimatedBuilder(
                animation: animation,
                child: child,
                builder: (_, inner) {
                  final v = animation.value.clamp(0.0, 1.0);
                  final away = 1.0 - v;
                  final dx =
                      (incoming ? 26.0 : -18.0) * dir * away;
                  final scale =
                      incoming ? 1.0 + 0.03 * away : 1.0 - 0.04 * away;
                  return Opacity(
                    opacity: v,
                    child: Transform.translate(
                      offset: Offset(dx, 0),
                      child: Transform.scale(scale: scale, child: inner),
                    ),
                  );
                },
              );
            },
            child: KeyedSubtree(
              key: ValueKey<int>(_currentIndex),
              child: _buildTab(_currentIndex),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: EdgeBlur(
              height: bottomInset + (restState.isActive ? 156.0 : 96.0),
              top: false,
              sigma: 12,
            ),
          ),
          RestGlow(key: _restGlowKey),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        minimum: EdgeInsets.fromLTRB(
          16,
          0,
          16,
          _previousIndex == _currentIndex ? 12 : 12,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (restState.isActive) ...[
              const RestTimerCapsule(),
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
