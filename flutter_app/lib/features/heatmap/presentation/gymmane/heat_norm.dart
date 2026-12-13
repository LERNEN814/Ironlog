import 'heat_levels.dart';

/// Normalisation helpers extracted from GymMane.
///
/// The lesson the app encodes twice: a heat map must normalise against the
/// user's own data, never against an absolute unit. Two strategies are shipped,
/// and they answer different questions:
///
/// * [relativeHeatLevel] — "which muscle did I hit hardest this period?"
///   (GymMane `lib/widgets/body_map.dart:117-128`).
/// * [heatLevelsForPeriod] — "how does today rank inside the window?"
///   (GymMane `lib/state/stats_state.dart:203-219`).

/// Normalises a raw per-muscle value against the period maximum.
///
/// Returns a 0-based ramp index (`0..heatLevels-1`), or `-1` when there is
/// nothing to show yet (`max <= 0`), so callers can fall back to `idleMuscle`.
int relativeHeatLevel(double value, double max) {
  if (value <= 0 || max <= 0) return -1;
  return ((value / max) * (heatLevels - 1)).round().clamp(0, heatLevels - 1);
}

/// Normalises a muscle map to 0..1 against its own maximum, keeping zeroes at
/// zero. Feed the result straight into `BodyHeatMap(intensity: ...)`.
Map<String, double> relativeIntensity(Map<String, double> raw) {
  final top = raw.values.fold<double>(0, (a, b) => b > a ? b : a);
  if (top <= 0) return {for (final k in raw.keys) k: 0};
  return {for (final e in raw.entries) e.key: e.value / top};
}

/// A day-normalised key: date-only, UTC midnight (mirrors GymMane `_dayKey`).
DateTime dayKey(DateTime d) => DateTime.utc(d.year, d.month, d.day);

/// `shiftDays` from GymMane's core state: day arithmetic with no DST drift.
DateTime shiftDays(DateTime d, int by) =>
    DateTime.utc(d.year, d.month, d.day + by);

/// The window of day keys ending at [today], oldest first (length [days]).
List<DateTime> heatmapDays(DateTime today, [int days = kHeatmapDays]) {
  final end = dayKey(today);
  return List.generate(days, (i) => shiftDays(end, i - (days - 1)));
}

/// Bucketed levels for a GitHub-style contribution heatmap.
///
/// [active] days with a workout but no measurable load (e.g. a bodyweight
/// session with no weight entered) still count as activity, so they get level 1
/// instead of looking like a rest day. [load] is the per-day training load.
/// Days with no activity are 0. With fewer than two distinct loads there is
/// nothing to rank, so every active day gets the top bucket.
List<int> heatLevelsForPeriod({
  required List<DateTime> days,
  required Map<DateTime, double> load,
  required Set<DateTime> active,
}) {
  final keys = [for (final d in days) dayKey(d)];
  final lifted = <double>[
    for (final k in keys)
      if ((load[k] ?? 0) > 0) load[k]!
  ]..sort();
  return [
    for (final k in keys)
      if (!active.contains(k))
        0
      else if ((load[k] ?? 0) <= 0)
        1
      else if (lifted.length < 2)
        heatLevels
      else
        1 + (lifted.indexOf(load[k]!) / (lifted.length - 1) * (heatLevels - 1))
            .round(),
  ];
}

/// Progress inside a target: 0 when nothing is done yet, then a faint start
/// colour that ramps toward the top of the palette as [done]/[target] grows.
///
/// This is the "ticked" branch of GymMane's `BodyMap.colorOf`
/// (`body_map.dart:121-127`): an unfinished muscle is never *invisible*, it is
/// a dim ember that brightens as the user works through it.
double completionLevel(double done, double target) {
  if (target <= 0) return 0;
  return (done / target).clamp(0.0, 1.0);
}
