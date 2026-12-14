// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/export/backup_codec.dart';
import '../../core/export/platform_export_service.dart';
import '../../core/models/backup_bundle.dart';
import '../../core/models/body_metric.dart';
import '../../core/models/exercise_template.dart';
import '../../core/models/workout_routine_template.dart';
import '../../core/models/workout_session.dart';
import '../../core/providers/export_providers.dart';
import '../../core/providers/repository_providers.dart';
import '../../core/providers/settings_providers.dart';
import '../../core/settings/app_settings.dart';

/// Backup export (JSON / CSV) and atomic JSON restore flows used by Settings.
///
/// Both export and import default to native local-file save/open flows (via
/// Android Storage Access Framework) and fall back cleanly to system share,
/// clipboard copy, or pasted JSON when needed.
abstract final class BackupActions {
  static String _defaultFileName({required bool asCsv, DateTime? now}) {
    final dt = (now ?? DateTime.now()).toLocal();
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return asCsv
        ? 'ironlog-workouts-$y$m$d.csv'
        : 'ironlog-backup-$y$m$d.json';
  }

  /// Builds a JSON backup or CSV workout export and saves it to a user-chosen
  /// local file by default, falling back to preview/share/copy when requested
  /// or when native file saving is unavailable.
  static Future<void> exportData(
    BuildContext context,
    WidgetRef ref, {
    required bool asCsv,
    bool openPreview = false,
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
    final fileName = _defaultFileName(asCsv: asCsv);
    final mimeType = asCsv ? 'text/csv' : 'application/json';
    final messenger = ScaffoldMessenger.maybeOf(context);

    if (!openPreview) {
      final saveResult = await ref
          .read(platformExportServiceProvider)
          .saveTextFile(
            fileName: fileName,
            content: content,
            mimeType: mimeType,
          );
      if (!context.mounted) return;
      switch (saveResult.status) {
        case PlatformFileSaveStatus.saved:
          final displayName =
              saveResult.fileName?.isNotEmpty == true
                  ? saveResult.fileName!
                  : fileName;
          messenger
            ?..clearSnackBars()
            ..showSnackBar(
              SnackBar(content: Text('已保存到本地文件：$displayName')),
            );
          return;
        case PlatformFileSaveStatus.cancelled:
          return;
        case PlatformFileSaveStatus.unavailable:
          break;
        case PlatformFileSaveStatus.failed:
          messenger
            ?..clearSnackBars()
            ..showSnackBar(
              SnackBar(
                content: Text(
                  '本地保存失败（${saveResult.errorMessage ?? '未知错误'}），已切换为导出预览。',
                ),
              ),
            );
          break;
      }
    }

    await _showExportPreviewDialog(
      context,
      ref,
      asCsv: asCsv,
      fileName: fileName,
      mimeType: mimeType,
      content: content,
    );
  }

  static Future<void> _showExportPreviewDialog(
    BuildContext context,
    WidgetRef ref, {
    required bool asCsv,
    required String fileName,
    required String mimeType,
    required String content,
  }) async {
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
          OutlinedButton.icon(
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
            icon: const Icon(Icons.copy_rounded, size: 18),
            label: const Text('复制'),
          ),
          FilledButton.tonalIcon(
            onPressed: () async {
              final status = await ref
                  .read(platformExportServiceProvider)
                  .shareText(
                    fileName: fileName,
                    content: content,
                    mimeType: mimeType,
                  );
              if (!dialogContext.mounted) return;
              final message = switch (status) {
                PlatformExportStatus.shared => '分享面板已打开，取消分享不会修改本地数据。',
                PlatformExportStatus.unavailable => '当前平台不支持系统分享，请使用保存文件或复制。',
                PlatformExportStatus.failed => '系统分享失败，请使用保存文件或复制。',
              };
              ScaffoldMessenger.of(dialogContext)
                ..clearSnackBars()
                ..showSnackBar(SnackBar(content: Text(message)));
            },
            icon: const Icon(Icons.share_rounded, size: 18),
            label: const Text('分享'),
          ),
          FilledButton.icon(
            onPressed: () async {
              final saveResult = await ref
                  .read(platformExportServiceProvider)
                  .saveTextFile(
                    fileName: fileName,
                    content: content,
                    mimeType: mimeType,
                  );
              if (!dialogContext.mounted) return;
              switch (saveResult.status) {
                case PlatformFileSaveStatus.saved:
                  final displayName =
                      saveResult.fileName?.isNotEmpty == true
                          ? saveResult.fileName!
                          : fileName;
                  Navigator.pop(dialogContext);
                  messenger
                    ?..clearSnackBars()
                    ..showSnackBar(
                      SnackBar(content: Text('已保存到本地文件：$displayName')),
                    );
                case PlatformFileSaveStatus.cancelled:
                  break;
                case PlatformFileSaveStatus.unavailable:
                  ScaffoldMessenger.of(dialogContext)
                    ..clearSnackBars()
                    ..showSnackBar(
                      const SnackBar(content: Text('当前平台不支持保存本地文件，请使用复制或分享。')),
                    );
                case PlatformFileSaveStatus.failed:
                  ScaffoldMessenger.of(dialogContext)
                    ..clearSnackBars()
                    ..showSnackBar(
                      SnackBar(
                        content: Text(
                          '保存失败：${saveResult.errorMessage ?? '无法写入所选文件'}',
                        ),
                      ),
                    );
              }
            },
            icon: const Icon(Icons.save_alt_rounded, size: 18),
            label: const Text('保存文件'),
          ),
        ],
      ),
    );
  }

  /// Picks a local `.json` backup file by default (or opens pasted-JSON mode
  /// when [preferPaste] is true or native picking is unavailable), validates
  /// its schema, confirms replacement, and atomically restores repositories.
  static Future<void> importJson(
    BuildContext context,
    WidgetRef ref, {
    bool preferPaste = false,
  }) async {
    String? source;
    String? sourceFileName;
    var pickedFromFile = false;

    if (!preferPaste) {
      final pickResult = await ref
          .read(platformExportServiceProvider)
          .pickTextFile();
      if (!context.mounted) return;
      switch (pickResult.status) {
        case PlatformFilePickStatus.cancelled:
          return;
        case PlatformFilePickStatus.failed:
          ScaffoldMessenger.of(context)
            ..clearSnackBars()
            ..showSnackBar(
              SnackBar(
                content: Text(
                  '读取文件失败：${pickResult.errorMessage ?? '无法读取所选文件'}',
                ),
              ),
            );
          return;
        case PlatformFilePickStatus.picked:
          source = pickResult.content ?? '';
          sourceFileName = pickResult.fileName;
          pickedFromFile = true;
          break;
        case PlatformFilePickStatus.unavailable:
          break;
      }
    }

    if (source == null) {
      final pasted = await showDialog<String>(
        context: context,
        builder: (_) => _JsonImportDialog(ref: ref),
      );
      if (pasted == null || pasted.trim().isEmpty || !context.mounted) return;
      source = pasted;
    }

    late final BackupBundle bundle;
    try {
      bundle = BackupCodec.decodeJson(source);
    } on Object catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(
            SnackBar(content: Text('导入失败：${_describeImportError(error)}')),
          );
      }
      return;
    }

    if (pickedFromFile && context.mounted) {
      if (!context.mounted) return;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('确认导入本地备份'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (sourceFileName != null && sourceFileName.isNotEmpty) ...[
                Text(
                  '文件：$sourceFileName',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
              ],
              Text(
                '检测到 ${bundle.exerciseTemplates.length} 个动作、'
                '${bundle.workoutSessions.length} 次训练、'
                '${bundle.workoutRoutineTemplates.length} 个训练模板、'
                '${bundle.bodyMetrics.length} 条身体数据。',
              ),
              const SizedBox(height: 8),
              const Text(
                '确认后将原子替换当前本机记录（写入失败会自动回滚，不会损坏原有数据）。',
                style: TextStyle(fontSize: 12),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('确认导入'),
            ),
          ],
        ),
      );
      if (confirmed != true || !context.mounted) return;
    }

    await _applyImportedBundle(context, ref, bundle);
  }

  static Future<void> _applyImportedBundle(
    BuildContext context,
    WidgetRef ref,
    BackupBundle bundle,
  ) async {
    try {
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
            SnackBar(content: Text('导入失败：${_describeImportError(error)}')),
          );
      }
    }
  }

  static String _describeImportError(Object error) {
    if (error is FormatException && error.message.trim().isNotEmpty) {
      return error.message;
    }
    return '格式不可用（请检查必填字段与数据类型）';
  }
}

