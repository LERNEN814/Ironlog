import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ironlog/features/exercises/presentation/exercise_localization.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'translates common exercise display names without changing raw values',
    () {
      expect(localizedExerciseName('3/4 sit-up'), '四分之三仰卧起坐');
      expect(localizedExerciseName('alternate lateral pulldown'), '交替侧向下拉');
      expect(localizedExerciseName('unknown exercise'), 'unknown exercise');
    },
  );

  test(
    'translates equipment and muscle labels while preserving unknown values',
    () {
      expect(localizedEquipment('body weight'), '自重');
      expect(localizedEquipment('cable'), '绳索');
      expect(
        localizedMuscleNames(['lats', 'biceps', 'unmapped']),
        '背阔肌 · 肱二头肌 · unmapped',
      );
    },
  );

  test('localized search text includes both Chinese and source text', () {
    final text = localizedExerciseSearchText('air bike');
    expect(text, contains('air bike'));
    expect(text, contains('空中蹬车'));
  });

  test(
    'every unique dataset exercise name has a Chinese translation',
    () async {
      final translations = await loadExerciseNameTranslations();
      final decoded = jsonDecode(
        await rootBundle.loadString('assets/exercises/data/exercises.json'),
      ) as List<dynamic>;
      final names = decoded
          .cast<Map<String, dynamic>>()
          .map((record) => record['name'] as String)
          .toSet();
      final missing = names
          .where((name) => !translations.containsKey(name))
          .toList();

      expect(names, hasLength(1318));
      expect(translations.keys.toSet(), containsAll(names));
      expect(missing, isEmpty);
      expect(
        names.every(
          (name) => translations[name]!.contains(RegExp(r'[\u4e00-\u9fff]')),
        ),
        isTrue,
      );
      expect(
        names.every(
          (name) => !RegExp(r'[A-Za-z]').hasMatch(translations[name]!),
        ),
        isTrue,
      );
    },
  );
}
