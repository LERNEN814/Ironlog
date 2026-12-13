// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/ui/glass/iron_glass_surface.dart';
import '../../../core/ui/motion/iron_springs.dart';
import 'body_weight_trends_section.dart';
import 'history_calendar_section.dart';
import 'one_rm_section.dart';

/// Tab 3 (`数据`) analytics hub hosting Calendar & History, Multi-Formula 1RM
/// Center, and Body Weight & Volume Trends behind a floating Liquid Glass
/// segmented switcher.
class AnalyticsTabPage extends StatefulWidget {
  const AnalyticsTabPage({
    super.key,
    this.initialSegment = 0,
    this.onSegmentChanged,
  });

  final int initialSegment;
  final ValueChanged<int>? onSegmentChanged;

  @override
  State<AnalyticsTabPage> createState() => _AnalyticsTabPageState();
}

class _AnalyticsTabPageState extends State<AnalyticsTabPage> {
  static const List<String> _segments = <String>[
    '日历与历史',
    '极限重量 (1RM)',
    '体重与趋势',
  ];

  late int _segment;

  @override
  void initState() {
    super.initState();
    _segment = widget.initialSegment.clamp(0, _segments.length - 1);
  }

  @override
  void didUpdateWidget(covariant AnalyticsTabPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialSegment != widget.initialSegment) {
      final next = widget.initialSegment.clamp(0, _segments.length - 1);
      if (next != _segment) {
        setState(() => _segment = next);
      }
    }
  }

  void _selectSegment(int index) {
    final next = index.clamp(0, _segments.length - 1);
    if (next == _segment) return;
    HapticFeedback.selectionClick();
    setState(() => _segment = next);
    widget.onSegmentChanged?.call(next);
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
            child: Row(
              children: [Text('数据中心', style: AppTypography.pageTitle)],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: _SegmentedGlassSwitcher(
              labels: _segments,
              selectedIndex: _segment,
              onChanged: _selectSegment,
            ),
          ),
          Expanded(
            child: IndexedStack(
              index: _segment,
              children: const [
                HistoryCalendarSection(),
                OneRmSection(),
                BodyWeightTrendsSection(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SegmentedGlassSwitcher extends StatefulWidget {
  const _SegmentedGlassSwitcher({
    required this.labels,
    required this.selectedIndex,
    required this.onChanged,
  });

  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int> onChanged;

  @override
  State<_SegmentedGlassSwitcher> createState() =>
      _SegmentedGlassSwitcherState();
}

class _SegmentedGlassSwitcherState extends State<_SegmentedGlassSwitcher>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pillController;
  bool _disableAnimations = false;

  int get _clampedIndex =>
      widget.selectedIndex.clamp(0, widget.labels.length - 1);

  @override
  void initState() {
    super.initState();
    _pillController = AnimationController.unbounded(
      value: _clampedIndex.toDouble(),
      vsync: this,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _disableAnimations = MediaQuery.disableAnimationsOf(context);
    if (_disableAnimations) {
      _pillController.value = _clampedIndex.toDouble();
    }
  }

  @override
  void didUpdateWidget(covariant _SegmentedGlassSwitcher oldWidget) {
    super.didUpdateWidget(oldWidget);
    final target = _clampedIndex.toDouble();
    if ((_pillController.value - target).abs() < 1e-4) return;
    if (_disableAnimations) {
      _pillController.value = target;
      return;
    }
    _pillController.animateWith(
      SpringSimulation(
        IronSprings.interactive,
        _pillController.value,
        target,
        0.0,
      ),
    );
  }

  @override
  void dispose() {
    _pillController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeIndex = _clampedIndex;

    return IronGlassSurface(
      tier: IronGlassTier.floating,
      borderRadius: BorderRadius.circular(24),
      padding: const EdgeInsets.all(4),
      child: SizedBox(
        height: 40,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final slotWidth = constraints.maxWidth / widget.labels.length;
            return Stack(
              children: [
                AnimatedBuilder(
                  animation: _pillController,
                  builder: (context, _) {
                    final pos = _pillController.value.clamp(
                      0.0,
                      (widget.labels.length - 1).toDouble(),
                    );
                    return Positioned(
                      left: pos * slotWidth,
                      top: 0,
                      bottom: 0,
                      width: slotWidth,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: colors.accent.withValues(
                            alpha: isDark ? 0.24 : 0.16,
                          ),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: colors.accent.withValues(alpha: 0.35),
                          ),
                        ),
                      ),
                    );
                  },
                ),
                Row(
                  children: [
                    for (var i = 0; i < widget.labels.length; i++)
                      Expanded(
                        child: Semantics(
                          button: true,
                          selected: i == activeIndex,
                          label: widget.labels[i],
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => widget.onChanged(i),
                            child: Center(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                ),
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    widget.labels[i],
                                    maxLines: 1,
                                    style: AppTypography.caption.copyWith(
                                      color: i == activeIndex
                                          ? colors.accent
                                          : colors.textSecondary,
                                      fontWeight: i == activeIndex
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
