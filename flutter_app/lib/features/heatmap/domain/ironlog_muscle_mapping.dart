import '../presentation/gymmane/body_art.dart';
import '../presentation/gymmane/svg_path.dart';

/// Bidirectional muscle ID mapping between IronLog's canonical storage/catalog
/// IDs and GymMane's 14 anatomical SVG-path IDs (`body_svg.dart` / `body_svg_female.dart`).
const Map<String, String> ironLogToGymManeMuscleMap = <String, String>{
  'pectorals': 'chest',
  'chest': 'chest',
  'deltoids': 'shoulders',
  'delts': 'shoulders',
  'shoulders': 'shoulders',
  'rear_deltoids': 'shoulders',
  'biceps': 'biceps',
  'triceps': 'triceps',
  'forearms': 'forearm',
  'forearm': 'forearm',
  'abs': 'abdomen',
  'abdomen': 'abdomen',
  'waist': 'abdomen',
  'core': 'abdomen',
  'obliques': 'obliques',
  'quadriceps': 'quads',
  'quads': 'quads',
  'adductors': 'quads',
  'calves': 'calves',
  'legs': 'calves',
  'trapezius': 'trapezius',
  'traps': 'trapezius',
  'lats': 'back',
  'back': 'back',
  'upper back': 'back',
  'upper_back': 'back',
  'lower_back': 'lowerback',
  'lower back': 'lowerback',
  'lowerback': 'lowerback',
  'spine': 'lowerback',
  'hamstrings': 'hamstrings',
  'glutes': 'glutes',
  'abductors': 'glutes',
};

const Map<String, String> gymManeToIronLogMuscleMap = <String, String>{
  'chest': 'pectorals',
  'shoulders': 'deltoids',
  'biceps': 'biceps',
  'triceps': 'triceps',
  'forearm': 'forearms',
  'abdomen': 'abs',
  'obliques': 'obliques',
  'quads': 'quadriceps',
  'calves': 'calves',
  'trapezius': 'trapezius',
  'back': 'lats',
  'lowerback': 'lower_back',
  'hamstrings': 'hamstrings',
  'glutes': 'glutes',
};

const Map<String, String> gymManeMuscleLabelsZh = <String, String>{
  'chest': '胸大肌',
  'shoulders': '三角肌',
  'biceps': '肱二头肌',
  'triceps': '肱三头肌',
  'forearm': '前臂',
  'abdomen': '腹肌',
  'obliques': '腹外斜肌',
  'quads': '股四头肌',
  'calves': '小腿',
  'trapezius': '斜方肌',
  'back': '背阔肌',
  'lowerback': '下背',
  'hamstrings': '腘绳肌',
  'glutes': '臀肌',
};

/// Ordered canonical anatomical keys supported by [BodyArt].
const List<String> orderedGymManeMuscleIds = <String>[
  'chest',
  'shoulders',
  'biceps',
  'forearm',
  'abdomen',
  'obliques',
  'quads',
  'calves',
  'trapezius',
  'back',
  'triceps',
  'lowerback',
  'glutes',
  'hamstrings',
];

/// Converts any IronLog muscle/region ID (or exercise dataset alias) to the
/// matching GymMane SVG key, or returns `null` if unknown.
String? toGymManeMuscleId(String? raw) {
  if (raw == null) return null;
  final key = raw.trim().toLowerCase();
  if (key.isEmpty) return null;
  final direct = ironLogToGymManeMuscleMap[key];
  if (direct != null) return direct;
  // Support legacy IronLog regionIds like `front_pectoral_left` or `back_lat_right`.
  if (key.contains('pectoral') || key.contains('chest')) return 'chest';
  if (key.contains('deltoid') || key.contains('shoulder')) return 'shoulders';
  if (key.contains('biceps')) return 'biceps';
  if (key.contains('triceps')) return 'triceps';
  if (key.contains('forearm')) return 'forearm';
  if (key.contains('oblique')) return 'obliques';
  if (key.contains('abs') || key.contains('abdom')) return 'abdomen';
  if (key.contains('quad')) return 'quads';
  if (key.contains('calf') || key.contains('calves')) return 'calves';
  if (key.contains('trap')) return 'trapezius';
  if (key.contains('lower_back') || key.contains('lowerback')) {
    return 'lowerback';
  }
  if (key.contains('lat') || key.contains('back')) return 'back';
  if (key.contains('hamstring')) return 'hamstrings';
  if (key.contains('glute')) return 'glutes';
  return null;
}

/// Converts a GymMane SVG key (`chest`, `back`, ...) to IronLog's canonical
/// muscle group ID (`pectorals`, `lats`, ...).
String toIronLogMuscleId(String gymManeId) =>
    gymManeToIronLogMuscleMap[gymManeId] ?? gymManeId;

/// Converts normalized IronLog muscle load scores into GymMane SVG-keyed scores,
/// taking the highest score if multiple aliases map to the same SVG group.
Map<String, double> mapIronLogScoresToGymMane(Map<String, double> scores) {
  if (scores.isEmpty) return const <String, double>{};
  final mapped = <String, double>{};
  for (final entry in scores.entries) {
    final gymId = toGymManeMuscleId(entry.key);
    if (gymId == null) continue;
    final clamped = entry.value.clamp(0.0, 1.0).toDouble();
    final existing = mapped[gymId] ?? 0.0;
    if (clamped > existing) {
      mapped[gymId] = clamped;
    }
  }
  return mapped;
}

/// Maps [exerciseTargetMuscleIds] into distinct GymMane primary & secondary keys.
({List<String> primary, List<String> secondary}) mapExerciseTargetMuscles(
  List<String> targetMuscleIds,
) {
  final primary = <String>[];
  final secondary = <String>[];
  for (var i = 0; i < targetMuscleIds.length; i++) {
    final gymId = toGymManeMuscleId(targetMuscleIds[i]);
    if (gymId == null) continue;
    if (i == 0) {
      if (!primary.contains(gymId)) primary.add(gymId);
    } else if (!primary.contains(gymId) && !secondary.contains(gymId)) {
      secondary.add(gymId);
    }
  }
  return (primary: primary, secondary: secondary);
}

/// Returns true when the anatomical fills for [gymManeId] lie predominantly on
/// the posterior (`back`) half of the `535x462` body canvas.
bool isBackMuscle(String gymManeId, {BodyArt? art}) {
  const half = 535.0 / 2;
  final target = art ?? maleBody;
  for (final d in target.fills[gymManeId] ?? const <String>[]) {
    if (svgPath(d).getBounds().center.dx >= half) {
      return true;
    }
  }
  return const {'trapezius', 'back', 'triceps', 'lowerback', 'glutes', 'hamstrings'}
      .contains(gymManeId);
}
