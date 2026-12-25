import 'package:fuzzywuzzy/fuzzywuzzy.dart' as fw;

import '../../../core/models/exercise_template.dart';
import '../presentation/exercise_localization.dart';

class _SemanticConcept {
  const _SemanticConcept({required this.triggers, required this.expansions});

  final List<String> triggers;
  final List<String> expansions;
}

const List<_SemanticConcept> _semanticConcepts = <_SemanticConcept>[
  // Chest
  _SemanticConcept(
    triggers: ['练胸', '胸肌', '胸大肌', '胸', 'chest', 'pec', 'pecs', 'pectoral'],
    expansions: ['pectorals', 'chest', '胸大肌', '胸部', '卧推', '飞鸟', '夹胸'],
  ),
  _SemanticConcept(
    triggers: ['上胸', '上斜', 'incline', 'ibp'],
    expansions: ['incline', '上斜', 'pectorals', 'chest'],
  ),
  _SemanticConcept(
    triggers: ['下胸', '下斜', 'decline'],
    expansions: ['decline', 'dip', '下斜', '双杠臂屈伸', 'pectorals'],
  ),
  _SemanticConcept(
    triggers: ['推胸', '卧推', 'bp', 'bench'],
    expansions: ['bench press', 'chest press', '卧推', '推胸'],
  ),
  _SemanticConcept(
    triggers: ['夹胸', '飞鸟', 'fly', 'pec deck'],
    expansions: ['fly', '飞鸟', 'pectorals', 'chest'],
  ),

  // Back
  _SemanticConcept(
    triggers: ['练背', '背肌', '背部', '倒三角', 'back'],
    expansions: ['lats', 'upper back', 'lower_back', '背部', '背阔肌', '下拉', '划船'],
  ),
  _SemanticConcept(
    triggers: ['背阔', '背阔肌', 'lat', 'lats'],
    expansions: ['lats', 'lat', 'pulldown', '背阔肌', '下拉'],
  ),
  _SemanticConcept(
    triggers: ['直臂下压', '直臂下拉', '直臂', 'straight arm'],
    expansions: ['straight arm', 'pullover', '直臂下压', 'lats'],
  ),
  _SemanticConcept(
    triggers: ['高位下拉', '下拉', 'pulldown'],
    expansions: ['pulldown', '下拉', 'lats'],
  ),
  _SemanticConcept(
    triggers: ['划船', 'row'],
    expansions: ['row', '划船', 'upper back', 'lats'],
  ),
  _SemanticConcept(
    triggers: ['下背', '竖脊肌', '护腰', '腰背', 'lower back'],
    expansions: ['lower_back', 'lower back', 'spine', 'back extension', 'deadlift', '下背部'],
  ),
  _SemanticConcept(
    triggers: ['斜方', '斜方肌', '耸肩', 'trap', 'traps', 'shrug'],
    expansions: ['trapezius', 'traps', 'shrug', '斜方肌', '耸肩'],
  ),
  _SemanticConcept(
    triggers: ['引体', '引体向上', 'pullup', 'pull up', 'chinup'],
    expansions: ['pull-up', 'chin-up', '引体向上', 'lats'],
  ),

  // Shoulders
  _SemanticConcept(
    triggers: ['练肩', '肩部', '肩膀', '三角肌', 'shoulder', 'shoulders', 'delt', 'delts'],
    expansions: ['delts', 'deltoids', 'shoulders', '三角肌', '肩部', '肩推', '平举'],
  ),
  _SemanticConcept(
    triggers: ['前束', '前平举', 'front delt', 'front raise'],
    expansions: ['front raise', 'overhead press', 'shoulder press', '前平举', 'delts'],
  ),
  _SemanticConcept(
    triggers: ['中束', '侧平举', '侧束', 'lateral', 'side delt'],
    expansions: ['lateral raise', 'upright row', '侧平举', 'delts'],
  ),
  _SemanticConcept(
    triggers: ['后束', '面拉', 'rear delt', 'face pull'],
    expansions: ['rear delt', 'rear fly', 'reverse fly', '后束', '后侧', 'delts'],
  ),
  _SemanticConcept(
    triggers: ['推肩', '肩推', '推举', 'ohp', 'press'],
    expansions: ['shoulder press', 'overhead press', '肩推', '头顶推举', '推举'],
  ),

  // Legs & Glutes
  _SemanticConcept(
    triggers: ['练腿', '腿部', '大腿', 'legs', 'leg'],
    expansions: ['quadriceps', 'quads', 'hamstrings', 'glutes', 'calves', 'upper legs', '深蹲', '腿'],
  ),
  _SemanticConcept(
    triggers: ['股四', '股四头肌', '大腿前', 'quad', 'quads'],
    expansions: ['quadriceps', 'quads', 'squat', 'leg press', 'leg extension', '股四头肌'],
  ),
  _SemanticConcept(
    triggers: ['腘绳', '腘绳肌', '大腿后', '股二头', 'ham', 'hams', 'hamstring'],
    expansions: ['hamstrings', 'leg curl', 'romanian deadlift', '腘绳肌', '腿弯举'],
  ),
  _SemanticConcept(
    triggers: ['练臀', '翘臀', '臀部', '臀肌', '臀大肌', 'glute', 'glutes'],
    expansions: ['glutes', 'hip thrust', 'glute bridge', '臀肌', '臀桥'],
  ),
  _SemanticConcept(
    triggers: ['臀推', '臀桥', 'hip thrust', 'bridge'],
    expansions: ['glute bridge', 'hip thrust', '臀桥', 'glutes'],
  ),
  _SemanticConcept(
    triggers: ['深蹲', 'sq', 'squat'],
    expansions: ['squat', '深蹲', 'quads', 'glutes'],
  ),
  _SemanticConcept(
    triggers: ['硬拉', 'dl', 'deadlift'],
    expansions: ['deadlift', '硬拉', 'glutes', 'hamstrings', 'lower_back'],
  ),
  _SemanticConcept(
    triggers: ['罗马尼亚', '直腿硬拉', 'rdl'],
    expansions: ['romanian deadlift', 'stiff leg deadlift', 'hamstrings', 'glutes'],
  ),
  _SemanticConcept(
    triggers: ['倒蹬', '腿举', 'leg press'],
    expansions: ['leg press', 'sled', '腿', '推举'],
  ),
  _SemanticConcept(
    triggers: ['小腿', '提踵', 'calf', 'calves'],
    expansions: ['calves', 'calf raise', '小腿', '提踵'],
  ),

  // Arms
  _SemanticConcept(
    triggers: ['手臂', '麒麟臂', '大臂', 'arm', 'arms'],
    expansions: ['upper arms', 'biceps', 'triceps', 'forearms', '弯举', '臂屈伸'],
  ),
  _SemanticConcept(
    triggers: ['二头', '二头肌', '肱二头肌', '弯举', 'bicep', 'biceps', 'curl'],
    expansions: ['biceps', 'curl', '肱二头肌', '弯举'],
  ),
  _SemanticConcept(
    triggers: ['三头', '三头肌', '肱三头肌', '拜拜肉', '臂屈伸', 'tricep', 'triceps'],
    expansions: ['triceps', 'pushdown', 'tricep', 'dip', '肱三头肌', '臂屈伸', '下压'],
  ),
  _SemanticConcept(
    triggers: ['前臂', '小臂', '腕力', '握力', 'forearm', 'forearms'],
    expansions: ['forearms', 'wrist', '前臂'],
  ),

  // Core / Cardio
  _SemanticConcept(
    triggers: ['练腹', '腹肌', '腹部', '马甲线', '人鱼线', '核心', '腰腹', 'core', 'abs'],
    expansions: ['abs', 'obliques', 'waist', 'crunch', 'plank', '腹肌', '卷腹', '抬腿'],
  ),
  _SemanticConcept(
    triggers: ['卷腹', '仰卧起坐', 'crunch', 'situp'],
    expansions: ['crunch', 'sit-up', '卷腹', '仰卧起坐'],
  ),
  _SemanticConcept(
    triggers: ['平板', '平板支撑', 'plank'],
    expansions: ['plank', '平板支撑', 'abs'],
  ),
  _SemanticConcept(
    triggers: ['有氧', '燃脂', '减脂', '心肺', 'cardio'],
    expansions: ['cardio', 'bike', 'elliptical', 'stepmill', 'jump', '有氧', '心肺'],
  ),

  // Equipment
  _SemanticConcept(
    triggers: ['龙门架', '绳索', '滑轮', '拉索', 'cable', 'rope'],
    expansions: ['cable', 'rope', '绳索'],
  ),
  _SemanticConcept(
    triggers: ['固定器械', '器械', '悍马机', '悍马', '坐姿机', 'machine'],
    expansions: ['leverage machine', 'sled machine', 'hammer', '杠杆器械', '史密斯机'],
  ),
  _SemanticConcept(
    triggers: ['史密斯', 'smith'],
    expansions: ['smith machine', '史密斯机'],
  ),
  _SemanticConcept(
    triggers: ['哑铃', 'db', 'dumbbell'],
    expansions: ['dumbbell', '哑铃'],
  ),
  _SemanticConcept(
    triggers: ['杠铃', 'bb', 'barbell'],
    expansions: ['barbell', 'olympic barbell', '杠铃'],
  ),
  _SemanticConcept(
    triggers: ['曲杆', 'w杆', 'ez杆', 'ez'],
    expansions: ['ez barbell', 'EZ杠铃', '曲杆'],
  ),
  _SemanticConcept(
    triggers: ['壶铃', 'kb', 'kettlebell'],
    expansions: ['kettlebell', '壶铃'],
  ),
  _SemanticConcept(
    triggers: ['弹力带', '阻力带', 'band'],
    expansions: ['band', 'resistance band', '弹力带', '阻力带'],
  ),
  _SemanticConcept(
    triggers: ['自重', '徒手', '无器械', 'bodyweight'],
    expansions: ['body weight', '自重'],
  ),
];

