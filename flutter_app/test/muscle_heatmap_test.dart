import 'package:flutter_test/flutter_test.dart';

import 'package:ironlog/features/heatmap/domain/ironlog_muscle_mapping.dart';
import 'package:ironlog/features/heatmap/domain/muscle_region.dart';
import 'package:ironlog/features/heatmap/presentation/gymmane/body_art.dart';
import 'package:ironlog/features/heatmap/presentation/gymmane/body_map.dart';
import 'package:ironlog/features/heatmap/presentation/widgets/muscle_heatmap.dart';

void main() {
  test('normalized unified heatmap regions hit front and back muscles', () {
    const designSize = MuscleRegion.designSize;

    final chestRegion = muscleRegions.firstWhere(
      (region) => region.groupId == 'pectorals',
    );
    final chestHit = muscleRegionAt(chestRegion.focus, designSize);
    expect(chestHit?.regionId, 'chest');
    expect(chestHit?.groupId, 'pectorals');

    final gluteRegion = muscleRegions.firstWhere(
      (region) => region.groupId == 'glutes',
    );
    final gluteHit = muscleRegionAt(gluteRegion.focus, designSize);
    expect(gluteHit?.regionId, 'glutes');
    expect(gluteHit?.groupId, 'glutes');

    // Empty background point between the two body silhouettes should not hit.
    expect(muscleRegionAt(const Offset(267.5, 230), designSize), isNull);
  });

  test('every male and female muscle focus stays inside unified fill geometry', () {
    for (final art in [maleBody, femaleBody]) {
      for (final gymId in orderedGymManeMuscleIds) {
        final focus = interiorFocusForMuscle(gymId, art: art);
        expect(focus.dx, inInclusiveRange(0, kBodyW));
        expect(focus.dy, inInclusiveRange(0, kBodyH));
        expect(
          muscleAt(focus, art: art),
          gymId,
          reason: '${art.id}:$gymId focus must hit itself in unified muscleAt',
        );
      }
    }
  });

  test('anatomy ids map lower-body SVG paths and aliases to canonical groups', () {
    expect(MuscleHeatmapColorMapping.groupForSvgId('sartoris_l'), 'quadriceps');
    expect(
      MuscleHeatmapColorMapping.groupForSvgId('adductor_magnus_r'),
      'quadriceps',
    );
    expect(
      MuscleHeatmapColorMapping.groupForSvgId('iliotibial_tract_l'),
      'hamstrings',
    );
    expect(
      MuscleHeatmapColorMapping.groupForSvgId('tibialis_anterior_l'),
      'calves',
    );
    expect(toIronLogMuscleId('chest'), 'pectorals');
    expect(toIronLogMuscleId('back'), 'lats');
    expect(toIronLogMuscleId('lowerback'), 'lower_back');
    expect(toIronLogMuscleId('forearm'), 'forearms');
  });
}