class _JsonImportDialog extends StatefulWidget {
  const _JsonImportDialog({required this.ref});

  final WidgetRef ref;

  @override
  State<_JsonImportDialog> createState() => _JsonImportDialogState();
}

class _JsonImportDialogState extends State<_JsonImportDialog> {
  final TextEditingController _input = TextEditingController();
  bool _pickingFile = false;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _pickFileIntoInput() async {
    if (_pickingFile) return;
    setState(() => _pickingFile = true);
    try {
      final result = await widget.ref
          .read(platformExportServiceProvider)
          .pickTextFile();
      if (!mounted) return;
      switch (result.status) {
        case PlatformFilePickStatus.picked:
          _input.text = result.content ?? '';
          ScaffoldMessenger.of(context)
            ..clearSnackBars()
            ..showSnackBar(
              SnackBar(
                content: Text(
                  result.fileName?.isNotEmpty == true
                      ? '已加载文件：${result.fileName}'
                      : '已加载本地 JSON 文件内容',
                ),
              ),
            );
        case PlatformFilePickStatus.cancelled:
          break;
        case PlatformFilePickStatus.unavailable:
          ScaffoldMessenger.of(context)
            ..clearSnackBars()
            ..showSnackBar(
              const SnackBar(content: Text('当前平台不支持文件选择，请直接粘贴 JSON 文本。')),
            );
        case PlatformFilePickStatus.failed:
          ScaffoldMessenger.of(context)
            ..clearSnackBars()
            ..showSnackBar(
              SnackBar(
                content: Text('读取文件失败：${result.errorMessage ?? '无法读取所选文件'}'),
              ),
            );
      }
    } finally {
      if (mounted) setState(() => _pickingFile = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('粘贴导入 JSON 备份'),
      content: SizedBox(
        width: 520,
        child: TextField(
          controller: _input,
          autofocus: true,
          minLines: 8,
          maxLines: 16,
          keyboardType: TextInputType.multiline,
          decoration: const InputDecoration(
            hintText: '粘贴符合 IronLog 格式的 JSON 内容，或点击左下角选择本地文件',
            border: OutlineInputBorder(),
          ),
        ),
      ),
      actions: [
        TextButton.icon(
          onPressed: _pickingFile ? null : _pickFileIntoInput,
          icon: const Icon(Icons.folder_open_rounded, size: 18),
          label: const Text('选择本地文件'),
        ),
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
