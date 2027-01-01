import 'dart:convert';

import 'package:flutter/services.dart';

/// Presentation-only translations for the bundled exercise catalog.
///
/// Exercise IDs, raw names, equipment values, and muscle IDs remain unchanged
/// in storage and domain calculations. The full catalog is loaded from a
/// reviewable asset; unknown values fall back to their source text.
const _curatedExerciseNameZh = <String, String>{
  '3/4 sit-up': '四分之三仰卧起坐',
  '45° side bend': '45度侧屈',
  'air bike': '空中蹬车',
  'all fours squad stretch': '四足跪姿股四头肌拉伸',
  'alternate heel touchers': '交替触踝',
  'alternate lateral pulldown': '交替侧向下拉',
  'ankle circles': '踝关节绕环',
  'archer pull up': '弓箭手引体向上',
  'archer push up': '弓箭手俯卧撑',
  'assisted standing triceps extension (with towel)': '辅助站姿毛巾臂屈伸',
  'balance board': '平衡板训练',
  'barbell bench press': '杠铃卧推',
  'barbell deadlift': '杠铃硬拉',
  'barbell full squat': '杠铃深蹲',
  'dumbbell bench press': '哑铃卧推',
  'dumbbell deadlift': '哑铃硬拉',
  'dumbbell lateral raise': '哑铃侧平举',
  'dumbbell shoulder press': '哑铃肩推',
  'pull-up': '引体向上',
  'push-up': '俯卧撑',
  'squat': '深蹲',
  'deadlift': '硬拉',
  'bench press': '卧推',
  'plank': '平板支撑',
  'crunch': '卷腹',
  'sit-up': '仰卧起坐',
  'walking lunge': '行走弓步',
  'jump rope': '跳绳',
  'cable straight arm pulldown': '绳索直臂下压',
  'cable straight arm pulldown (with rope)': '绳索直臂下压（绳把）',
  'cable pushdown (with rope attachment)': '绳索下压（绳把）',
  'cable lateral pulldown with v-bar': '三角把手窄握高位下拉',
  'cable one arm bent over row': '单臂绳索俯身划船',
  'cable seated one arm alternate row': '坐姿单臂绳索划船',
  'cable rear delt row (with rope)': '绳索后束划船（面拉）',
  'kneeling push-up (male)': '跪姿俯卧撑',
  'weighted front raise': '杠铃片前平举',
  'band close-grip pulldown': '弹力带窄握高位下拉',
  'band one arm standing low row': '弹力带单臂划船',
  'front plank with twist': '平板支撑',
  'bodyweight incline side plank': '侧平板支撑',
  'rowing machine': '划船机',
  'outdoor cycling': '户外骑行',
  'hiking': '徒步登山',
  'walk': '步行',
  'banded lat pulldown': '弹力带高位下拉',
  'banded row': '弹力带划船',
  'close-grip lat pulldown': '窄握高位下拉',
  'cable bent-over rear delt raise': '绳索俯身后束飞鸟',
  'knee push-up': '跪姿俯卧撑',
  'bodyweight knee push ups': '跪姿俯卧撑',
  'front plank on elbows': '肘撑平板支撑',
  'elbow side plank': '屈肘侧平板支撑',
  'plate front raise': '杠铃片前平举',
  'rope tricep pushdown': '绳索三头下压',
  'single-arm cable row': '单臂绳索划船',
  'side plank': '侧平板支撑',
};

Map<String, String>? _exerciseNameCache;

Future<Map<String, String>> loadExerciseNameTranslations({
  AssetBundle? bundle,
}) async {
  final cached = _exerciseNameCache;
  if (cached != null) return cached;
  final raw = await (bundle ?? rootBundle).loadString(
    'assets/exercises/data/exercise_names_zh.json',
  );
  final decoded = jsonDecode(raw);
  if (decoded is! Map<String, dynamic>) {
    throw const FormatException('动作中文名映射必须是 JSON 对象');
  }
  final translations = <String, String>{
    ...decoded.map((key, value) => MapEntry(key, value as String)),
    ..._curatedExerciseNameZh,
  };
  _exerciseNameCache = Map.unmodifiable(translations);
  return _exerciseNameCache!;
}

/// Synchronous lookup backed by the bundled catalog loaded by the setup flow.
/// Before the asset is ready, curated common translations remain available.
Map<String, String> get exerciseNameZh =>
    _exerciseNameCache ?? _curatedExerciseNameZh;

