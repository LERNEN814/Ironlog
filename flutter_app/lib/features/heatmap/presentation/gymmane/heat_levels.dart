/// Heat scale constants lifted verbatim from GymMane's `lib/state/fit_core.dart`
/// (lines 24-34) plus the repaint fingerprint from `lib/widgets/body_map.dart`.
library;

/// Calendar heatmaps look back this many days.
const int kHeatmapDays = 84;

/// Four buckets, not a continuous gradient: easier to read, cheaper to paint.
const int heatLevels = 4;

/// Maps a normalised 0..1 intensity to one of [heatLevels] buckets.
///
/// Deliberately uses naked thresholds rather than `floor(v * 4)` so that
/// exactly 0.25 / 0.5 / 0.75 land in the upper bucket — the original app relies
/// on this for its "+1 level" comparisons.
int heatLevel(double v) {
  if (v <= 0) return 0;
  if (v < 0.25) return 1;
  if (v < 0.5) return 2;
  if (v < 0.75) return 3;
  return 4;
}

/// Stable, cheap fingerprint of a muscle->intensity map.
///
/// Values are quantised to 1% before formatting, so a 0.004 wobble does not
/// force a repaint while a 0.01 change does. Keys are sorted so the token does
/// not depend on map iteration order.
String heatToken(Map<String, double> intensity) {
  final keys = intensity.keys.toList()..sort();
  return keys.map((k) => '$k${(intensity[k]! * 100).round()}').join(',');
}
