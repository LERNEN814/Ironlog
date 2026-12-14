import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/audio/rest_audio_service.dart';
import '../../core/models/domain_enums.dart';
import '../../core/providers/notification_providers.dart';
import '../../core/providers/settings_providers.dart';
import '../../core/settings/app_settings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/ui/glass/glass_card.dart';
import '../../core/ui/motion/entrance.dart';
import '../../core/ui/motion/spring_page_route.dart';
import '../heatmap/presentation/gymmane/heat_palette.dart';
import 'about_author_page.dart';
import 'backup_actions.dart';

/// Application settings screen for theme mode, weight unit, Bluetooth-first
/// rest-timer cues + live preview, training reminders, JSON/CSV backups,
/// and GymVisual attribution.
class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  static const int _minSettingsRestSeconds = 30;
  static const int _maxSettingsRestSeconds = 300;
  static const int _restStepSeconds = 30;

  bool _headsetConnected = false;
  bool _previewingCue = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(_refreshHeadsetStatus);
  }

  Future<void> _refreshHeadsetStatus() async {
    final connected = await ref
        .read(restAudioBridgeProvider)
        .isHeadsetConnected();
    if (!mounted) return;
    setState(() => _headsetConnected = connected);
  }

  Future<void> _playPreviewCue(AppSettings settings) async {
    if (_previewingCue) return;
    HapticFeedback.selectionClick();
    setState(() => _previewingCue = true);
    try {
      final bridge = ref.read(restAudioBridgeProvider);
      final connected = await bridge.isHeadsetConnected();
      await bridge.playPreviewCue(
        alertMode: settings.restAlertMode,
        vibrate: settings.restVibrationEnabled,
      );
      if (!mounted) return;
      setState(() => _headsetConnected = connected);

      String? notice;
      switch (settings.restAlertMode) {
        case RestAlertMode.headphoneOnly:
          if (!connected) {
            notice = '未检测到耳机：当前仅触发震动。连接蓝牙/有线耳机或切换为「媒体通道自动」可试听提示音。';
          }
        case RestAlertMode.vibrateOnly:
          notice = '当前为「仅震动」模式，未播放音频。';
        case RestAlertMode.silent:
          notice = '当前为「静音」模式。';
        case RestAlertMode.mediaAuto:
          break;
      }
      if (notice != null) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(notice)));
      }
    } finally {
      if (mounted) {
        setState(() => _previewingCue = false);
      }
    }
  }

  String _headsetStatusLabel(RestAlertMode mode) {
    return switch (mode) {
      RestAlertMode.vibrateOnly => '仅震动提醒，不播放提示音',
      RestAlertMode.silent => '静音模式，不播放提示音',
      RestAlertMode.headphoneOnly =>
        _headsetConnected ? '已连接耳机，提示音仅从耳机播放' : '未检测到耳机（当前仅震动模式）',
      RestAlertMode.mediaAuto =>
        _headsetConnected ? '已连接耳机，提示音仅从耳机播放' : '未检测到耳机（将通过媒体通道播放）',
    };
  }

  String _alertModeDescription(RestAlertMode mode) {
    return switch (mode) {
      RestAlertMode.headphoneOnly => '连接蓝牙/有线耳机时从耳机播放并短暂压低音乐，未连耳机仅震动。',
      RestAlertMode.mediaAuto => '通过媒体通道播放提示音并短暂压低音乐，无耳机时外放。',
      RestAlertMode.vibrateOnly => '休息结束仅震动提醒，不播放音频。',
      RestAlertMode.silent => '休息结束不发声也不震动，仅计时归零。',
    };
  }

  Future<void> _adjustDefaultRest(AppSettings settings, int delta) async {
    HapticFeedback.selectionClick();
    final next = (settings.defaultRestSeconds + delta).clamp(
      _minSettingsRestSeconds,
      _maxSettingsRestSeconds,
    );
    if (next == settings.defaultRestSeconds) return;
    final saved = await ref
        .read(appSettingsProvider.notifier)
        .setDefaultRestSeconds(settings, next);
    if (!saved && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('休息时长设置保存失败，当前页面仍可继续使用。')),
      );
    }
  }

  Future<void> _toggleReminder(AppSettings settings, bool value) async {
    final service = ref.read(notificationServiceProvider);
    if (!value) {
      final cancelled = await service.cancelWorkoutReminder();
      final saved = await ref
          .read(appSettingsProvider.notifier)
          .setReminderEnabled(settings, false);
      if (mounted && (!cancelled || !saved)) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('提醒已关闭；通知服务未完全响应，但训练记录不受影响。')),
        );
      }
      return;
    }

    final granted = await service.requestPermission();
    if (!mounted) return;
    if (!granted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('通知权限未开启，训练记录仍可正常使用。')),
      );
      return;
    }
    final scheduled = await service.scheduleDailyWorkoutReminder();
    final saved =
        scheduled &&
        await ref
            .read(appSettingsProvider.notifier)
            .setReminderEnabled(settings, true);
    if (!mounted) return;
    if (!scheduled || !saved) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('通知服务不可用，训练记录仍可正常使用。')),
      );
    } else {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('每日提醒已开启。')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final settings =
        ref.watch(appSettingsProvider).valueOrNull ?? AppSettings.defaults;
    final clampedRest = settings.defaultRestSeconds.clamp(
      _minSettingsRestSeconds,
      _maxSettingsRestSeconds,
    );

    return Scaffold(
      appBar: AppBar(title: const Text('设置')),
      body: RiseScope(
        id: 'ironlog-settings',
        once: false,
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
              sliver: SliverList(
                delegate: SliverChildListDelegate(
                  riseAll([
                _SectionLabel(title: '外观与单位', colors: colors),
                const SizedBox(height: 8),
                GlassCard(
                  padding: const EdgeInsets.all(16),
                  child: Material(
                    type: MaterialType.transparency,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                      Text('外观主题', style: AppTypography.cardTitle),
                      const SizedBox(height: 10),
                      SegmentedButton<String>(
                        showSelectedIcon: false,
                        segments: const [
                          ButtonSegment<String>(
                            value: 'system',
                            label: Text('跟随系统'),
                          ),
                          ButtonSegment<String>(
                            value: 'light',
                            label: Text('浅色'),
                          ),
                          ButtonSegment<String>(
                            value: 'dark',
                            label: Text('深色'),
                          ),
                        ],
                        selected: <String>{settings.themeMode},
                        onSelectionChanged: (selection) async {
                          HapticFeedback.selectionClick();
                          await ref
                              .read(appSettingsProvider.notifier)
                              .setThemeMode(settings, selection.first);
                        },
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 14),
                        child: Divider(height: 1),
                      ),
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('热力图体型', style: AppTypography.cardTitle),
                                const SizedBox(height: 2),
                                Text(
                                  '切换前后视肌肉解剖图轮廓',
                                  style: AppTypography.caption.copyWith(
                                    color: colors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          SegmentedButton<String>(
                            showSelectedIcon: false,
                            segments: const [
                              ButtonSegment<String>(
                                value: 'male',
                                label: Text('男'),
                              ),
                              ButtonSegment<String>(
                                value: 'female',
                                label: Text('女'),
                              ),
                            ],
                            selected: <String>{settings.bodyArtSex},
                            onSelectionChanged: (selection) async {
                              HapticFeedback.selectionClick();
                              await ref
                                  .read(appSettingsProvider.notifier)
                                  .setBodyArtSex(settings, selection.first);
                            },
                          ),
                        ],
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 14),
                        child: Divider(height: 1),
                      ),
                      Text('热力图配色', style: AppTypography.cardTitle),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final tone in kHeatTones)
                            ChoiceChip(
                              label: Text(localizedHeatToneLabel(tone)),
                              selected: settings.heatmapTone == tone,
                              selectedColor: colors.accent.withValues(
                                alpha: 0.18,
                              ),
                              onSelected: (_) async {
                                HapticFeedback.selectionClick();
                                await ref
                                    .read(appSettingsProvider.notifier)
                                    .setHeatmapTone(settings, tone);
                              },
                            ),
                        ],
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 14),
                        child: Divider(height: 1),
                      ),
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('重量单位', style: AppTypography.cardTitle),
                                const SizedBox(height: 2),
                                Text(
                                  '内部统一按 kg 规范保存，热力图不受单位切换影响',
                                  style: AppTypography.caption.copyWith(
                                    color: colors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          SegmentedButton<WeightUnit>(
                            showSelectedIcon: false,
                            segments: const [
                              ButtonSegment<WeightUnit>(
                                value: WeightUnit.kg,
                                label: Text('kg'),
                              ),
                              ButtonSegment<WeightUnit>(
                                value: WeightUnit.lb,
                                label: Text('lb'),
                              ),
                            ],
                            selected: <WeightUnit>{settings.weightUnit},
                            onSelectionChanged: (selection) async {
                              HapticFeedback.selectionClick();
                              final saved = await ref
                                  .read(appSettingsProvider.notifier)
                                  .setWeightUnit(
                                    settings,
                                    selection.first.name,
                                  );
                              if (!saved && context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('单位设置保存失败，当前页面仍可继续使用。'),
                                  ),
                                );
                              }
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                ),
                const SizedBox(height: 18),
                _SectionLabel(title: '组间歇与耳机音频', colors: colors),
                const SizedBox(height: 8),
                GlassCard(
                  padding: const EdgeInsets.all(16),
                  child: Material(
                    type: MaterialType.transparency,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                      Wrap(
                        spacing: 12,
                        runSpacing: 10,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        alignment: WrapAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('默认组间歇', style: AppTypography.cardTitle),
                              const SizedBox(height: 2),
                              Text(
                                '每次按 30s 调节（30s – 300s）',
                                style: AppTypography.caption.copyWith(
                                  color: colors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              OutlinedButton(
                                onPressed:
                                    clampedRest <= _minSettingsRestSeconds
                                        ? null
                                        : () => _adjustDefaultRest(
                                            settings,
                                            -_restStepSeconds,
                                          ),
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size(54, 38),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                  ),
                                ),
                                child: const Text('-30s'),
                              ),
                              const SizedBox(width: 10),
                              Text(
                                '${clampedRest}s',
                                style: AppTypography.tabularNumbers(
                                  AppTypography.sectionTitle.copyWith(
                                    color: colors.accent,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              OutlinedButton(
                                onPressed:
                                    clampedRest >= _maxSettingsRestSeconds
                                        ? null
                                        : () => _adjustDefaultRest(
                                            settings,
                                            _restStepSeconds,
                                          ),
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size(54, 38),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                  ),
                                ),
                                child: const Text('+30s'),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 14),
                        child: Divider(height: 1),
                      ),
                      Text('休息结束提示方式', style: AppTypography.cardTitle),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final option in const [
                            (
                              mode: RestAlertMode.headphoneOnly,
                              label: '仅耳机发声',
                            ),
                            (mode: RestAlertMode.mediaAuto, label: '媒体通道自动'),
                            (mode: RestAlertMode.vibrateOnly, label: '仅震动'),
                            (mode: RestAlertMode.silent, label: '静音'),
                          ])
                            ChoiceChip(
                              label: Text(option.label),
                              selected: settings.restAlertMode == option.mode,
                              selectedColor: colors.accent.withValues(
                                alpha: 0.18,
                              ),
                              onSelected: (_) async {
                                HapticFeedback.selectionClick();
                                await ref
                                    .read(appSettingsProvider.notifier)
                                    .setRestAlertMode(settings, option.mode);
                              },
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _alertModeDescription(settings.restAlertMode),
                        style: AppTypography.caption.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 10),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('休息结束震动提示'),
                        subtitle: const Text('触发休息结束提示时伴随轻量震动反馈'),
                        value: settings.restVibrationEnabled,
                        onChanged: (value) async {
                          HapticFeedback.selectionClick();
                          await ref
                              .read(appSettingsProvider.notifier)
                              .setRestVibrationEnabled(settings, value);
                        },
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: colors.glassTint,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: colors.cardBorder),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              _headsetConnected
                                  ? Icons.headphones_rounded
                                  : Icons.headset_off_rounded,
                              color: _headsetConnected
                                  ? colors.recoveryLow
                                  : colors.textSecondary,
                              size: 20,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                _headsetStatusLabel(settings.restAlertMode),
                                style: AppTypography.caption.copyWith(
                                  color: _headsetConnected
                                      ? colors.textPrimary
                                      : colors.textSecondary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            FilledButton.tonalIcon(
                              onPressed: _previewingCue
                                  ? null
                                  : () => _playPreviewCue(settings),
                              icon: const Icon(
                                Icons.volume_up_rounded,
                                size: 18,
                              ),
                              label: const Text('试听提示音'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                ),
                const SizedBox(height: 18),
                _SectionLabel(title: '提醒与备份', colors: colors),
                const SizedBox(height: 8),
                GlassCard(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Material(
                    type: MaterialType.transparency,
                    child: Column(
                      children: [
                      SwitchListTile(
                        title: const Text('训练提醒'),
                        subtitle: Text(
                          settings.remindersEnabled
                              ? '已开启每日非精确提醒'
                              : '关闭时仍可正常记录训练',
                        ),
                        value: settings.remindersEnabled,
                        onChanged: (value) => _toggleReminder(settings, value),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.data_object_rounded),
                        title: const Text('导出 JSON 备份'),
                        subtitle: const Text('默认保存为本地 .json 文件（完整数据与设置）'),
                        trailing: IconButton(
                          tooltip: '预览/分享/复制',
                          icon: const Icon(Icons.more_horiz_rounded),
                          onPressed: () => BackupActions.exportData(
                            context,
                            ref,
                            asCsv: false,
                            openPreview: true,
                          ),
                        ),
                        onTap: () => BackupActions.exportData(
                          context,
                          ref,
                          asCsv: false,
                        ),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.table_chart_outlined),
                        title: const Text('导出 CSV'),
                        subtitle: const Text('默认保存为本地 .csv 文件（训练组明细）'),
                        trailing: IconButton(
                          tooltip: '预览/分享/复制',
                          icon: const Icon(Icons.more_horiz_rounded),
                          onPressed: () => BackupActions.exportData(
                            context,
                            ref,
                            asCsv: true,
                            openPreview: true,
                          ),
                        ),
                        onTap: () =>
                            BackupActions.exportData(context, ref, asCsv: true),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.file_open_outlined),
                        title: const Text('导入 JSON 备份'),
                        subtitle: const Text('默认选择本地 .json 文件，校验后原子替换（失败自动回滚）'),
                        trailing: IconButton(
                          tooltip: '粘贴 JSON 文本导入',
                          icon: const Icon(Icons.content_paste_go_rounded),
                          onPressed: () => BackupActions.importJson(
                            context,
                            ref,
                            preferPaste: true,
                          ),
                        ),
                        onTap: () => BackupActions.importJson(context, ref),
                      ),
                    ],
                  ),
                ),
                ),
                const SizedBox(height: 18),
                _SectionLabel(title: '关于与归属', colors: colors),
                const SizedBox(height: 8),
                GlassCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Material(
                        type: MaterialType.transparency,
                        child: ListTile(
                          key: const Key('settings-about-author-tile'),
                          contentPadding: EdgeInsets.zero,
                          leading: ClipOval(
                            child: Image.asset(
                              'assets/branding/author_avatar.jpg',
                              width: 44,
                              height: 44,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => CircleAvatar(
                                radius: 22,
                                backgroundColor: colors.accent.withValues(
                                  alpha: 0.16,
                                ),
                                child: Icon(
                                  Icons.person_rounded,
                                  color: colors.accent,
                                ),
                              ),
                            ),
                          ),
                          title: Text('关于作者', style: AppTypography.cardTitle),
                          subtitle: Text(
                            'LERNEN814 · 查看开发者简介与开源信息',
                            style: AppTypography.caption.copyWith(
                              color: colors.textSecondary,
                            ),
                          ),
                          trailing: Icon(
                            Icons.chevron_right_rounded,
                            color: colors.textSecondary,
                          ),
                          onTap: () {
                            HapticFeedback.selectionClick();
                            Navigator.of(context).push<void>(
                              SpringPageRoute<void>(
                                builder: (_) => const AboutAuthorPage(),
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Divider(height: 1),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Text('IronLog', style: AppTypography.cardTitle),
                          const Spacer(),
                          Text(
                            'v2.1.0',
                            style: AppTypography.tabularNumbers(
                              AppTypography.caption.copyWith(
                                color: colors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '所有训练日志、1RM 计算与身体数据均保存在本机离线存储中，不依赖网络或账号。',
                        style: AppTypography.caption.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 10),
                      const Divider(height: 1),
                      const SizedBox(height: 10),
                      Text(
                        '动作媒体资源归属',
                        style: AppTypography.label.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '© Gym visual - https://gymvisual.com/',
                        style: AppTypography.bodyStrong.copyWith(
                          color: colors.accent,
                        ),
                      ),
                      const SizedBox(height: 10),
                      const Divider(height: 1),
                      const SizedBox(height: 10),
                      Text(
                        '解剖热力图与动效组件开源致谢',
                        style: AppTypography.label.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'GymMane UI Kit (GPL-3.0) - https://github.com/InlitX/GymMane',
                        style: AppTypography.caption.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ])),
            ),
          ),
        ],
      ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.title, required this.colors});

  final String title;
  final AppColors colors;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Text(
        title,
        style: AppTypography.caption.copyWith(
          color: colors.textSecondary,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