/// Searches [candidates] with direct, multi-token, Chinese/English semantic,
/// ordered-subsequence, and `fuzzywuzzy` typo-tolerant matching.
///
/// Preserves the incoming [candidates] ranking order (pinned & frequently used
/// exercises first) whenever match relevance ties.
List<ExerciseTemplate> searchExercises({
  required Iterable<ExerciseTemplate> candidates,
  required String query,
}) {
  final candidateList = candidates.toList(growable: false);
  final rawQuery = query.trim().toLowerCase();
  if (rawQuery.isEmpty) return candidateList;

  final normalizedQuery = _compactWhitespace(rawQuery);
  final compactQuery = normalizedQuery.replaceAll(' ', '');
  final tokens = normalizedQuery
      .split(RegExp(r'[\s,，/|+]+'))
      .where((t) => t.isNotEmpty)
      .toList(growable: false);
  final matchedConcepts = _extractConcepts(normalizedQuery, compactQuery, tokens);
  final useFuzzy = compactQuery.length >= 2;

  final scored = <({ExerciseTemplate exercise, int score, int order})>[];
  for (var i = 0; i < candidateList.length; i++) {
    final exercise = candidateList[i];
    final score = _scoreExercise(
      exercise: exercise,
      normalizedQuery: normalizedQuery,
      compactQuery: compactQuery,
      tokens: tokens,
      concepts: matchedConcepts,
      useFuzzy: useFuzzy,
    );
    if (score >= 52) {
      scored.add((exercise: exercise, score: score, order: i));
    }
  }

  scored.sort((a, b) {
    final cmp = b.score.compareTo(a.score);
    return cmp != 0 ? cmp : a.order.compareTo(b.order);
  });

  return scored.map((entry) => entry.exercise).toList(growable: false);
}