const equipmentZh = <String, String>{
  'assisted': '辅助器械',
  'band': '弹力带',
  'barbell': '杠铃',
  'body weight': '自重',
  'bosu ball': 'BOSU球',
  'cable': '绳索',
  'cardio': '有氧器械',
  'dumbbell': '哑铃',
  'elliptical machine': '椭圆机',
  'ez barbell': 'EZ杠铃',
  'hammer': '锤式器械',
  'kettlebell': '壶铃',
  'leverage machine': '杠杆器械',
  'medicine ball': '药球',
  'olympic barbell': '奥林匹克杠铃',
  'resistance band': '阻力带',
  'roller': '滚轮',
  'rope': '绳索',
  'skierg machine': '滑雪机',
  'sled machine': '雪橇机',
  'smith machine': '史密斯机',
  'stability ball': '瑜伽球',
  'stationary bike': '固定自行车',
  'stepmill machine': '登阶机',
  'suspension': 'TRX/悬吊带',
  'tire': '轮胎',
  'trap bar': '六角杠铃',
  'upper body ergometer': '上肢功率车',
  'weighted': '负重',
  'wheel roller': '腹肌轮',
};

const bodyPartZh = <String, String>{
  'back': '背部',
  'cardio': '有氧',
  'chest': '胸部',
  'lower arms': '前臂',
  'lower legs': '小腿',
  'neck': '颈部',
  'shoulders': '肩部',
  'upper arms': '上臂',
  'upper legs': '大腿',
  'waist': '腰腹',
};

const muscleZh = <String, String>{
  'abdominals': '腹肌',
  'abductors': '髋外展肌',
  'abs': '腹肌',
  'adductors': '髋内收肌',
  'ankle stabilizers': '踝关节稳定肌',
  'ankles': '踝部',
  'back': '背部',
  'biceps': '肱二头肌',
  'brachialis': '肱肌',
  'calves': '小腿',
  'cardiovascular system': '心肺系统',
  'chest': '胸部',
  'core': '核心肌群',
  'deltoids': '三角肌',
  'delts': '三角肌',
  'feet': '足部',
  'forearms': '前臂',
  'glutes': '臀肌',
  'grip muscles': '握力肌群',
  'groin': '腹股沟',
  'hamstrings': '腘绳肌',
  'hands': '手部',
  'hip flexors': '髋屈肌',
  'inner thighs': '大腿内侧',
  'latissimus dorsi': '背阔肌',
  'lats': '背阔肌',
  'levator scapulae': '提肩胛肌',
  'lower abs': '下腹肌',
  'lower back': '下背部',
  'obliques': '腹斜肌',
  'pectorals': '胸大肌',
  'quadriceps': '股四头肌',
  'quads': '股四头肌',
  'rear deltoids': '后三角肌',
  'rear_deltoids': '后三角肌',
  'rhomboids': '菱形肌',
  'rotator cuff': '肩袖肌群',
  'serratus anterior': '前锯肌',
  'shins': '小腿前侧',
  'shoulders': '肩部',
  'soleus': '比目鱼肌',
  'spine': '脊柱周围',
  'sternocleidomastoid': '胸锁乳突肌',
  'trapezius': '斜方肌',
  'traps': '斜方肌',
  'triceps': '肱三头肌',
  'upper back': '上背部',
  'upper chest': '上胸部',
  'wrist extensors': '腕伸肌',
  'wrist flexors': '腕屈肌',
  'wrists': '腕部',
  'lower_back': '下背部',
};

String localizedExerciseName(String raw) =>
    exerciseNameZh[raw.trim().toLowerCase()] ?? raw;

String localizedEquipment(String? raw) {
  final value = raw?.trim();
  if (value == null || value.isEmpty) return '自重';
  return equipmentZh[value.toLowerCase()] ?? value;
}

String localizedBodyPartName(String raw) =>
    bodyPartZh[raw.trim().toLowerCase()] ?? raw;

String localizedMuscleName(String raw) =>
    muscleZh[raw.trim().toLowerCase()] ?? raw;

String localizedMuscleNames(Iterable<String> values) => values
    .where((value) => value.trim().isNotEmpty)
    .map(localizedMuscleName)
    .join(' · ');

String localizedExerciseSearchText(String raw) =>
    '${raw.toLowerCase()} ${localizedExerciseName(raw).toLowerCase()}';
