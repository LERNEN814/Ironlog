import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'heat_levels.dart';
import 'heat_palette.dart';
import 'kit_colors_bridge.dart';

const List<String> _monthsShortZh = <String>[
  '1月',
  '2月',
  '3月',
  '4月',
  '5月',
  '6月',
  '7月',
  '8月',
  '9月',
  '10月',
  '11月',
  '12月',
];

/// Monday-first Chinese weekday initials (`1 = Monday`).
String weekdayInitialZh(int weekday) =>
    const <String>['一', '二', '三', '四', '五', '六', '日'][(weekday - 1).clamp(0, 6)];

DateTime _shiftDays(DateTime d, int by) =>
    DateTime.utc(d.year, d.month, d.day + by);

/// GitHub-contribution-style activity heatmap ported from GymMane (`charts.dart`).
///
/// Seven rows (Mon..Sun), filling downward then into the next week column.
/// `levels[i]` is a bucket: `0` = empty, `1..heatLevels` = heat ramp color,
/// and negative values render as empty spacers.
class CalendarHeatmap extends StatelessWidget {
  const CalendarHeatmap({
    super.key,
    required this.levels,
    this.onTapDay,
    this.firstDay,
    this.labels = false,
    this.cellSize,
    this.weekdays = true,
    this.tone,
    this.levelColor,
    this.cellRadius = 3,
  });

  final List<int> levels;
  final void Function(int index)? onTapDay;
  final DateTime? firstDay;
  final bool labels;
  final double? cellSize;
  final bool weekdays;
  final String? tone;
  final Color Function(int level, HeatmapKitColors gc)? levelColor;
  final double cellRadius;

  Color _color(int level, HeatmapKitColors gc) {
    if (level <= 0) return gc.heatEmpty;
    return levelColor?.call(level, gc) ??
        heatLevelColor(gc, level, tone: tone);
  }

  @override
  Widget build(BuildContext context) {
    final gc = HeatmapKitColors.of(context);
    const rows = 7;
    const gap = 4.0;
    final cols = math.max(1, (levels.length / rows).ceil());
    final start = firstDay;
    final named = labels && start != null;
    final side = named && weekdays ? 18.0 : 0.0;
    final top = named ? 16.0 : 0.0;
    final labelStyle = TextStyle(
      fontSize: 9,
      fontWeight: FontWeight.w600,
      color: gc.textTertiary,
      letterSpacing: 0.2,
    );
    final yearStyle = TextStyle(
      fontSize: 9,
      fontWeight: FontWeight.w800,
      color: gc.textSecondary,
      letterSpacing: 0.2,
    );

    return Directionality(
      textDirection: TextDirection.ltr,
      child: LayoutBuilder(
        builder: (context, constraints) {
          var cell =
              cellSize ?? (constraints.maxWidth - side - gap * (cols - 1)) / cols;
          if (cellSize == null && constraints.hasBoundedHeight) {
            cell = math.min(
              cell,
              (constraints.maxHeight - top - gap * (rows - 1)) / rows,
            );
          }
          if (!cell.isFinite || cell <= 0) return const SizedBox.shrink();

          Widget box(int i) {
            final level = i < levels.length ? levels[i] : -1;
            if (level < 0) return SizedBox(width: cell, height: cell);
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onTapDay == null ? null : () => onTapDay!(i),
              child: Container(
                width: cell,
                height: cell,
                decoration: BoxDecoration(
                  color: _color(level, gc),
                  borderRadius: BorderRadius.circular(cellRadius),
                ),
              ),
            );
          }

          Widget spaced(Axis axis, List<Widget> items) {
            final out = <Widget>[];
            for (var i = 0; i < items.length; i++) {
              if (i > 0) {
                out.add(
                  SizedBox(
                    width: axis == Axis.horizontal ? gap : 0,
                    height: axis == Axis.vertical ? gap : 0,
                  ),
                );
              }
              out.add(items[i]);
            }
            return axis == Axis.horizontal
                ? Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: out,
                  )
                : Column(mainAxisSize: MainAxisSize.min, children: out);
          }

          final grid = spaced(Axis.horizontal, [
            for (var col = 0; col < cols; col++)
              spaced(
                Axis.vertical,
                [for (var r = 0; r < rows; r++) box(col * rows + r)],
              ),
          ]);
          if (!named) return grid;

          final months = <Widget>[];
          int? lastMonth;
          for (var col = 0; col < cols; col++) {
            final day = _shiftDays(start, col * rows);
            final month = day.month;
            if (month != lastMonth && (col > 0 || day.day <= 7)) {
              final year = cellSize != null && month == 1;
              months.add(
                Positioned(
                  left: side + col * (cell + gap),
                  top: 0,
                  child: Text(
                    year ? '${day.year}' : _monthsShortZh[month - 1],
                    style: year ? yearStyle : labelStyle,
                  ),
                ),
              );
            }
            lastMonth = month;
          }
          return SizedBox(
            width: side + cols * cell + (cols - 1) * gap,
            height: top + rows * cell + (rows - 1) * gap,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                ...months,
                if (weekdays)
                  Positioned(
                    left: 0,
                    top: top,
                    child: spaced(Axis.vertical, [
                      for (var r = 0; r < rows; r++)
                        SizedBox(
                          width: side,
                          height: cell,
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              weekdayInitialZh(
                                _shiftDays(start, r).weekday,
                              ),
                              style: labelStyle,
                            ),
                          ),
                        ),
                    ]),
                  ),
                Positioned(left: side, top: top, child: grid),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Colour legend strip for heatmaps (`0..heatLevels` swatches).
class HeatmapLegend extends StatelessWidget {
  const HeatmapLegend({
    super.key,
    this.tone,
    this.size = 10,
    this.gap = 4,
    this.levels = heatLevels,
    this.lowLabel,
    this.highLabel,
  });

  final String? tone;
  final double size;
  final double gap;
  final int levels;
  final String? lowLabel;
  final String? highLabel;

  @override
  Widget build(BuildContext context) {
    final gc = HeatmapKitColors.of(context);
    final style = TextStyle(
      fontSize: 9,
      fontWeight: FontWeight.w600,
      color: gc.textTertiary,
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (lowLabel != null) ...[
          Text(lowLabel!, style: style),
          const SizedBox(width: 6),
        ],
        for (var i = 0; i <= levels; i++) ...[
          if (i > 0) SizedBox(width: gap),
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: i == 0
                  ? gc.heatEmpty
                  : heatLevelColor(gc, i, tone: tone),
              borderRadius: BorderRadius.circular(2.5),
            ),
          ),
        ],
        if (highLabel != null) ...[
          const SizedBox(width: 6),
          Text(highLabel!, style: style),
        ],
      ],
    );
  }
}
