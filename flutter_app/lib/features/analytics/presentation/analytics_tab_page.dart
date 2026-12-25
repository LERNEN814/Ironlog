// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../../core/theme/app_typography.dart';
import '../../../core/ui/motion/glide_option_selector.dart';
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
            child: GlideOptionSelector<int>(
              key: const Key('analytics-segment-selector'),
              floatingGlass: true,
              height: 40,
              outerRadius: 24,
              inset: 4,
              options: [
                for (var i = 0; i < _segments.length; i++)
                  GlideOption<int>(value: i, label: _segments[i]),
              ],
              selected: _segment,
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
