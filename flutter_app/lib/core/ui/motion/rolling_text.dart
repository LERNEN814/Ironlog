import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

final Map<(TextStyle, double), double> _digitCells =
    <(TextStyle, double), double>{};

/// Returns a consistent monospace cell width for digits in [style] so
/// vertical odometer rolling never jitters horizontally.
double digitCell(TextStyle style, TextScaler scaler) {
  if (_digitCells.length > 48) _digitCells.clear();
  return _digitCells.putIfAbsent((style, scaler.scale(100)), () {
    var widest = 0.0;
    for (var d = 0; d < 10; d++) {
      final painter = TextPainter(
        text: TextSpan(text: '$d', style: style),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
      )..layout();
      if (painter.width > widest) widest = painter.width;
      painter.dispose();
    }
    return widest.ceilToDouble();
  });
}

/// GymMane-style vertical odometer text ticker with directional velocity stretch
/// (`countsDown` forces direction, otherwise inferred from numeric change).
class RollingText extends StatefulWidget {
  const RollingText(
    this.text, {
    super.key,
    required this.style,
    this.duration = const Duration(milliseconds: 380),
    this.countsDown,
    this.textAlign = TextAlign.left,
  });

  final String text;
  final TextStyle style;
  final Duration duration;
  final bool? countsDown;
  final TextAlign textAlign;

  @override
  State<RollingText> createState() => _RollingTextState();
}

class _RollingTextState extends State<RollingText> {
  static const Duration _burst = Duration(milliseconds: 180);

  bool _up = true;
  bool _rapid = false;
  DateTime? _changedAt;

  static double? _numeric(String s) {
    final cleaned = s
        .replaceAll(RegExp(r'[,٫]'), '.')
        .replaceAll(RegExp(r'[^0-9.]'), '');
    return cleaned.isEmpty ? null : double.tryParse(cleaned);
  }

  @override
  void didUpdateWidget(RollingText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text == widget.text) return;
    final now = DateTime.now();
    _rapid = _changedAt != null && now.difference(_changedAt!) < _burst;
    _changedAt = now;

    final forced = widget.countsDown;
    if (forced != null) {
      _up = !forced;
      return;
    }
    final prevVal = _numeric(oldWidget.text);
    final nextVal = _numeric(widget.text);
    if (prevVal != null && nextVal != null && prevVal != nextVal) {
      _up = nextVal > prevVal;
    }
  }

  @override
  Widget build(BuildContext context) {
    final chars = widget.text.characters.toList();
    final count = chars.length;
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final scaler = MediaQuery.textScalerOf(context);
    final line =
        scaler.scale(widget.style.fontSize ?? 14) * (widget.style.height ?? 1.2);
    final digitWidth = digitCell(widget.style, scaler);

    final row = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < count; i++)
          _RollingChar(
            key: ValueKey(count - i),
            char: chars[i],
            style: widget.style,
            up: _up,
            duration: reduce || _rapid ? Duration.zero : widget.duration,
            solo: _rapid,
            line: line,
            width: _isDigit(chars[i]) ? digitWidth : null,
          ),
      ],
    );

    final align = switch (widget.textAlign) {
      TextAlign.right || TextAlign.end => Alignment.centerRight,
      TextAlign.center => Alignment.center,
      _ => Alignment.centerLeft,
    };

    return Semantics(
      label: widget.text,
      excludeSemantics: true,
      child: AnimatedSize(
        duration: reduce || _rapid
            ? const Duration(milliseconds: 1)
            : const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        alignment: align,
        child: Stack(
          alignment: align,
          children: [
            Directionality(textDirection: TextDirection.ltr, child: row),
            // Keeps whole-string finders and hit-testing aligned with the
            // animated odometer row without double rendering.
            Positioned.fill(
              child: ExcludeSemantics(
                child: Opacity(
                  opacity: 0,
                  child: Align(
                    alignment: align,
                    child: Text(
                      widget.text,
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.clip,
                      style: widget.style,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static bool _isDigit(String c) =>
      c.length == 1 && c.codeUnitAt(0) >= 48 && c.codeUnitAt(0) <= 57;
}

class _RollingChar extends StatelessWidget {
  const _RollingChar({
    super.key,
    required this.char,
    required this.style,
    required this.up,
    required this.duration,
    required this.line,
    this.solo = false,
    this.width,
  });

  final String char;
  final TextStyle style;
  final bool up;
  final Duration duration;
  final double line;
  final bool solo;
  final double? width;

  static const TextHeightBehavior _tight = TextHeightBehavior(
    applyHeightToFirstAscent: false,
    applyHeightToLastDescent: false,
  );

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: SizedBox(
        height: line,
        width: width,
        child: AnimatedSwitcher(
          duration: duration,
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          layoutBuilder: (current, previous) => Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [if (!solo) ...previous, ?current],
          ),
          transitionBuilder: (child, animation) {
            final incoming = (child.key as ValueKey?)?.value == char;
            final from = incoming ? (up ? 0.72 : -0.72) : (up ? -0.72 : 0.72);
            return AnimatedBuilder(
              animation: animation,
              child: child,
              builder: (_, kid) {
                final t = animation.value;
                final rush = math.sin(t.clamp(0.0, 1.0) * math.pi);
                return Opacity(
                  opacity: (t * t).clamp(0.0, 1.0),
                  child: Transform.translate(
                    offset: Offset(0, from * line * (1 - t)),
                    child: Transform.scale(
                      scaleX: 1 - 0.04 * rush,
                      scaleY: 1 + 0.14 * rush,
                      child: kid,
                    ),
                  ),
                );
              },
            );
          },
          child: Text(
            char,
            key: ValueKey(char),
            style: style,
            textHeightBehavior: _tight,
          ),
        ),
      ),
    );
  }
}
