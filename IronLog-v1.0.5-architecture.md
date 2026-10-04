# IronLog v1.0.5 Architecture

## Product Boundary

IronLog is an Android-first, offline-first strength-training log. The app records exercises, sets, repetitions, weight, completion state, notes, workout status, and body metrics locally. The dashboard derives summaries and a front/back muscle heatmap from completed workout sets.

The v1.0.5 build keeps the original exercise dataset values stable for storage and filtering. Chinese exercise, equipment, and muscle labels are display mappings, so localization does not rewrite dataset IDs or change the data contract.

## Runtime Layers

```text
Flutter presentation
  Dashboard, workout setup, active workout, history, trends, settings, heatmap
        |
Riverpod state and application services
  Async notifiers, validation, filtering, ordering, aggregation, export orchestration
        |
Repository boundary
  Exercise templates, workout sessions, routine templates, body metrics, settings
        |
Local persistence
  Hive CE records, JSON/CSV codecs, SharedPreferences settings
```

Widgets own presentation and user events. Riverpod notifiers own asynchronous state and side effects. Repositories expose domain objects and keep storage details out of widgets. The heatmap consumes stable muscle IDs and calculated heat scores rather than parsing visible labels.

## Workout Flow

```text
Dashboard shortcut or Training tab
        -> Direct workout setup or saved routine selection
        -> Add actions, configure sets/reps/weight
        -> Active workout
             -> edit sets
             -> reorder actions
             -> remove actions
             -> pause and exit
             -> complete and exit
        -> Workout history
             -> inspect/edit completed or paused session
             -> pin a completed session as a routine template
```

The active workout keeps the current action order and its set lists together. Reordering updates both the sidebar and the main training card, and persists the order in the session. The history page removes a swiped card from local widget state before awaiting repository deletion so the dismissed widget cannot remain in the tree during the asynchronous refresh.

## Heatmap Data Flow

```text
Completed WorkoutSession / ExerciseSet
        -> MuscleLoadAggregator(date range, target muscle mapping)
        -> MuscleHeatScore (0..1 plus raw load and sample count)
        -> Riverpod provider
        -> SVG body layer + interaction/semantic Path layer
```

The production body layer uses separate front and back SVG assets. Project paths provide interaction, selection, texture clipping, labels, and accessibility semantics. The reference bitmap is not used as the production body renderer.

## Storage Contract

- Workout and exercise IDs remain stable across display localization.
- Persisted timestamps use UTC ISO-8601; the UI formats them in the device time zone.
- Persisted records carry a schema version for future migration.
- JSON is the structured backup format; CSV is a flattened human-readable export.
- Import validates and migrates into temporary objects before replacing repositories.

## Dependency Shape

The core runtime uses Flutter/Dart, Material 3, Riverpod 2, Hive CE, Freezed, json_serializable, flutter_animate, fl_chart, gap, csv, uuid, and Flutter SVG rendering. Optional platform services are isolated behind export, notification, and settings boundaries so they do not block offline workout recording.

