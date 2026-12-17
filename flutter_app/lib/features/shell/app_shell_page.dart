import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/permissions/background_permission_service.dart';
import '../../core/providers/settings_providers.dart';
import '../../core/settings/app_settings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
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

class AppShellPageState extends ConsumerState<AppShellPage>
    with WidgetsBindingObserver {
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
  bool _startupPermissionCheckStarted = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _currentIndex = widget.initialTab.clamp(0, _navItems.length - 1);
    _previousIndex = _currentIndex;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final loaded = ref.read(appSettingsProvider).valueOrNull;
      if (loaded != null) {
        unawaited(_maybeRunStartupPermissionCheck(loaded));
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(ref.read(restTimerProvider.notifier).syncNow());
    }
  }

  Future<void> _maybeRunStartupPermissionCheck(AppSettings settings) async {
    if (_startupPermissionCheckStarted || !mounted) return;
    _startupPermissionCheckStarted = true;

    final status = await ref
        .read(backgroundPermissionBridgeProvider)
        .getPermissionStatus();
    if (!mounted || !status.supported || status.allGranted) return;

    final latest = ref.read(appSettingsProvider).valueOrNull ?? settings;
    if (latest.hasCompletedInitialPermissionPrompt &&
        latest.backgroundPermissionPromptDismissedForever) {
      return;
    }

    final isFirstLaunchPrompt = !latest.hasCompletedInitialPermissionPrompt;
    var actionHandled = false;
    final colors = AppColors.of(context);
    final items = <({String label, String detail, bool granted})>[
      (
        label: '通知权限',
        detail: '保证后台休息倒计时常驻通知正常显示',
        granted: status.notificationsGranted,
      ),
      (
        label: '闹钟与精确提醒',
        detail: '黑屏休眠时按时唤醒设备播放提示音与震动',
        granted: status.exactAlarmGranted,
      ),
      (
        label: '电池不受限制',
        detail: '避免系统在息屏后冻结后台计时或推迟通知',
        granted: status.batteryOptimizationIgnored,
      ),
    ];

    await showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) => AlertDialog(
        key: const Key('background-permission-dialog'),
        title: Text(
          isFirstLaunchPrompt ? '开启后台保活与息屏提醒权限' : '后台保活权限自检',
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isFirstLaunchPrompt
                    ? '为确保锁屏或后台状态下组间歇倒计时持续刷新，且蓝牙耳机准时响铃，请开启以下权限：'
                    : '检测到以下后台保活权限尚未开启，息屏时可能会延迟提示音或暂停通知栏倒计时：',
                style: AppTypography.body.copyWith(color: colors.textSecondary),
              ),
              const SizedBox(height: 12),
              for (final item in items)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        item.granted
                            ? Icons.check_circle_rounded
                            : Icons.warning_amber_rounded,
                        size: 18,
                        color: item.granted
                            ? colors.recoveryLow
                            : colors.accent,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${item.label} · ${item.granted ? '已开启' : '未开启'}',
                              style: AppTypography.bodyStrong.copyWith(
                                color: colors.textPrimary,
                              ),
                            ),
                            Text(
                              item.detail,
                              style: AppTypography.caption.copyWith(
                                color: colors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              if (status.isSamsung) ...[
                const SizedBox(height: 4),
                Text(
                  'One UI 提示：请同时确认系统设置中未将 IronLog 加入「深度休眠应用」。',
                  style: AppTypography.caption.copyWith(
                    color: colors.accent,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            key: const Key('perm-dialog-never'),
            onPressed: () async {
              actionHandled = true;
              await ref
                  .read(appSettingsProvider.notifier)
                  .markInitialPermissionPromptShown(
                    latest,
                    dismissForever: true,
                  );
              if (dialogContext.mounted) {
                Navigator.of(dialogContext).pop();
              }
            },
            child: const Text('不再显示'),
          ),
          TextButton(
            key: const Key('perm-dialog-close'),
            onPressed: () async {
              actionHandled = true;
              await ref
                  .read(appSettingsProvider.notifier)
                  .markInitialPermissionPromptShown(latest);
              if (dialogContext.mounted) {
                Navigator.of(dialogContext).pop();
              }
            },
            child: const Text('关闭'),
          ),
          FilledButton(
            key: const Key('perm-dialog-open-settings'),
            onPressed: () async {
              actionHandled = true;
              await ref
                  .read(appSettingsProvider.notifier)
                  .markInitialPermissionPromptShown(latest);
              if (dialogContext.mounted) {
                Navigator.of(dialogContext).pop();
              }
              if (mounted) {
                openSettings(focusBackgroundPermissions: true);
              }
            },
            child: const Text('前往权限设置'),
          ),
        ],
      ),
    );

    if (!actionHandled && mounted && isFirstLaunchPrompt) {
      await ref
          .read(appSettingsProvider.notifier)
          .markInitialPermissionPromptShown(latest);
    }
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
  void openSettings({bool focusBackgroundPermissions = false}) {
    Navigator.of(context).push<void>(
      SpringPageRoute<void>(
        builder: (_) => SettingsPage(
          focusBackgroundPermissions: focusBackgroundPermissions,
        ),
      ),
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
          onOpenSettings: () => openSettings(),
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

    ref.listen<AsyncValue<AppSettings>>(appSettingsProvider, (_, next) {
      final loaded = next.valueOrNull;
      if (loaded != null) {
        unawaited(_maybeRunStartupPermissionCheck(loaded));
      }
    });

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
