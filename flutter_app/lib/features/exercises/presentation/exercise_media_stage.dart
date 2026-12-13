// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../../core/models/exercise_template.dart';

/// Studio-framed white-mat media stage for GymVisual 180x180 white-background
/// GIFs and static thumbnails.
///
/// Renders a pure white (`#FFFFFF`) rounded card mat with subtle theme-aware
/// borders and gentle inner padding so white-background exercise animations
/// look intentional and crisp in both light and dark themes.
class ExerciseMediaStage extends StatefulWidget {
  const ExerciseMediaStage({
    super.key,
    required this.exercise,
    this.animate = false,
    this.size = 180,
  });

  final ExerciseTemplate exercise;
  final bool animate;
  final double size;

  @override
  State<ExerciseMediaStage> createState() => _ExerciseMediaStageState();
}

class _ExerciseMediaStageState extends State<ExerciseMediaStage> {
  bool _isPaused = false;

  @override
  void didUpdateWidget(covariant ExerciseMediaStage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.exercise.id != widget.exercise.id ||
        oldWidget.animate != widget.animate) {
      _isPaused = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final gifPath = _nonEmptyPath(widget.exercise.mediaGifPath);
    final imagePath = _nonEmptyPath(widget.exercise.mediaImagePath);
    final canToggleGif = widget.animate && gifPath != null;
    final activePath = canToggleGif && !_isPaused ? gifPath : imagePath;
    final radius = BorderRadius.circular(20);
    final innerPadding = widget.size >= 120 ? 10.0 : 4.0;

    final stage = Container(
      width: widget.size,
      height: widget.size,
      decoration: BoxDecoration(
        color: const Color(0xFFFFFFFF),
        borderRadius: radius,
        border: Border.all(
          color: isDark
              ? const Color(0xFFE5E7EB).withValues(alpha: 0.28)
              : const Color(0xFFE2E8F0),
          width: isDark ? 1.5 : 1.0,
        ),
        boxShadow: [
          if (isDark)
            BoxShadow(
              color: Colors.white.withValues(alpha: 0.08),
              blurRadius: 16,
              spreadRadius: 1,
            ),
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.30 : 0.06),
            blurRadius: isDark ? 14 : 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Padding(
              padding: EdgeInsets.all(innerPadding),
              child: activePath == null
                  ? _StagePlaceholder(compact: widget.size < 100)
                  : Image.asset(
                      activePath,
                      fit: BoxFit.contain,
                      errorBuilder: (_, _, _) =>
                          _StagePlaceholder(compact: widget.size < 100),
                    ),
            ),
            if (canToggleGif)
              Positioned(
                right: 8,
                bottom: 8,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: const Color(0xFF111827).withValues(alpha: 0.68),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: widget.size >= 140 ? 9 : 6,
                      vertical: 4,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _isPaused
                              ? Icons.play_arrow_rounded
                              : Icons.pause_rounded,
                          size: 14,
                          color: Colors.white,
                        ),
                        if (widget.size >= 140) ...[
                          const SizedBox(width: 3),
                          Text(
                            _isPaused ? '重播' : '暂停',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );

    if (!canToggleGif) {
      return stage;
    }

    return Semantics(
      button: true,
      label: _isPaused ? '播放动作演示' : '暂停动作演示',
      child: GestureDetector(
        onTap: () => setState(() => _isPaused = !_isPaused),
        child: stage,
      ),
    );
  }

  static String? _nonEmptyPath(String? path) {
    final trimmed = path?.trim();
    return trimmed != null && trimmed.isNotEmpty ? trimmed : null;
  }
}

class _StagePlaceholder extends StatelessWidget {
  const _StagePlaceholder({required this.compact});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xFFF3F4F6),
        borderRadius: BorderRadius.circular(compact ? 12 : 14),
      ),
      child: Center(
        child: Icon(
          Icons.fitness_center_rounded,
          size: compact ? 24 : 44,
          color: const Color(0xFF9CA3AF),
        ),
      ),
    );
  }
}