List<_SemanticConcept> _extractConcepts(
  String normalizedQuery,
  String compactQuery,
  List<String> tokens,
) {
  final found = <_SemanticConcept>[];
  for (final concept in _semanticConcepts) {
    final hit = concept.triggers.any((trigger) {
      final t = trigger.toLowerCase();
      if (_isAsciiWord(t)) {
        return tokens.contains(t) ||
            RegExp('\\b${RegExp.escape(t)}\\b').hasMatch(normalizedQuery);
      }
      return compactQuery.contains(t.replaceAll(' ', ''));
    });
    if (hit) found.add(concept);
  }
  return found;
}

class _SearchDoc {
  const _SearchDoc({
    required this.zhName,
    required this.zhCompact,
    required this.enName,
    required this.corpus,
  });

  final String zhName;
  final String zhCompact;
  final String enName;
  final String corpus;
}

final Map<String, _SearchDoc> _searchDocCache = <String, _SearchDoc>{};

_SearchDoc _docForExercise(ExerciseTemplate exercise) {
  final zhName = localizedExerciseName(exercise.name).toLowerCase();
  final key =
      '${exercise.id}|$zhName|${exercise.equipment ?? ''}|${exercise.bodyPart ?? ''}|${exercise.targetMuscleIds.length}';
  return _searchDocCache.putIfAbsent(key, () {
    final zhCompact = zhName.replaceAll(' ', '');
    final enName = exercise.name.toLowerCase();
    final part = exercise.bodyPart?.trim().toLowerCase() ?? '';
    final partZh =
        part.isEmpty ? '' : localizedBodyPartName(part).toLowerCase();
    final equipment = exercise.equipment?.trim().toLowerCase() ?? '';
    final equipmentZh = localizedEquipment(exercise.equipment).toLowerCase();
    final musclesEn = exercise.targetMuscleIds
        .map((m) => m.toLowerCase())
        .join(' ');
    final musclesZh = localizedMuscleNames(
      exercise.targetMuscleIds,
    ).toLowerCase();
    final corpus =
        '$zhName $zhCompact $enName $part $partZh $equipment $equipmentZh $musclesEn $musclesZh';
    return _SearchDoc(
      zhName: zhName,
      zhCompact: zhCompact,
      enName: enName,
      corpus: corpus,
    );
  });
}

