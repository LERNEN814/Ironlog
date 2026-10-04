# IronLog v1.0.5 Technical Details

## Artifact

| Field | Value |
| --- | --- |
| Application ID | `com.ironlog.app` |
| Version name | `1.0.5` |
| Version code | `105` |
| Build type | Android debug APK for evaluation and personal distribution |
| Target device evidence | API 35 Android Emulator (`emulator-5554`) |
| Flutter | 3.47.6 stable |
| Dart | 3.13.5 |
| Android compile/target SDK | 36 / 36 |
| Minimum SDK | 24 |

The APK is debug-signed and is not a Google Play production artifact. Do not treat the debug signing key as a release signing secret or use this APK as a Play Store submission.

## Functional Changes Included

- Direct workout entry remains available from the dashboard shortcut and the Training tab.
- A workout can start from a direct action selection or a saved routine.
- Completed sessions can be fixed as routine templates.
- Paused sessions can be resumed; completed and paused sessions can be opened for inspection and editing.
- Active workout actions can be reordered in either direction with magnetic target reordering, or deleted through the drag target.
- The active-workout delete target is a centered `58 x 58 dp` rounded square with a `16 dp` corner radius.
- Exercise names, equipment, and target muscles use display-only Chinese mappings while retaining original dataset values.
- Exercise selection uses static thumbnails for the list and retains media paths for detail display.
- Swiping a history card deletes it without leaving a dismissed `Dismissible` in the widget tree during asynchronous repository refresh.

## Verification

- `flutter analyze`: no issues.
- Full Flutter test suite: `68` tests passed.
- Isolated-path Android debug build: passed with `flutter build apk --debug --build-name 1.0.5 --build-number 105`.
- API 35 install: successful.
- API 35 left-swipe history deletion: card disappeared and remaining cards reflowed normally.
- API 35 log check: no `A dismissed Dismissible widget is still part of the tree`, `Right Overflowed`, `FATAL EXCEPTION`, or unhandled Flutter exception.
- API 35 active-workout inspection: the rounded-square delete target and bottom `暂停`/`完成` controls were present.

## Integrity

The SHA-256 digest for `IronLog-v1.0.5-debug.apk` is recorded in the accompanying `SHA256SUMS-IronLog-v1.0.5.txt` asset. The release intentionally contains documentation and build artifacts only; application source is not included as a release asset.

## Data and Installation Note

This Flutter build uses its own local Hive/SharedPreferences data format. It does not automatically migrate records from the earlier Kotlin/Room application. Preserve existing data with an application-level backup before replacing an older installation. If Android rejects installation because a different signing key is already installed for the same application ID, uninstall the old build first; uninstalling removes local app data.

