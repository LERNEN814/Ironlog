// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';

/// Zero-blur 3-layer fake bloom + subtle chromatic/ember fringe title inspired
/// by Neon Motion UI's `ChromaticTitle`.
///
/// Background halo and chromatic fringe layers paint directly via [TextPainter]
/// inside a single [CustomPaint] (zero Gaussian blur and only one foreground
/// [Text] node in the widget tree), keeping 120 Hz performance and crisp
/// legibility across dark and light themes.
class ChromaticBloomText extends StatefulWidget {
  const ChromaticBloomText(
    this.text, {
    super.key,
    required this.style,
    this.accentColor,
    this.showChromaticFringe = true,
    this.showShimmerBars = false,
    this.textAlign = TextAlign.start,
  });

  final String text;
  final TextStyle style;
  final Color? accentColor;
  final bool showChromaticFringe;
  final bool showShimmerBars;
  final TextAlign textAlign;

  @override
  State<ChromaticBloomText> createState() => _ChromaticBloomTextState();
}

class _ChromaticBloomTextState extends State<ChromaticBloomText>
    with SingleTickerProviderStateMixin {
  AnimationController? _shimmerController;

  void _syncShimmer(bool animate) {
    if (animate) {
      _shimmerController ??= AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 900),
      )..forward();
    } else {
      _shimmerController?.dispose();
      _shimmerController = null;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disableMotion = MediaQuery.disableAnimationsOf(context);
    _syncShimmer(widget.showShimmerBars && !disableMotion);
  }

  @override
  void didUpdateWidget(covariant ChromaticBloomText oldWidget) {
    super.didUpdateWidget(oldWidget);
    final disableMotion = MediaQuery.disableAnimationsOf(context);
    _syncShimmer(widget.showShimmerBars && !disableMotion);
  }

  @override
  void dispose() {
    _shimmerController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = widget.accentColor ?? colors.accent;
    final baseColor = widget.style.color ?? colors.textPrimary;
    final resolvedStyle = DefaultTextStyle.of(
      context,
    ).style.merge(widget.style).copyWith(color: baseColor);
    final textDirection = Directionality.of(context);
    final textScaler = MediaQuery.textScalerOf(context);

    final bloomText = CustomPaint(
      painter: _ChromaticBloomPainter(
        text: widget.text,
        style: resolvedStyle,
        accent: accent,
        isDark: isDark,
        showChromaticFringe: widget.showChromaticFringe,
        textAlign: widget.textAlign,
        textDirection: textDirection,
        textScaler: textScaler,
      ),
      child: Text(
        widget.text,
        textAlign: widget.textAlign,
        style: resolvedStyle,
      ),
    );

    if (!widget.showShimmerBars) {
      return bloomText;
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _ShimmerBar(
          accent: accent,
          controller: _shimmerController,
          reverse: false,
        ),
        const SizedBox(width: 10),
        Flexible(child: bloomText),
        const SizedBox(width: 10),
        _ShimmerBar(
          accent: accent,
          controller: _shimmerController,
          reverse: true,
        ),
      ],
    );
  }
}

class _ChromaticBloomPainter extends CustomPainter {
  const _ChromaticBloomPainter({
    required this.text,
    required this.style,
    required this.accent,
    required this.isDark,
    required this.showChromaticFringe,
    required this.textAlign,
    required this.textDirection,
    required this.textScaler,
  });

  final String text;
  final TextStyle style;
  final Color accent;
  final bool isDark;
  final bool showChromaticFringe;
  final TextAlign textAlign;
  final TextDirection textDirection;
  final TextScaler textScaler;

  void _paintScaled(
    Canvas canvas,
    Size size, {
    required double scale,
    required Color color,
    Offset offset = Offset.zero,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: style.copyWith(color: color),
      ),
      textAlign: textAlign,
      textDirection: textDirection,
      textScaler: textScaler,
    )..layout(maxWidth: size.width);

    final cx = size.width * 0.5;
    final cy = size.height * 0.5;
    canvas.save();
    canvas.translate(cx + offset.dx, cy + offset.dy);
    canvas.scale(scale, scale);
    canvas.translate(-cx, -cy);
    tp.paint(canvas, Offset.zero);
    canvas.restore();
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || text.isEmpty) return;
    final haloColor = isDark ? Colors.white : accent;
    final fontSize = style.fontSize ?? 24.0;
    final fringe = fontSize * 0.032;

    // 3-layer zero-blur fake bloom (1.11x / 1.06x / 1.02x)
    _paintScaled(
      canvas,
      size,
      scale: 1.11,
      color: haloColor.withValues(alpha: isDark ? 0.07 : 0.06),
    );
    _paintScaled(
      canvas,
      size,
      scale: 1.06,
      color: accent.withValues(alpha: isDark ? 0.14 : 0.09),
    );
    _paintScaled(
      canvas,
      size,
      scale: 1.02,
      color: haloColor.withValues(alpha: isDark ? 0.20 : 0.11),
    );

    if (showChromaticFringe) {
      _paintScaled(
        canvas,
        size,
        scale: 1.0,
        offset: Offset(-fringe, 0),
        color: const Color(0xFFFF4D3C).withValues(alpha: isDark ? 0.36 : 0.18),
      );
      _paintScaled(
        canvas,
        size,
        scale: 1.0,
        offset: Offset(fringe, 0),
        color: const Color(0xFF3C8BFF).withValues(alpha: isDark ? 0.32 : 0.15),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ChromaticBloomPainter oldDelegate) =>
      oldDelegate.text != text ||
      oldDelegate.style != style ||
      oldDelegate.accent != accent ||
      oldDelegate.isDark != isDark ||
      oldDelegate.showChromaticFringe != showChromaticFringe ||
      oldDelegate.textAlign != textAlign;
}

class _ShimmerBar extends StatelessWidget {
  const _ShimmerBar({
    required this.accent,
    required this.controller,
    required this.reverse,
  });

  final Color accent;
  final AnimationController? controller;
  final bool reverse;

  @override
  Widget build(BuildContext context) {
    Widget buildBar(double progress) {
      final eased = Curves.easeInOutSine.transform(progress.clamp(0.0, 1.0));
      final highlight = (0.15 + eased * 0.70).clamp(0.08, 0.92);
      final colors = reverse
          ? [
              accent.withValues(alpha: 0.78),
              Colors.white.withValues(alpha: 0.80),
              accent.withValues(alpha: 0.0),
            ]
          : [
              accent.withValues(alpha: 0.0),
              Colors.white.withValues(alpha: 0.80),
              accent.withValues(alpha: 0.78),
            ];
      final stops = reverse
          ? [0.0, (1.0 - highlight).clamp(0.08, 0.92), 1.0]
          : [0.0, highlight, 1.0];
      return Container(
        width: 28,
        height: 3,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          gradient: LinearGradient(colors: colors, stops: stops),
        ),
      );
    }

    final ctrl = controller;
    if (ctrl == null) {
      return buildBar(0.5);
    }
    return AnimatedBuilder(
      animation: ctrl,
      builder: (_, _) => buildBar(ctrl.value),
    );
  }
}
