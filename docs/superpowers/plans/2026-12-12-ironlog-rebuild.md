# IronLog UI, Motion, 1RM & Workout Rebuild Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Rebuild IronLog's Flutter UI with adaptive Light/Dark layered Liquid Glass & spring motion, modularize the 2,847-line `dashboard_page.dart`, add flexible gym-floor workout features (`-30s/+30s` Bluetooth-headphone rest timer, in-workout exercise swap, frequent-top exercise selection, post-workout sleep/energy check-in), and implement a 5-algorithm multi-set volume-aware 1RM engine.

**Architecture:** Riverpod 2 + Hive CE + Freezed modular feature architecture under `flutter_app/lib/` (`core/` + `features/{shell,home,heatmap,workout,exercises,analytics,settings}`), wrapping `flutter_liquid_glasses: ^0.1.3` inside `IronGlassSurface` (floating chrome only; lightweight rounded cards for scrolling lists) and bridging Android `USAGE_MEDIA` + `AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK` rest audio via `MethodChannel("ironlog/audio")` + `RestTimerForegroundService`.

**Tech Stack:** Flutter 3.50.0, Dart 3.14.0, Riverpod 2, Hive CE, Freezed 4 / json_serializable, `flutter_liquid_glasses: ^0.1.3`, `fl_chart`, `flutter_svg`, Android Kotlin (`AudioTrack`, `AudioManager`, `Service`).

