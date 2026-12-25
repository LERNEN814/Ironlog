import 'dart:async';

import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/models/exercise_template.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../heatmap/domain/ironlog_muscle_mapping.dart';
import '../../heatmap/presentation/gymmane/body_art.dart';
import '../../heatmap/presentation/gymmane/body_map.dart';
import '../data/exercise_catalog.dart';

/// Interactive 3D exercise player backed by TalktoFit's OpenGL ES 3 Android
/// `ExercisePlayerView` (`ironlog/talktofit_player` PlatformView), with
/// play/pause, speed, male/female toggle, and common-mistake comparison.
class TalktoFitPlayerWidget extends StatefulWidget {
  const TalktoFitPlayerWidget({
    super.key,
    required this.exercise,
    required this.clipId,
    required this.initialSex,
    required this.heatmapTone,
    this.mistakes = const <TalktoFitMistake>[],
    this.height = 276,
    this.enableNativePlatformView = true,
  });

  final ExerciseTemplate exercise;
  final String clipId;
  final String initialSex;
  final String heatmapTone;
  final List<TalktoFitMistake> mistakes;
  final double height;
  final bool enableNativePlatformView;

  @override
  State<TalktoFitPlayerWidget> createState() => _TalktoFitPlayerWidgetState();
}

class _TalktoFitPlayerWidgetState extends State<TalktoFitPlayerWidget>
    with WidgetsBindingObserver {
  MethodChannel? _channel;
  late String _sex;
  bool _playing = true;
  double _speed = 1.0;
  bool _ready = false;
  String? _error;
  TalktoFitMistake? _selectedMistake;
  bool _showWrongForm = true;

  bool get _canUseAndroidView =>
      widget.enableNativePlatformView &&
      !kIsWeb &&
      defaultTargetPlatform == TargetPlatform.android;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _sex = widget.initialSex == 'female' ? 'female' : 'male';
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_canUseAndroidView) return;
    switch (state) {
      case AppLifecycleState.resumed:
        unawaited(_invokeSafe('onResume'));
      case AppLifecycleState.inactive:
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
        unawaited(_invokeSafe('onPause'));
    }
  }

  @override
  void didUpdateWidget(covariant TalktoFitPlayerWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.clipId != widget.clipId) {
      _ready = false;
      _error = null;
      _selectedMistake = null;
      _showWrongForm = true;
      unawaited(_invokeLoad());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _channel?.setMethodCallHandler(null);
    super.dispose();
  }

  void _onPlatformViewCreated(int viewId) {
    final channel = MethodChannel('ironlog/talktofit_player_$viewId');
    _channel = channel;
    channel.setMethodCallHandler((call) async {
      if (!mounted) return;
      switch (call.method) {
        case 'onReady':
          setState(() {
            _ready = true;
            _error = null;
          });
        case 'onError':
          setState(() {
            _ready = false;
            _error = (call.arguments as String?) ?? '3D 动作加载失败';
          });
      }
    });
  }

  Future<void> _invokeSafe(String method, [Object? args]) async {
    final ch = _channel;
    if (ch == null) return;
    try {
      await ch.invokeMethod<void>(method, args);
    } on MissingPluginException {
      // No native platform view in VM widget tests.
    } on PlatformException {
      // Best-effort bridge call.
    }
  }

  Future<void> _invokeLoad() async {
    if (!mounted) return;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = AppColors.of(context).accent;
    await _invokeSafe('load', {
      'clipId': widget.clipId,
      'sex': _sex,
      'isDark': isDark,
      'accentColor': accent.toARGB32(),
      'speed': _speed,
      'playing': _playing,
    });
  }

  Future<void> _togglePlaying() async {
    HapticFeedback.selectionClick();
    final next = !_playing;
    setState(() => _playing = next);
    await _invokeSafe('setPlaying', next);
  }

  Future<void> _toggleSpeed() async {
    HapticFeedback.selectionClick();
    final next = _speed == 1.0 ? 0.5 : 1.0;
    setState(() => _speed = next);
    await _invokeSafe('setSpeed', next);
  }

  Future<void> _toggleSex() async {
    HapticFeedback.selectionClick();
    final next = _sex == 'female' ? 'male' : 'female';
    setState(() {
      _sex = next;
      _ready = false;
    });
    await _invokeSafe('setSex', next);
  }

  Future<void> _selectMistake(TalktoFitMistake? mistake) async {
    HapticFeedback.selectionClick();
    setState(() {
      _selectedMistake = mistake;
      _showWrongForm = true;
    });
    if (mistake == null) {
      await _invokeSafe('compareMistake', null);
    } else {
      await _invokeSafe('compareMistake', {
        'id': mistake.id,
        'region': mistake.region,
        'label': mistake.label,
        'wrong': true,
      });
    }
  }

  Future<void> _toggleWrongVsGood() async {
    final mistake = _selectedMistake;
    if (mistake == null) return;
    HapticFeedback.selectionClick();
    final nextWrong = !_showWrongForm;
    setState(() => _showWrongForm = nextWrong);
    await _invokeSafe('compareMistake', {
      'id': mistake.id,
      'region': mistake.region,
      'label': mistake.label,
      'wrong': nextWrong,
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final mapped = mapExerciseTargetMuscles(widget.exercise.targetMuscleIds);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          key: const Key('talktofit-3d-stage'),
          height: widget.height,
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF101724) : const Color(0xFFF4F6F8),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: colors.cardBorder),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.32 : 0.08),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(21),
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (_canUseAndroidView && _error == null)
                  AndroidView(
                    key: ValueKey('ttf-gl-${widget.clipId}'),
                    viewType: 'ironlog/talktofit_player',
                    creationParams: <String, Object?>{
                      'clipId': widget.clipId,
                      'sex': _sex,
                      'isDark': isDark,
                      'accentColor': colors.accent.toARGB32(),
                      'speed': _speed,
                      'playing': _playing,
                    },
                    creationParamsCodec: const StandardMessageCodec(),
                    onPlatformViewCreated: _onPlatformViewCreated,
                  ),
                if (!_canUseAndroidView || !_ready || _error != null)
                  IgnorePointer(
                    child: Container(
                      color: isDark
                          ? const Color(0xFF101724)
                          : const Color(0xFFF4F6F8),
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            BodyZoneArt(
                              muscles: mapped.primary,
                              secondaryMuscles: mapped.secondary,
                              height: widget.height * 0.62,
                              tone: widget.heatmapTone,
                              art: bodyArtFor(_sex),
                            ),
                            if (_error != null) ...[
                              const SizedBox(height: 8),
                              Text(
                                _error!,
                                style: AppTypography.caption.copyWith(
                                  color: colors.textSecondary,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                // Top-left interactive hint badge
                Positioned(
                  left: 10,
                  top: 10,
                  child: IgnorePointer(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        _selectedMistake == null
                            ? '3D · 拖动旋转 / 双指缩放'
                            : (_showWrongForm
                                  ? '错误姿势：${_selectedMistake!.labelZh}'
                                  : '正确对照：${_selectedMistake!.labelZh}'),
                        style: AppTypography.caption.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
                // Bottom control overlay bar
                Positioned(
                  left: 10,
                  right: 10,
                  bottom: 10,
                  child: Row(
                    children: [
                      _OverlayPillButton(
                        key: const Key('ttf-play-pause'),
                        icon: _playing
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                        label: _playing ? '暂停' : '播放',
                        onTap: _togglePlaying,
                      ),
                      const SizedBox(width: 6),
                      _OverlayPillButton(
                        key: const Key('ttf-speed-toggle'),
                        icon: Icons.speed_rounded,
                        label: _speed == 1.0 ? '1.0×' : '0.5×',
                        onTap: _toggleSpeed,
                      ),
                      const Spacer(),
                      _OverlayPillButton(
                        key: const Key('ttf-sex-toggle'),
                        icon: _sex == 'female'
                            ? Icons.female_rounded
                            : Icons.male_rounded,
                        label: _sex == 'female' ? '女模' : '男模',
                        onTap: _toggleSex,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        if (widget.mistakes.isNotEmpty) ...[
          const SizedBox(height: 10),
          Row(
            children: [
              Text(
                '常见错误对比',
                style: AppTypography.label.copyWith(
                  color: colors.textSecondary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              if (_selectedMistake != null)
                GestureDetector(
                  key: const Key('ttf-wrong-good-toggle'),
                  onTap: _toggleWrongVsGood,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: (_showWrongForm
                              ? colors.recoveryHigh
                              : colors.recoveryLow)
                          .withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: (_showWrongForm
                                ? colors.recoveryHigh
                                : colors.recoveryLow)
                            .withValues(alpha: 0.45),
                      ),
                    ),
                    child: Text(
                      _showWrongForm ? '切到正确对照' : '切回错误示范',
                      style: AppTypography.caption.copyWith(
                        color: _showWrongForm
                            ? colors.recoveryHigh
                            : colors.recoveryLow,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ChoiceChip(
                  key: const Key('ttf-mistake-good'),
                  label: const Text('正确动作'),
                  selected: _selectedMistake == null,
                  selectedColor: colors.recoveryLow.withValues(alpha: 0.18),
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  onSelected: (_) => _selectMistake(null),
                ),
                for (final mistake in widget.mistakes) ...[
                  const SizedBox(width: 6),
                  ChoiceChip(
                    key: ValueKey('ttf-mistake-${mistake.id}'),
                    label: Text(mistake.labelZh),
                    selected: _selectedMistake?.id == mistake.id,
                    selectedColor: colors.recoveryHigh.withValues(alpha: 0.18),
                    visualDensity: VisualDensity.compact,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    onSelected: (_) => _selectMistake(mistake),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _OverlayPillButton extends StatelessWidget {
  const _OverlayPillButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.54),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: Colors.white),
            const SizedBox(width: 4),
            Text(
              label,
              style: AppTypography.caption.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
