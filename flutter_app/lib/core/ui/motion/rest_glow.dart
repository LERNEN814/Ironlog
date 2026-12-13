import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';

/// Full-screen subtle perimeter edge glow pulse ported from GymMane, flashed
/// when a rest countdown reaches zero.
class RestGlow extends StatefulWidget {
  const RestGlow({super.key, this.tick = 0});

  final int tick;

  @override
  State<RestGlow> createState() => RestGlowState();
}

class RestGlowState extends State<RestGlow>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  );

  /// Plays one 2-pulse glow animation along the screen perimeter unless
  /// reduced-motion animations are disabled.
  void flash() {
    if (!mounted) return;
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return;
    _controller.forward(from: 0);
  }

  @override
  void didUpdateWidget(RestGlow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.tick != widget.tick) {
      flash();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final cornerRadius = MediaQuery.paddingOf(context).top > 30 ? 44.0 : 28.0;

    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          if (!_controller.isAnimating) return const SizedBox.expand();
          final s = math.sin(math.pi * 2 * _controller.value);
          return CustomPaint(
            size: Size.infinite,
            painter: _GlowPainter(colors.recoveryLow, s * s, cornerRadius),
          );
        },
      ),
    );
  }
}

class _GlowPainter extends CustomPainter {
  const _GlowPainter(this.color, this.level, this.radius);

  final Color color;
  final double level;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    if (level <= 0.01) return;
    final rect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius),
    );
    canvas.save();
    canvas.clipRRect(rect);
    for (final (width, blur, alpha) in const [
      (34.0, 26.0, 0.55),
      (10.0, 6.0, 0.85),
    ]) {
      canvas.drawRRect(
        rect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..color = color.withValues(alpha: alpha * level)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, blur),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_GlowPainter old) =>
      old.level != level || old.color != color || old.radius != radius;
}