**Spec:** [2026-12-12-ironlog-rebuild-design.md](file:///E:/Project/Ironlog/docs/superpowers/specs/2026-12-12-ironlog-rebuild-design.md)

## Global Constraints

- Flutter `3.50.0` / Dart `3.14.0`, Android-first (`minSdk 24`, `compileSdk/targetSdk 36`, Impeller enabled by default).
- Offline-first: NO `INTERNET`, NO `USE_EXACT_ALARM`, NO `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS`. `RestTimerForegroundService` runs only while a rest timer is actively counting down and calls `stopSelf()` immediately upon finish/skip/cancel.
- Canonical weight storage: `ExerciseSet.weight` is ALWAYS persisted in kilograms (`kg`); `ExerciseSet.unit` records only user entry/display unit preference. Convert `lb -> kg` on save and `kg -> lb` on display only.
- Backward-compatible Hive CE & JSON backup schema: all new fields are nullable or carry `@Default(...)`; `BackupCodec.decodeJson` accepts `backupVersion` `1` or `2` and exports `backupVersion: 1`.
- Large exercise assets (`assets/exercises/images/`, `videos/`, `data/exercises.json`) remain local and gitignored; Exercise Detail & Settings About MUST display `© Gym visual - https://gymvisual.com/`.
- Layered Liquid Glass rule: NEVER apply `flutter_liquid_glasses` `GlassSurface` (`ImageFilter.shader`) to repeating cards inside scrolling lists; use `IronGlassTier.floating` only on floating bars/capsules/sheets and `IronGlassTier.card` for list cards.
- Rest timer adjustment buttons are strictly `-30s` and `+30s` (never `±15s`); default alert mode is `RestAlertMode.headphoneOnly` (`USAGE_MEDIA` + `AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK`, gated on connected headset devices, falling back to vibration if no headset connected).
- Zero errors and zero warnings in `flutter analyze`, and all unit + widget tests pass via `flutter test --concurrency=1`.

## Review Focus

1. **Legacy v1.0.5 `lb` set double-conversion**: A v1.0.5 `ExerciseSet` with `weight: 80` (already stored in `kg`) and `unit: WeightUnit.lb` must yield the same 1RM as `unit: WeightUnit.kg` (never halved by `* 0.45359237`), and `ActiveWorkoutPage` entering `176.4 lb` must persist `~80.0 kg`. *(Pinned in Task 2 & Task 7)*
2. **1RM extreme rep/set boundary safety**: `10×12 @ 80kg` must cap multi-set bonus at `+3.0` effective reps; `reps: 35` must clamp `r_eff` to `30` so Brzycki never divides by zero; warmup-only sessions return `null`; explicit `rpe: 7` reconciles with multi-set bonus without double-counting. *(Pinned in Task 2)*
3. **Rest timer `-30s` floor, `+30s` ceiling, wall-clock jump, and headless host fallback**: `-30s` when `remaining <= 30s` finishes immediately without negative seconds; `+30s` caps at `600s`; resuming after wall-clock passes `endTimeUtc` triggers completion exactly once; `MissingPluginException` on `ironlog/audio` returns `false` without throwing. *(Pinned in Task 4)*
4. **In-workout exercise swap preserving completed sets**: Swapping Exercise A -> Exercise B when A has 2 completed sets and 2 incomplete sets keeps A's 2 completed sets intact in `session.sets` and creates B for the remaining work; swapping when A has 0 completed sets replaces A cleanly in `session.exerciseOrder`. *(Pinned in Task 7)*
5. **Legacy/corrupt `AppSettings` and v1 `BackupBundle` deserialization**: Old `AppSettings` JSON lacking new fields (`defaultRestSeconds`, `restAlertMode`, `pinnedExerciseIds`, `exerciseRestSeconds`) preserves explicit `'dark'` theme while filling safe defaults (`90`, `headphoneOnly`, `[]`, `{}`); missing `themeMode` defaults to `'system'`; corrupt JSON falls back cleanly to `AppSettings.defaults`. *(Pinned in Task 1)*

---

### Task 1: Data Model v2 Extensions, `AppSettings` v2, and Backup Compatibility

**Files:**
- Modify: `flutter_app/lib/core/models/domain_enums.dart:1-37`
- Modify: `flutter_app/lib/core/models/exercise_set.dart:1-35`
- Modify: `flutter_app/lib/core/models/workout_session.dart:1-40`
- Modify: `flutter_app/lib/core/settings/app_settings.dart:1-100`
- Modify: `flutter_app/lib/core/providers/settings_providers.dart:1-70`
- Modify: `flutter_app/lib/core/export/backup_codec.dart:11-29`
- Test: `flutter_app/test/core/models_repository_test.dart`
- Test: `flutter_app/test/core/settings_store_test.dart`

**Interfaces:**
- Consumes: Existing Freezed models (`ExerciseSet`, `WorkoutSession`, `BackupBundle`), `SettingsStore`, `AppSettingsNotifier`.
- Produces:
  - `enum SetType { working, warmup, drop, failure }`
  - `enum RestAlertMode { headphoneOnly, mediaAuto, vibrateOnly, silent }`
  - `ExerciseSet` with `@Default(SetType.working) SetType setType`
  - `WorkoutSession` with `int? sleepQuality`, `int? energyLevel`, `@Default(2) int schemaVersion`
  - `AppSettings` with `themeMode = 'system'`, `defaultRestSeconds = 90`, `restAlertMode = RestAlertMode.headphoneOnly`, `restVibrationEnabled = true`, `pinnedExerciseIds = const <String>[]`, `exerciseRestSeconds = const <String, int>{}`
  - `AppSettingsNotifier` methods: `setDefaultRestSeconds(AppSettings, int)`, `setRestAlertMode(AppSettings, RestAlertMode)`, `setRestVibrationEnabled(AppSettings, bool)`, `togglePinnedExercise(AppSettings, String exerciseId)`, `setExerciseRestSeconds(AppSettings, String exerciseId, int? seconds)`
  - `BackupCodec.decodeJson` accepting `backupVersion` `1` or `2`.

- [ ] **Step 1: Write failing model, settings, and backup compatibility tests**

Add tests in `flutter_app/test/core/models_repository_test.dart` and `flutter_app/test/core/settings_store_test.dart`:
- `test('v1 WorkoutSession & ExerciseSet JSON deserialize with v2 defaults', ...)` checking `setType == SetType.working`, `sleepQuality == null`, `energyLevel == null`
- `test('v2 WorkoutSession round-trips sleepQuality, energyLevel, and SetType', ...)` checking `sleepQuality: 4`, `energyLevel: 5`, `SetType.drop`
- `test('BackupCodec.decodeJson accepts backupVersion 1 and 2 and rejects 3', ...)`
- `test('AppSettings preserves explicit dark theme from v1 JSON while missing themeMode defaults to system', ...)` (Review Focus #5)
- `test('AppSettings round-trips restAlertMode, pinnedExerciseIds, and exerciseRestSeconds and handles corrupt store safely', ...)` (Review Focus #5)

- [ ] **Step 2: Run tests to verify they fail**

Run from `E:\Project\Ironlog\flutter_app`:
`flutter test --concurrency=1 test/core/models_repository_test.dart test/core/settings_store_test.dart`
Expected: FAIL with undefined `SetType`, `RestAlertMode`, `sleepQuality`, `energyLevel`, `pinnedExerciseIds`, etc.

- [ ] **Step 3: Implement model extensions, `AppSettings`, `AppSettingsNotifier`, and `BackupCodec` update**

1. Add `@JsonEnum()` / `@JsonValue(...)` enums `SetType` and `RestAlertMode` in `domain_enums.dart`.
2. Add `@Default(SetType.working) SetType setType` to `ExerciseSet` (`exercise_set.dart`).
3. Add `int? sleepQuality`, `int? energyLevel`, and `@Default(2) int schemaVersion` to `WorkoutSession` (`workout_session.dart`).
4. Run `dart run build_runner build --delete-conflicting-outputs` in `flutter_app` to regenerate `.freezed.dart` and `.g.dart`.
5. Update `AppSettings` (`app_settings.dart`) with default `themeMode = 'system'`, `defaultRestSeconds = 90` (clamped `30..600`), `restAlertMode = RestAlertMode.headphoneOnly`, `restVibrationEnabled = true`, `pinnedExerciseIds`, `exerciseRestSeconds`, `toJson()`, `fromJson()` (preserving explicit `'dark'`/`'light'`, defaulting missing/empty `themeMode` to `'system'`), `==`, and `hashCode`.
6. Add mutation methods on `AppSettingsNotifier` (`settings_providers.dart`).
7. Update `BackupCodec.decodeJson` (`backup_codec.dart`) to allow `backupVersion` `1` or `2`.

- [ ] **Step 4: Run tests to verify they pass**

Run: `flutter test --concurrency=1 test/core/models_repository_test.dart test/core/settings_store_test.dart`
Expected: PASS (all tests green).

- [ ] **Step 5: Commit**

```bash
git add flutter_app/lib/core/models/ flutter_app/lib/core/settings/ flutter_app/lib/core/providers/settings_providers.dart flutter_app/lib/core/export/backup_codec.dart flutter_app/test/core/
git commit -m "feat(core): extend v2 models, AppSettings, and backup v1/v2 compatibility"
```

---

### Task 2: Multi-Algorithm Volume-Aware 1RM Engine & History Filter Extraction

**Files:**
- Create: `flutter_app/lib/features/analytics/domain/one_rm_calculator.dart`
- Create: `flutter_app/lib/features/analytics/domain/personal_records.dart`
- Create: `flutter_app/lib/features/analytics/domain/workout_history_filter.dart`
- Modify: `flutter_app/lib/features/workout/application/personal_records.dart:1-20` (re-export `../../analytics/domain/personal_records.dart`)
- Modify: `flutter_app/lib/features/dashboard/presentation/dashboard_page.dart:42-125` (delegate/re-export `workout_history_filter.dart` temporarily until Task 8 deletes `dashboard_page.dart`)
- Modify: `flutter_app/test/workout_history_filter_test.dart:7`
- Create: `flutter_app/test/one_rm_calculator_test.dart`

**Interfaces:**
- Consumes: `WorkoutSession`, `ExerciseSet`, `ExerciseTemplate`, `SetType`.
- Produces:
  - `enum OneRmFormula { epley, brzycki, wathan, lombardi, oconner }`
  - `class FormulaEstimate { final OneRmFormula formula; final double singleSetKg; final double adjustedKg; final double weight; }`
  - `class SessionOneRmEstimate { final String sessionId; final DateTime date; final double topSetWeightKg; final int topSetReps; final int qualifyingSetCount; final double singleSetCompositeKg; final double compositeKg; final double multiSetBonusKg; final double confidenceLowKg; final double confidenceHighKg; final List<FormulaEstimate> breakdown; }`
  - `class ExerciseOneRmSummary { final String exerciseId; final SessionOneRmEstimate peak; final SessionOneRmEstimate latest; final List<SessionOneRmEstimate> history; }`
  - `class OneRmCalculator`:
    - `static double formulaKg(OneRmFormula formula, double weightKg, double effectiveReps)`
    - `static Map<OneRmFormula, double> formulaWeightsForReps(double effectiveReps)`
    - `static SessionOneRmEstimate? estimateSession(WorkoutSession session, String exerciseId)`
    - `static ExerciseOneRmSummary? summarizeExercise(Iterable<WorkoutSession> sessions, String exerciseId)`
  - `personalRecordsByExercise(Iterable<WorkoutSession>) -> Map<String, double>`
  - `detectNewWeightPrs({required WorkoutSession session, required Iterable<WorkoutSession> priorSessions}) -> Set<String>`
  - `detectNewOneRmPrs({required WorkoutSession session, required Iterable<WorkoutSession> priorSessions}) -> Map<String, SessionOneRmEstimate>`
  - `uniqueExerciseTemplatesById`, `uniqueNonEmptyIds`, `orderExerciseTemplates`, `filterWorkoutSessions` in `workout_history_filter.dart`.

- [ ] **Step 1: Write failing 1RM & PR tests (`test/one_rm_calculator_test.dart`) and update filter test import**

In `flutter_app/test/one_rm_calculator_test.dart`:
- `test('1x1 @ 100kg returns 100.0 across all formulas', ...)`
- `test('distinguishes 1x12 @ 80kg vs 5x12 @ 80kg with bounded multi-set bonus', ...)` verifying:
  - `1x12 @ 80kg` -> `qualifyingSetCount == 1`, `multiSetBonusKg == 0.0`, `compositeKg` close to `110.9` (`closeTo(110.9, 0.4)`)
  - `5x12 @ 80kg` -> `qualifyingSetCount == 5`, `compositeKg` close to `116.4` (`closeTo(116.4, 0.5)`), `multiSetBonusKg > 4.5`
- `test('legacy v1.0.5 set with unit lb yields identical kg 1RM without double conversion', ...)` (Review Focus #1)
- `test('caps multi-set bonus at +3.0 reps for 10x12, clamps reps 35 to 30, returns null for warmup-only, and reconciles explicit RPE', ...)` (Review Focus #2)
- `test('summarizeExercise tracks peak vs latest and detectNewOneRmPrs / detectNewWeightPrs behave accurately', ...)`
Update `flutter_app/test/workout_history_filter_test.dart` line 7 to import `package:ironlog/features/analytics/domain/workout_history_filter.dart`.

- [ ] **Step 2: Run tests to verify they fail**

Run: `flutter test --concurrency=1 test/one_rm_calculator_test.dart test/workout_history_filter_test.dart`
Expected: FAIL because `one_rm_calculator.dart` and `workout_history_filter.dart` do not exist yet.

- [ ] **Step 3: Implement `one_rm_calculator.dart`, `personal_records.dart`, and `workout_history_filter.dart`**

Implement the exact formulas, rep-range weighting (`<=5`, `5<r<=10`, `>10`), log-diminishing multi-set bonus (`1.45 * ln(N_qual)` with rep-range `alpha` and explicit RPE reconciliation capped at `3.0`), `summarizeExercise` (sorted chronologically), PR detectors (`detectNewWeightPrs`, `detectNewOneRmPrs`), and move pure filter/order helpers out of `dashboard_page.dart` (keeping re-exports in `personal_records.dart` and `dashboard_page.dart`).

- [ ] **Step 4: Run tests to verify they pass**

Run: `flutter test --concurrency=1 test/one_rm_calculator_test.dart test/workout_history_filter_test.dart test/personal_records_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add flutter_app/lib/features/analytics/domain/ flutter_app/lib/features/workout/application/personal_records.dart flutter_app/lib/features/dashboard/presentation/dashboard_page.dart flutter_app/test/one_rm_calculator_test.dart flutter_app/test/workout_history_filter_test.dart
git commit -m "feat(analytics): add multi-algorithm volume-aware 1RM engine and extract filters"
```

---

### Task 3: Exercise Ranking, Adaptive Theme, Layered Liquid Glass & Spring Motion Primitives

**Files:**
- Modify: `flutter_app/pubspec.yaml:30-50` (add `flutter_liquid_glasses: ^0.1.3`)
- Create: `flutter_app/lib/features/workout/application/exercise_ranking.dart`
- Create: `flutter_app/lib/core/theme/app_colors.dart`
- Create: `flutter_app/lib/core/theme/app_typography.dart`
- Modify: `flutter_app/lib/core/theme/app_theme.dart:1-38`
- Create: `flutter_app/lib/core/ui/glass/iron_glass_surface.dart`
- Create: `flutter_app/lib/core/ui/glass/glass_nav_bar.dart`
- Create: `flutter_app/lib/core/ui/glass/glass_sheet.dart`
- Create: `flutter_app/lib/core/ui/glass/glass_card.dart`
- Create: `flutter_app/lib/core/ui/motion/iron_springs.dart`
- Create: `flutter_app/lib/core/ui/motion/pressable_scale.dart`
- Create: `flutter_app/lib/core/ui/motion/spring_page_route.dart`
- Create: `flutter_app/test/exercise_ranking_test.dart`
- Create: `flutter_app/test/ui_primitives_test.dart`

**Interfaces:**
- Consumes: `ExerciseTemplate`, `WorkoutSession`, `flutter_liquid_glasses`.
- Produces:
  - `class ExerciseUsageStats { final int usageCount; final DateTime? lastUsedAt; }`
  - `computeExerciseUsageStats(Iterable<WorkoutSession> sessions) -> Map<String, ExerciseUsageStats>`
  - `rankExercisesForSelection({required Iterable<ExerciseTemplate> exercises, required Set<String> pinnedIds, required Map<String, ExerciseUsageStats> stats}) -> List<ExerciseTemplate>`
  - `AppColors` (`ThemeExtension<AppColors>` with light & dark tokens: `canvas`, `cardSurface`, `cardBorder`, `accent`, `recoveryLow`, `recoveryMid`, `recoveryHigh`, `textPrimary`, `textSecondary`)
  - `AppTheme.light()`, `AppTheme.dark()`, `AppTheme.resolveThemeMode(String mode) -> ThemeMode`
  - `enum IronGlassTier { floating, card }`
  - `IronGlassSurface({required Widget child, IronGlassTier tier = IronGlassTier.card, BorderRadius? borderRadius, EdgeInsetsGeometry? padding, bool enableRefraction = true})`
  - `GlassNavBar({required int currentIndex, required ValueChanged<int> onTap, required List<GlassNavItem> items})`
  - `showIronGlassSheet<T>({required BuildContext context, required WidgetBuilder builder})`
  - `IronSprings.standard` (critically damped, ratio `1.0`), `IronSprings.interactive` (under-damped, ratio `0.8`)
  - `PressableScale`, `SpringPageRoute<T>`

- [ ] **Step 1: Add `flutter_liquid_glasses: ^0.1.3` to `pubspec.yaml` and run `flutter pub get`**

Verify package resolves cleanly against Flutter 3.50.0 / Dart 3.14.0.

- [ ] **Step 2: Write failing tests for exercise ranking and UI primitives**

In `flutter_app/test/exercise_ranking_test.dart`:
- `test('counts only completed sessions with >=1 completed set and ranks pinned > usageCount > lastUsedAt', ...)`
In `flutter_app/test/ui_primitives_test.dart`:
- `test('AppTheme resolves system, light, and dark modes with matching brightness and AppColors extension', ...)`
- `testWidgets('IronGlassSurface floating & card tiers and GlassNavBar render cleanly in headless test host', ...)`
- `testWidgets('PressableScale & SpringPageRoute respect MediaQuery.disableAnimations', ...)`

- [ ] **Step 3: Run tests to verify they fail**

Run: `flutter test --concurrency=1 test/exercise_ranking_test.dart test/ui_primitives_test.dart`
Expected: FAIL with missing files/classes.

- [ ] **Step 4: Implement `exercise_ranking.dart`, adaptive Light/Dark `AppTheme`, `IronGlassSurface` (with headless/non-Impeller fallback), `GlassNavBar`, `GlassCard`, `showIronGlassSheet`, and `IronSprings`/`PressableScale`/`SpringPageRoute`**

Ensure `IronGlassSurface` wraps `GlassSurface` from `flutter_liquid_glasses` only for `IronGlassTier.floating` when not in `MediaQuery.disableAnimations` / fallback flag, and gracefully falls back to `BackdropFilter` / translucent surface in widget tests so it never throws shader errors.

- [ ] **Step 5: Run tests to verify they pass**

Run: `flutter test --concurrency=1 test/exercise_ranking_test.dart test/ui_primitives_test.dart`
Expected: PASS.

- [ ] **Step 6: Commit**

```bash
git add flutter_app/pubspec.yaml flutter_app/pubspec.lock flutter_app/lib/features/workout/application/exercise_ranking.dart flutter_app/lib/core/theme/ flutter_app/lib/core/ui/ flutter_app/test/exercise_ranking_test.dart flutter_app/test/ui_primitives_test.dart
git commit -m "feat(ui): add exercise ranking, adaptive light/dark theme, liquid glass, and spring motion"
```

---

### Task 4: Wall-Clock Rest Timer (`-30s/+30s`) & Android Bluetooth-Headphone Audio Service

**Files:**
- Create: `flutter_app/lib/core/audio/rest_audio_service.dart`
- Create: `flutter_app/lib/features/workout/application/rest_timer_controller.dart`
- Create: `flutter_app/android/app/src/main/kotlin/com/ironlog/app/RestCuePlayer.kt`
- Create: `flutter_app/android/app/src/main/kotlin/com/ironlog/app/RestTimerForegroundService.kt`
- Modify: `flutter_app/android/app/src/main/kotlin/com/ironlog/app/MainActivity.kt:1-58`
- Modify: `flutter_app/android/app/src/main/AndroidManifest.xml:1-69`
- Create: `flutter_app/test/rest_timer_controller_test.dart`

**Interfaces:**
- Consumes: `RestAlertMode`, `DateTime Function() clock`.
- Produces:
  - `abstract interface class RestAudioBridge` (`startRestTimer`, `updateRestTimer`, `cancelRestTimer`, `playPreviewCue`, `isHeadsetConnected`) + `MethodChannelRestAudioService` (`MethodChannel('ironlog/audio')`)
  - `class RestTimerState` (`isRunning`, `isPaused`, `remainingSeconds`, `totalSeconds`, `exerciseId`, `endTimeUtc`, `justFinished`)
  - `restTimerProvider` (`NotifierProvider<RestTimerController, RestTimerState>`) with `start(int seconds, {String? exerciseId, RestAlertMode alertMode, bool vibrate})`, `adjustSeconds(int delta)` (`-30` / `+30`), `setDuration(int seconds)`, `togglePause()`, `skip()`, `syncNow()`
  - Android `RestCuePlayer` + `RestTimerForegroundService` (`USAGE_MEDIA`, `AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK`, `AudioManager.getDevices(GET_DEVICES_OUTPUTS)` check for `headphoneOnly`, silent ongoing notification channel, `FOREGROUND_SERVICE` + `FOREGROUND_SERVICE_MEDIA_PLAYBACK` + `VIBRATE`).

- [ ] **Step 1: Write failing rest timer & audio bridge tests (`test/rest_timer_controller_test.dart`)**

Test cases:
- `test('start initializes remainingSeconds and calls audio bridge startRestTimer', ...)`
- `test('adjustSeconds(+30) adds 30s and caps at 600s', ...)` (Review Focus #3)
- `test('adjustSeconds(-30) subtracts 30s and finishes immediately without negative seconds when remaining <= 30', ...)` (Review Focus #3)
- `test('wall-clock jump past endTimeUtc finishes timer exactly once and cancels service', ...)` (Review Focus #3)
- `test('MethodChannelRestAudioService catches MissingPluginException and returns false', ...)` (Review Focus #3)

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test --concurrency=1 test/rest_timer_controller_test.dart`
Expected: FAIL with missing `rest_audio_service.dart` / `rest_timer_controller.dart`.

- [ ] **Step 3: Implement Dart `RestAudioBridge` + `RestTimerController` and Android Kotlin `RestCuePlayer.kt` + `RestTimerForegroundService.kt` + `MainActivity.kt` + `AndroidManifest.xml`**

Ensure `AndroidManifest.xml` adds ONLY `VIBRATE`, `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_MEDIA_PLAYBACK` and registers `RestTimerForegroundService` with `android:foregroundServiceType="mediaPlayback"` (NEVER `INTERNET`, `USE_EXACT_ALARM`, or `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS`).

- [ ] **Step 4: Run tests to verify they pass**

Run: `flutter test --concurrency=1 test/rest_timer_controller_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add flutter_app/lib/core/audio/ flutter_app/lib/features/workout/application/rest_timer_controller.dart flutter_app/android/app/src/main/ flutter_app/test/rest_timer_controller_test.dart
git commit -m "feat(timer): add wall-clock -30/+30 rest timer and Android Bluetooth-headphone cue service"
```

---

### Task 5: Theme-Adaptive Muscle Heatmap & Studio-Framed Exercise Explorer / Detail Sheet

**Files:**
- Modify: `flutter_app/lib/features/heatmap/presentation/widgets/muscle_heatmap.dart:1-608`
- Create: `flutter_app/lib/features/exercises/presentation/exercise_media_stage.dart`
- Create: `flutter_app/lib/features/exercises/presentation/exercise_detail_sheet.dart`
- Modify: `flutter_app/lib/features/exercises/presentation/exercise_explorer_page.dart:1-268`
- Modify: `flutter_app/test/heatmap_visual_test.dart`
- Create: `flutter_app/test/exercise_explorer_test.dart`

**Interfaces:**
- Consumes: `AppColors`, `IronGlassSurface`, `OneRmCalculator`, `AppSettingsNotifier.togglePinnedExercise`.
- Produces:
  - `MuscleHeatmap` adapting canvas/unloaded muscle tones to `Theme.of(context).brightness` while keeping existing constructor params compatible
  - `ExerciseMediaStage({required ExerciseTemplate exercise, bool animate = false, double size = 180})` (clean rounded pure-white studio mat + tap-to-toggle GIF pause/play)
  - `showExerciseDetailSheet({required BuildContext context, required ExerciseTemplate exercise, VoidCallback? onAddToWorkout})` (displays `ExerciseMediaStage(animate: true)`, target & secondary muscles, instruction steps, 1RM mini-card, pin toggle, and `© Gym visual - https://gymvisual.com/`)
  - `ExerciseExplorerPage({String? initialMuscleFilter, bool showAppBar = true})` (search CN+EN, equipment chips highlighting cable/leverage/smith/barbell/dumbbell/bodyweight, muscle-map filter toggle, custom exercise creator).

- [ ] **Step 1: Write failing exercise explorer & light/dark heatmap tests (`test/exercise_explorer_test.dart` & update `test/heatmap_visual_test.dart`)**

Test cases in `test/exercise_explorer_test.dart`:
- `testWidgets('ExerciseExplorerPage filters by equipment chips and initialMuscleFilter', ...)`
- `testWidgets('ExerciseDetailSheet displays white studio GIF stage, attribution, and toggles pin', ...)`
Add a test in `test/heatmap_visual_test.dart` verifying `MuscleHeatmap` renders cleanly under both `ThemeData.light()` and `ThemeData.dark()` while keeping existing layout bounds/evidence assertions green.

- [ ] **Step 2: Run tests to verify they fail**

Run: `flutter test --concurrency=1 test/exercise_explorer_test.dart test/heatmap_visual_test.dart`
Expected: FAIL on missing `ExerciseDetailSheet`, `ExerciseMediaStage`, `initialMuscleFilter`, etc.

- [ ] **Step 3: Update `muscle_heatmap.dart`, implement `exercise_media_stage.dart`, `exercise_detail_sheet.dart`, and upgrade `exercise_explorer_page.dart`**

- [ ] **Step 4: Run tests to verify they pass**

Run: `flutter test --concurrency=1 test/exercise_explorer_test.dart test/heatmap_visual_test.dart test/muscle_heatmap_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add flutter_app/lib/features/heatmap/ flutter_app/lib/features/exercises/ flutter_app/test/heatmap_visual_test.dart flutter_app/test/exercise_explorer_test.dart
git commit -m "feat(exercises): theme-adaptive heatmap, studio GIF stage, and upgraded exercise explorer"
```

---

### Task 6: Modular 4-Tab Floating Glass `AppShellPage` & Rebuilt `HomePage`

**Files:**
- Create: `flutter_app/lib/features/shell/app_shell_page.dart`
- Create: `flutter_app/lib/features/home/home_page.dart`
- Create: `flutter_app/lib/features/home/widgets/quick_start_strip.dart`
- Create: `flutter_app/lib/features/home/widgets/recent_summary_cards.dart`
- Modify: `flutter_app/lib/app.dart:1-28`
- Create: `flutter_app/test/shell_home_test.dart`

**Interfaces:**
- Consumes: `AppTheme`, `GlassNavBar`, `MuscleHeatmap`, `restTimerProvider`, `appSettingsProvider`, `workoutSessionsProvider`, `workoutRoutineTemplatesProvider`, `bodyMetricsProvider`.
- Produces:
  - `AppShellPage({int initialTab = 0})` with 4 tabs (`首页`, `训练`, `动作`, `数据`), floating `GlassNavBar`, cross-tab muscle-filter navigation (`openExercisesForMuscle(String muscleId)`), and persistent floating `RestTimerCapsule` slot when `restTimerProvider.isRunning`
  - `HomePage` with `7 天 / 14 天 / 30 天` + custom date range selector, interactive `MuscleHeatmap` with `"去练该部位动作"` CTA, paused-session resume banner, free-start + basic split chips, recent summary & body-weight mini-card, and top-right Settings button
  - `FitnessRecordApp` in `app.dart` watching `appSettingsProvider` for `themeMode`, `AppTheme.light()`, `AppTheme.dark()`, and `home: const AppShellPage()`.

Note: During Task 6 (before Task 7 & 8 land), `AppShellPage` temporarily renders lightweight placeholder wrappers or imports `WorkoutTabPage`/`AnalyticsTabPage` stubs if needed, OR wait — let's order cleanly: Task 6 builds `AppShellPage` + `HomePage` + temporary thin stubs for `WorkoutTabPage` & `AnalyticsTabPage` (replaced immediately in Task 7 & Task 8), keeping `app.dart` runnable and testable at every commit!

- [ ] **Step 1: Write failing shell & home tests (`test/shell_home_test.dart`)**

Test cases:
- `testWidgets('AppShellPage renders 4 floating glass nav items and switches tabs', ...)`
- `testWidgets('HomePage switches 7/14/30 day windows and tapping a muscle offers jump to filtered exercises', ...)`
- `testWidgets('FitnessRecordApp honors AppSettings.themeMode light, dark, and system', ...)`

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test --concurrency=1 test/shell_home_test.dart`
Expected: FAIL because `AppShellPage` and `HomePage` do not exist yet.

- [ ] **Step 3: Implement `app_shell_page.dart`, `home_page.dart`, `quick_start_strip.dart`, `recent_summary_cards.dart`, and wire `app.dart`**

- [ ] **Step 4: Run tests to verify they pass**

Run: `flutter test --concurrency=1 test/shell_home_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add flutter_app/lib/app.dart flutter_app/lib/features/shell/ flutter_app/lib/features/home/ flutter_app/test/shell_home_test.dart
git commit -m "feat(home): add 4-tab floating liquid glass AppShellPage and HomePage heatmap hub"
```

---

### Task 7: Rebuilt Gym-Floor Workout Flow (Splits, Frequent-Top Setup, Active Workout, Swap, Rest Capsule & Post-Workout Check-in)

**Files:**
- Create: `flutter_app/lib/features/workout/presentation/workout_tab_page.dart`
- Create: `flutter_app/lib/features/workout/presentation/widgets/rest_timer_capsule.dart`
- Create: `flutter_app/lib/features/workout/presentation/widgets/exercise_swap_sheet.dart`
- Create: `flutter_app/lib/features/workout/presentation/widgets/post_workout_checkin_sheet.dart`
- Create: `flutter_app/lib/features/workout/presentation/widgets/set_row_card.dart`
- Modify: `flutter_app/lib/features/workout/presentation/workout_setup_page.dart:1-596`
- Modify: `flutter_app/lib/features/workout/presentation/active_workout_page.dart:1-804`
- Modify: `flutter_app/lib/features/shell/app_shell_page.dart` (wire real `WorkoutTabPage` & `RestTimerCapsule`)
- Create: `flutter_app/test/active_workout_flow_test.dart`

**Interfaces:**
- Consumes: `exerciseRanking` (`computeExerciseUsageStats`, `rankExercisesForSelection`), `restTimerProvider`, `OneRmCalculator`, `detectNewWeightPrs`, `detectNewOneRmPrs`, `showExerciseDetailSheet`, `IronGlassSurface`.
- Produces:
  - `WorkoutTabPage`: basic split plans (create/edit/delete/start), paused sessions resume list, `"自由开始训练"` CTA
  - Upgraded `WorkoutSetupPage`: `"常用与置顶动作"` ranked top section, muscle-map quick filter, selected exercise tray
  - Upgraded `ActiveWorkoutPage`: `lb -> kg` conversion on save, `SetType` cycle badge (`W/N/D/F`), checkmark -> immediate save + live absolute-weight PR badge + auto-start `restTimerProvider`, inline per-exercise rest duration selector, inline GIF preview trigger, `"替换动作"` opening `ExerciseSwapSheet` pre-filtered to same primary muscle
  - `RestTimerCapsule`: `-30s`, `+30s`, `跳过`, tap to expand presets (`60/90/120/150/180s`) & pause/resume
  - `PostWorkoutCheckinSheet`: Sleep Quality 1–5, Energy Level 1–5, optional note, save-as-split toggle, skip-rating action, and post-save summary (total volume, completed sets, absolute PR & e1RM PR badges).

- [ ] **Step 1: Write failing workout flow tests (`test/active_workout_flow_test.dart`)**

Test cases:
- `testWidgets('WorkoutSetupPage puts pinned and high-usage exercises at the top', ...)`
- `testWidgets('ActiveWorkoutPage converts lb entry to kg on save and triggers rest timer on checkmark', ...)` (Review Focus #1)
- `testWidgets('RestTimerCapsule adjusts by -30s and +30s and skips cleanly', ...)`
- `testWidgets('ExerciseSwapSheet preserves completed sets when swapping mid-exercise and replaces cleanly when 0 completed sets', ...)` (Review Focus #4)
- `testWidgets('Finishing workout opens PostWorkoutCheckinSheet and persists sleepQuality and energyLevel', ...)`

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test --concurrency=1 test/active_workout_flow_test.dart`
Expected: FAIL on missing widgets/behaviors.

- [ ] **Step 3: Implement `WorkoutTabPage`, `RestTimerCapsule`, `ExerciseSwapSheet`, `PostWorkoutCheckinSheet`, `SetRowCard`, and upgrade `WorkoutSetupPage` + `ActiveWorkoutPage`**

- [ ] **Step 4: Run tests to verify they pass**

Run: `flutter test --concurrency=1 test/active_workout_flow_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add flutter_app/lib/features/workout/presentation/ flutter_app/lib/features/shell/app_shell_page.dart flutter_app/test/active_workout_flow_test.dart
git commit -m "feat(workout): rebuild workout flow with frequent-top setup, -30/+30 timer, swap, and check-in"
```

---

### Task 8: Rebuilt Analytics Center, Settings Page & Retire `dashboard_page.dart`

**Files:**
- Create: `flutter_app/lib/features/analytics/presentation/analytics_tab_page.dart`
- Create: `flutter_app/lib/features/analytics/presentation/history_calendar_section.dart`
- Create: `flutter_app/lib/features/analytics/presentation/one_rm_section.dart`
- Create: `flutter_app/lib/features/analytics/presentation/body_weight_trends_section.dart`
- Create: `flutter_app/lib/features/settings/settings_page.dart`
- Create: `flutter_app/lib/features/settings/backup_actions.dart`
- Modify: `flutter_app/lib/features/shell/app_shell_page.dart` (wire real `AnalyticsTabPage` & `SettingsPage`)
- Delete: `flutter_app/lib/features/dashboard/presentation/dashboard_page.dart`
- Create: `flutter_app/test/analytics_settings_test.dart`

**Interfaces:**
- Consumes: `OneRmCalculator`, `personalRecordsByExercise`, `filterWorkoutSessions`, `BackupCodec`, `PlatformExportService`, `RestAudioBridge`, `AppSettingsNotifier`.
- Produces:
  - `AnalyticsTabPage`: 3-segment liquid glass switcher (`日历与历史`, `极限重量 (1RM)`, `体重与趋势`)
  - `HistoryCalendarSection`: monthly workout calendar + history list with sleep/energy check-in badges, tap-to-inspect/edit, safe swipe-to-delete (removing local card before async repo delete)
  - `OneRmSection`: exercise selector (most-used first), hero card (Peak e1RM + Latest e1RM + confidence band + multi-set bonus chip), 5-formula breakdown table, e1RM trend line chart (`fl_chart`)
  - `BodyWeightTrendsSection`: body weight quick-log + line chart + weekly volume trend + absolute PR leaderboard
  - `SettingsPage`: theme (`system/light/dark`), weight unit (`kg/lb`), default rest seconds (`30..300` in 30s steps), `RestAlertMode` selector + `"试听耳机提示音"` button showing live headset status, JSON/CSV export & atomic JSON import, About with `© Gym visual - https://gymvisual.com/`.

- [ ] **Step 1: Write failing analytics & settings tests (`test/analytics_settings_test.dart`)**

Test cases:
- `testWidgets('OneRmSection displays peak/latest 1RM, multi-set bonus chip, and all 5 formulas', ...)`
- `testWidgets('HistoryCalendarSection renders sleep/energy badges and swipe-deletes cleanly without Dismissible error', ...)`
- `testWidgets('SettingsPage switches theme, unit, rest alert mode, and exports/imports backup atomically', ...)`

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test --concurrency=1 test/analytics_settings_test.dart`
Expected: FAIL on missing files.

- [ ] **Step 3: Implement `AnalyticsTabPage` sections, `SettingsPage`, wire into `AppShellPage`, and delete `dashboard_page.dart`**

- [ ] **Step 4: Run tests to verify they pass**

Run: `flutter test --concurrency=1 test/analytics_settings_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add -A flutter_app/lib/ flutter_app/test/analytics_settings_test.dart
git commit -m "feat(analytics,settings): rebuild 1RM/calendar/weight center, settings, and remove legacy dashboard"
```

---

### Task 9: Full Test Migration (`test/widget_test.dart`), Flutter 3.50 Analyzer Cleanup & Android APK Build Verification

**Files:**
- Modify: `flutter_app/test/widget_test.dart` (migrate remaining legacy `DashboardPage` widget tests to `AppShellPage` while keeping full behavioral coverage)
- Modify: `flutter_app/pubspec.yaml:19` (update version to `2.0.0+200`)
- Modify: `flutter_app/lib/**/*.dart` and `flutter_app/test/**/*.dart` (resolve Flutter 3.50 `package:flutter/material.dart` deprecation `info` notices cleanly so `flutter analyze` exits 0)

- [ ] **Step 1: Migrate `flutter_app/test/widget_test.dart` to the new modular UI**

Preserve full behavioral coverage across: app launch & seeded startup, Hive persistence round-trip, heatmap window & region selection, muscle filter deduplication, direct workout setup & routine pinning, drag reorder & delete, pause & resume preserving session id, swipe-to-delete history, and backup export/import.

- [ ] **Step 2: Clean up Flutter 3.50 `material.dart` deprecation notices and bump `pubspec.yaml` version to `2.0.0+200`**

- [ ] **Step 3: Run full static analysis**

Run in `E:\Project\Ironlog\flutter_app`:
`flutter analyze`
Expected: `No issues found!` and exit code `0`.

- [ ] **Step 4: Run entire test suite**

Run in `E:\Project\Ironlog\flutter_app`:
`flutter test --concurrency=1`
Expected: `All tests passed!` and exit code `0`.

- [ ] **Step 5: Build Android Debug APK to verify Kotlin audio service, manifest, and Impeller shaders**

Run in `E:\Project\Ironlog\flutter_app`:
```powershell
$env:JAVA_TOOL_OPTIONS='-Djdk.net.unixdomain.tmpdir=C:\temp'
flutter build apk --debug
```
Expected: `Built build\app\outputs\flutter-apk\app-debug.apk` and exit code `0`.

- [ ] **Step 6: Commit**

```bash
git add -A flutter_app/
git commit -m "chore: migrate full widget test suite, clean analyzer infos, and bump v2.0.0"
```

---

## Self-Review Summary

- **Spec coverage**: Every section in [2026-12-12-ironlog-rebuild-design.md](file:///E:/Project/Ironlog/docs/superpowers/specs/2026-12-12-ironlog-rebuild-design.md) (§5 theme/glass/motion -> Task 3; §6.1 home/heatmap -> Tasks 5–6; §6.2 workout/swap/timer/check-in -> Tasks 4 & 7; §6.3 exercise library/studio GIF -> Task 5; §6.4 analytics/settings -> Task 8; §7 1RM engine -> Task 2; §8 Android Bluetooth audio -> Task 4; §9 schema v2 -> Task 1; §10 modularization -> Tasks 6–8; §11 verification -> Task 9) is explicitly mapped.
- **Type & signature consistency**: Verified identical names across tasks (`SetType`, `RestAlertMode`, `OneRmCalculator.estimateSession`, `OneRmCalculator.summarizeExercise`, `IronGlassSurface`, `IronGlassTier`, `RestAudioBridge`, `RestTimerController`, `restTimerProvider`, `AppShellPage`, `PostWorkoutCheckinSheet`, `ExerciseSwapSheet`).
- **Review Focus coverage**: All 5 failure modes are explicitly pinned with tests in Tasks 1, 2, 4, and 7.