int _scoreExercise({
  required ExerciseTemplate exercise,
  required String normalizedQuery,
  required String compactQuery,
  required List<String> tokens,
  required List<_SemanticConcept> concepts,
  required bool useFuzzy,
}) {
  final doc = _docForExercise(exercise);
  final zhCompact = doc.zhCompact;
  final enName = doc.enName;
  final corpus = doc.corpus;

  // 1. Exact & substring name matches
  if (zhCompact == compactQuery || enName == normalizedQuery) {
    return 1000;
  }
  if (zhCompact.startsWith(compactQuery) || enName.startsWith(normalizedQuery)) {
    return 940;
  }
  if (zhCompact.contains(compactQuery) || enName.contains(normalizedQuery)) {
    return 880;
  }

  // 2. Unordered multi-token direct hit (e.g. "哑铃 卧推" / "cable pulldown")
  if (tokens.length > 1 && tokens.every(corpus.contains)) {
    return 820;
  }
  if (corpus.contains(normalizedQuery) || corpus.contains(compactQuery)) {
    return 760;
  }

  var bestScore = 0;

  // 3. Semantic concept matches (single or multi-concept e.g. "哑铃练胸")
  if (concepts.isNotEmpty) {
    var conceptHits = 0;
    for (final concept in concepts) {
      final matched = concept.expansions.any(
        (exp) => corpus.contains(exp.toLowerCase()),
      );
      if (matched) conceptHits++;
    }
    if (conceptHits == concepts.length) {
      final coverageBonus = concepts.length >= 2 ? 780 : 660;
      bestScore = coverageBonus;
    } else if (conceptHits > 0 && concepts.length >= 2) {
      final partial = 520 + (conceptHits * 80 ~/ concepts.length);
      if (partial > bestScore) bestScore = partial;
    }
  }

  // 4. Ordered subsequence match (great for abbreviated Chinese like "直臂压")
  if (compactQuery.length >= 2 &&
      (_isOrderedSubsequence(compactQuery, zhCompact) ||
          _isOrderedSubsequence(compactQuery, enName.replaceAll(' ', '')))) {
    const subseqScore = 640;
    if (subseqScore > bestScore) bestScore = subseqScore;
  }

  // 5. Fuzzy typo / partial match via fuzzywuzzy (weighted nicely under direct)
  if (useFuzzy) {
    final zhFuzzy = _isAsciiWord(compactQuery)
        ? 0
        : fw.partialRatio(compactQuery, zhCompact);
    final enFuzzy = _isAsciiWord(compactQuery)
        ? fw.tokenSetRatio(normalizedQuery, enName)
        : 0;
    final enPartial = _isAsciiWord(compactQuery)
        ? fw.partialRatio(normalizedQuery, enName)
        : 0;
    final fuzzyRaw = [
      zhFuzzy,
      enFuzzy,
      enPartial,
    ].reduce((a, b) => a > b ? a : b);
    if (fuzzyRaw >= 68) {
      final scaled = 450 + ((fuzzyRaw - 68) * 6);
      if (scaled > bestScore) bestScore = scaled;
    }
  }

  // Keep equal relevance buckets cleanly grouped by 20-point tiers so
  // upstream pinned + usage ranking acts as the natural tie-breaker.
  if (bestScore == 0) return 0;
  return (bestScore ~/ 20) * 20;
}

bool _isOrderedSubsequence(String needle, String haystack) {
  if (needle.isEmpty || needle.length > haystack.length) return false;
  var n = 0;
  for (var h = 0; h < haystack.length && n < needle.length; h++) {
    if (haystack.codeUnitAt(h) == needle.codeUnitAt(n)) {
      n++;
    }
  }
  return n == needle.length;
}

bool _isAsciiWord(String input) => RegExp(r'^[a-z0-9\s-]+$').hasMatch(input);

String _compactWhitespace(String input) =>
    input.replaceAll(RegExp(r'\s+'), ' ').trim();
