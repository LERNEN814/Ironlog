import 'dart:typed_data';
import 'dart:ui';

import '../presentation/gymmane/body_art.dart';
import '../presentation/gymmane/body_map.dart';
import '../presentation/gymmane/body_svg.dart';
import '../presentation/gymmane/svg_path.dart';
import 'ironlog_muscle_mapping.dart';

enum MuscleView { front, back }

enum MuscleSide { left, right, bilateral }

typedef DesignPathBuilder = Path Function();

/// Independently drawable and hittable muscle group inside the unified
/// `535x462` GymMane anatomical design space.
class MuscleRegion {
  const MuscleRegion({
    required this.id,
    required this.regionId,
    required this.label,
    required this.view,
    required this.side,
    required this.builder,
    required this.focus,
    this.muscleId,
  });

  final String id;
  final String regionId;
  final String label;
  final MuscleView view;
  final MuscleSide side;
  final DesignPathBuilder builder;
  final Offset focus;
  final String? muscleId;

  /// Canonical IronLog muscle group ID (`pectorals`, `lats`, `quadriceps`, etc.).
  String get groupId => muscleId ?? id;

  /// Unified GymMane `BodyArt` key (`chest`, `back`, `quads`, etc.).
  String get gymManeId => id;

  Path path(Size size) => builder().transform(_designMatrix(size));

  Offset designToCanvas(Offset point, Size size) => Offset(
    point.dx * size.width / designSize.width,
    point.dy * size.height / designSize.height,
  );

  static const Size designSize = Size(bodyViewW, bodyViewH);

  static Float64List _designMatrix(Size size) {
    final sx = size.width / designSize.width;
    final sy = size.height / designSize.height;
    return Float64List.fromList(<double>[
      sx,
      0,
      0,
      0,
      0,
      sy,
      0,
      0,
      0,
      0,
      1,
      0,
      0,
      0,
      0,
      1,
    ]);
  }
}

final Map<String, Offset> _focusCache = <String, Offset>{};

/// Finds a deterministic interior point inside the first fill & hit polygon for
/// [gymManeId] on [art] so programmatic tap tests and geometry assertions always
/// land strictly inside the rendered muscle silhouette.
Offset interiorFocusForMuscle(String gymManeId, {BodyArt? art}) {
  final target = art ?? maleBody;
  return _focusCache.putIfAbsent('${target.id}:$gymManeId', () {
    final fills = target.fills[gymManeId] ?? const <String>[];
    final hits = target.hits[gymManeId];
    final hasExplicitHits = hits != null && hits.isNotEmpty;

    bool isValidPoint(Offset pt) {
      final inFill = fills.any((d) => svgPath(d).contains(pt));
      if (!inFill) return false;
      if (!hasExplicitHits) return true;
      return hits.any((d) => svgPath(d).contains(pt));
    }

    for (final d in fills) {
      final path = svgPath(d);
      final bounds = path.getBounds();
      final center = bounds.center;
      if (isValidPoint(center)) return center;
      for (var row = 1; row <= 7; row++) {
        for (var col = 1; col <= 7; col++) {
          final candidate = Offset(
            bounds.left + bounds.width * (col / 8),
            bounds.top + bounds.height * (row / 8),
          );
          if (isValidPoint(candidate)) return candidate;
        }
      }
      if (path.contains(center)) return center;
    }

    if (hasExplicitHits) {
      return svgPath(hits.first).getBounds().center;
    }
    return const Offset(bodyViewW / 2, bodyViewH / 2);
  });
}

Path _buildCombinedPath(String gymManeId) {
  final combined = Path();
  for (final d in maleBody.fills[gymManeId] ?? const <String>[]) {
    combined.addPath(svgPath(d), Offset.zero);
  }
  return combined;
}

/// All 14 canonical anatomical regions shared across Home heatmap, Workout
/// Setup picker, Exercise Explorer picker, and Exercise Detail preview.
final List<MuscleRegion> muscleRegions = <MuscleRegion>[
  for (final gymId in orderedGymManeMuscleIds)
    MuscleRegion(
      id: gymId,
      regionId: gymId,
      muscleId: toIronLogMuscleId(gymId),
      label: gymManeMuscleLabelsZh[gymId] ?? gymId,
      view: isBackMuscle(gymId) ? MuscleView.back : MuscleView.front,
      side: MuscleSide.bilateral,
      builder: () => _buildCombinedPath(gymId),
      focus: interiorFocusForMuscle(gymId),
    ),
];

final Map<String, MuscleRegion> _regionsByGymId = <String, MuscleRegion>{
  for (final region in muscleRegions) region.id: region,
};

/// Resolves a [MuscleRegion] for any [gymManeId] (`chest`, `quads`, ...) using
/// geometry from [art] (defaults to [maleBody]).
MuscleRegion? muscleRegionForGymManeId(String gymManeId, {BodyArt? art}) {
  final target = art ?? maleBody;
  if (target.id == maleBody.id) {
    return _regionsByGymId[gymManeId];
  }
  final canonical = _regionsByGymId[gymManeId];
  if (canonical == null) return null;
  return MuscleRegion(
    id: canonical.id,
    regionId: canonical.regionId,
    muscleId: canonical.muscleId,
    label: canonical.label,
    view: canonical.view,
    side: canonical.side,
    builder: () {
      final path = Path();
      for (final d in target.fills[gymManeId] ?? const <String>[]) {
        path.addPath(svgPath(d), Offset.zero);
      }
      return path;
    },
    focus: interiorFocusForMuscle(gymManeId, art: target),
  );
}

/// Hit-tests [point] inside a canvas of [size] against the unified GymMane
/// anatomical paths. When [view] is specified, matches only muscles on that half.
MuscleRegion? muscleRegionAt(
  Offset point,
  Size size, {
  MuscleView? view,
  BodyArt? art,
}) {
  if (size.width <= 0 || size.height <= 0) return null;
  final designPoint = Offset(
    point.dx * MuscleRegion.designSize.width / size.width,
    point.dy * MuscleRegion.designSize.height / size.height,
  );
  final target = art ?? maleBody;
  final hitId = muscleAt(designPoint, art: target);
  if (hitId == null) return null;
  final region = muscleRegionForGymManeId(hitId, art: target);
  if (region == null) return null;
  if (view != null && region.view != view) return null;
  return region;
}
