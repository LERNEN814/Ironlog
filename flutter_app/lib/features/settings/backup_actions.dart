// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/export/backup_codec.dart';
import '../../core/export/platform_export_service.dart';
import '../../core/models/body_metric.dart';
import '../../core/models/exercise_template.dart';
import '../../core/models/workout_routine_template.dart';
import '../../core/models/workout_session.dart';
import '../../core/providers/export_providers.dart';
import '../../core/providers/repository_providers.dart';
import '../../core/providers/settings_providers.dart';
import '../../core/settings/app_settings.dart';

/// Backup export (JSON / CSV) and atomic JSON restore flows used by Settings.
abstract final class BackupActions {
  /// Builds a JSON backup or CSV workout export and presents a preview dialog
  /// with system share and clipboard copy actions.
  static Future<void> exportData(
    BuildContext context,
    WidgetRef ref, {
    required bool asCsv,
  }) async {
    final List<ExerciseTemplate> templates =
        ref.read(exerciseTemplatesProvider).valueOrNull ??
        await ref.read(exerciseTemplatesProvider.future);
    final List<WorkoutSession> sessions =
        ref.read(workoutSessionsProvider).valueOrNull ??
        await ref.read(workoutSessionsProvider.future);
    final List<BodyMetric> metrics =
        ref.read(bodyMetricsProvider).valueOrNull ??
        await ref.read(bodyMetricsProvider.future);
    final List<WorkoutRoutineTemplate> routines =
        ref.read(workoutRoutineTemplatesProvider).valueOrNull ??
        await ref.read(workoutRoutineTemplatesProvider.future);
    final AppSettings settings =
        ref.read(appSettingsProvider).valueOrNull ??
        await ref.read(appSettingsProvider.future);
    if (!context.mounted) return;

    final content = asCsv
        ? BackupCodec.workoutsCsv(sessions)
        : BackupCodec.encodeJson(
            BackupCodec.createBundle(
              templates: templates,
              sessions: sessions,
              metrics: metrics,
              workoutRoutineTemplates: routines,
              settings: settings.toJson(),
            ),
          );

    final messenger = ScaffoldMessenger.maybeOf(context);
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(asCsv ? 'CSV 导出预览' : 'JSON 备份预览'),
        content: SizedBox(
          width: 520,
          child: SingleChildScrollView(
            child: SelectableText(content, style: const TextStyle(fontSize: 11)),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('取消'),
          ),
          FilledButton.icon(
            onPressed: () async {
              final status = await ref
                  .read(platformExportServiceProvider)
                  .shareText(
                    fileName: asCsv
                        ? 'workout-export.csv'
                        : 'fitness-backup.json',
                    content: content,
                    mimeType: asCsv ? 'text/csv' : 'application/json',
                  );
              if (!dialogContext.mounted) return;
              final message = switch (status) {
                PlatformExportStatus.shared => '分享面板已打开，取消分享不会修改本地数据。',
                PlatformExportStatus.unavailable => '当前平台不支持系统分享，请使用复制预览。',
                PlatformExportStatus.failed => '系统分享失败，请使用复制预览。',
              };
              ScaffoldMessenger.of(dialogContext)
                ..clearSnackBars()
                ..showSnackBar(SnackBar(content: Text(message)));
            },
            icon: const Icon(Icons.share_rounded),
            label: const Text('分享'),
          ),
          FilledButton.icon(
            onPressed: () async {
              try {
                await Clipboard.setData(ClipboardData(text: content));
                if (dialogContext.mounted) {
                  Navigator.pop(dialogContext);
                  messenger
                    ?..clearSnackBars()
                    ..showSnackBar(const SnackBar(content: Text('已复制导出内容')));
                }
              } on Object {
                if (dialogContext.mounted) {
                  ScaffoldMessenger.of(dialogContext)
                    ..clearSnackBars()
                    ..showSnackBar(
                      const SnackBar(content: Text('复制失败，导出内容仍可手动选择。')),
                    );
                }
              }
            },
            icon: const Icon(Icons.copy_rounded),
            label: const Text('复制'),
          ),
        ],
      ),
    );
  }

  /// Prompts for a JSON backup string, validates its schema, atomically
  /// replaces local repositories (rolling back on write failure), restores
  /// bundled settings, and invalidates Riverpod data providers.
  static Future<void> importJson(BuildContext context, WidgetRef ref) async {
    final source = await showDialog<String>(
      context: context,
      builder: (_) => const _JsonImportDialog(),
    );
    if (source == null || source.trim().isEmpty || !context.mounted) return;

    try {
      final bundle = BackupCodec.decodeJson(source);
      await ref
          .read(fitnessRepositoriesProvider)
          .replaceBackup(
            templates: bundle.exerciseTemplates,
            sessions: bundle.workoutSessions,
            metrics: bundle.bodyMetrics,
            workoutRoutineTemplates: bundle.workoutRoutineTemplates,
          );
      if (!context.mounted) return;

      var settingsRestored = true;
      if (bundle.settings.isNotEmpty) {
        settingsRestored = await ref
            .read(appSettingsProvider.notifier)
            .restore(AppSettings.fromJson(bundle.settings));
      }
      if (!context.mounted) return;

      ref.invalidate(exerciseTemplatesProvider);
      ref.invalidate(workoutSessionsProvider);
      ref.invalidate(workoutRoutineTemplatesProvider);
      ref.invalidate(bodyMetricsProvider);

      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            content: Text(
              settingsRestored
                  ? '已导入 ${bundle.exerciseTemplates.length} 个动作、'
                        '${bundle.workoutSessions.length} 次训练、'
                        '${bundle.workoutRoutineTemplates.length} 个训练模板和 '
                        '${bundle.bodyMetrics.length} 条身体数据。'
                  : '数据已导入，但设置写入失败；请检查权限后重试。',
            ),
          ),
        );
    } on Object catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(
            SnackBar(
              content: Text(
                '导入失败：${error is FormatException ? error.message : '格式不可用'}',
              ),
            ),
          );
      }
    }
  }
}

class _JsonImportDialog extends StatefulWidget {
  const _JsonImportDialog();

  @override
  State<_JsonImportDialog> createState() => _JsonImportDialogState();
}

class _JsonImportDialogState extends State<_JsonImportDialog> {
  final TextEditingController _input = TextEditingController();

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('导入 JSON 备份'),
      content: SizedBox(
        width: 520,
        child: TextField(
          controller: _input,
          autofocus: true,
          minLines: 8,
          maxLines: 16,
          keyboardType: TextInputType.multiline,
          decoration: const InputDecoration(
            hintText: '粘贴由本应用导出的 JSON 内容',
            border: OutlineInputBorder(),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _input.text),
          child: const Text('校验并导入'),
        ),
      ],
    );
  }
}
