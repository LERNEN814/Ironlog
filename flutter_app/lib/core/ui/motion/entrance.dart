import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'rolling_text.dart';

/// Controls whether nested [Rise] and [RollIn] widgets animate on mount.
class RiseScope extends StatefulWidget {
  const RiseScope({
    super.key,
    required this.id,
    required this.child,
    this.once = true,
  });

  final String id;
  final Widget child;
  final bool once;

  static final Set<String> _played = <String>{};

  static bool animates(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_RiseFlag>()?.on ?? true;

  @override
  State<RiseScope> createState() => _RiseScopeState();
}

class _RiseScopeState extends State<RiseScope> {
  late final bool _on = !widget.once || RiseScope._played.add(widget.id);

  @override
  Widget build(BuildContext context) => _RiseFlag(on: _on, child: widget.child);
}

class _RiseFlag extends InheritedWidget {
  const _RiseFlag({required this.on, required super.child});

  final bool on;

  @override
  bool updateShouldNotify(_RiseFlag old) => old.on != on;
}

/// Wraps a list of widgets in staggered [Rise] entrance animations while
/// leaving pure [SizedBox] spacers untouched.
List<Widget> riseAll(List<Widget> children, {int from = 0}) {
  var index = from;
  return <Widget>[
    for (final child in children)
      child is SizedBox && child.child == null
          ? child
          : Rise(index: index++, child: child),
  ];
}

/// GymMane-style staggered card entrance (`70ms` step, `22px` slide-up,
/// `0.97 -> 1.0` scale, and fade with `Curves.easeOutCubic`).
class Rise extends StatefulWidget {
  const Rise({super.key, required this.index, required this.child});

  final int index;
  final Widget child;

  @override
  State<Rise> createState() => _RiseState();
}

class _RiseState extends State<Rise> with SingleTickerProviderStateMixin {
  static const int _motionMs = 520;

  late final int _delayMs = 30 + widget.index.clamp(0, 7) * 70;
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: _delayMs + _motionMs),
  );
  late final Animation<double> _progress = CurvedAnimation(
    parent: _controller,
    curve: Interval(
      _delayMs / (_delayMs + _motionMs),
      1,
      curve: Curves.easeOutCubic,
    ),
  );
  bool? _animate;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_animate != null) return;
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    _animate = RiseScope.animates(context) && !reduce;
    if (_animate!) {
      _controller.forward();
    } else {
      _controller.value = 1;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_animate != true) return widget.child;
    return FadeTransition(
      opacity: _progress,
      child: AnimatedBuilder(
        animation: _progress,
        child: widget.child,
        builder: (context, child) {
          final v = _progress.value;
          final scale = 0.97 + 0.03 * v;
          return Transform.translate(
            offset: Offset(0, 22 * (1 - v)),
            child: Transform.scale(scale: scale, child: child),
          );
        },
      ),
    );
  }
}

/// Counts numeric characters smoothly up to their target value on mount,
/// switching to live [RollingText] thereafter.
class RollIn extends StatefulWidget {
  const RollIn(
    this.text, {
    super.key,
    required this.style,
    this.textAlign = TextAlign.left,
  });

  final String text;
  final TextStyle style;
  final TextAlign textAlign;

  @override
  State<RollIn> createState() => _RollInState();
}

class _RollInState extends State<RollIn> with SingleTickerProviderStateMixin {
  static const Duration _run = Duration(milliseconds: 900);
  static const TextHeightBehavior _tight = TextHeightBehavior(
    applyHeightToFirstAscent: false,
    applyHeightToLastDescent: false,
  );

  AnimationController? _controller;

  @override
  void initState() {
    super.initState();
    if (!widget.text.contains(RegExp('[1-9]'))) return;
    _controller = AnimationController(vsync: this, duration: _run)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed && mounted) {
          setState(() {});
        }
      });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final controller = _controller;
    if (controller == null || controller.isAnimating || controller.isCompleted) {
      return;
    }
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduce || !RiseScope.animates(context)) {
      controller.value = 1;
    } else {
      controller.forward();
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (controller == null || controller.isCompleted) {
      return RollingText(
        widget.text,
        style: widget.style,
        textAlign: widget.textAlign,
        countsDown: false,
        duration: const Duration(milliseconds: 560),
      );
    }

    final chars = widget.text.characters.toList();
    final digitIndices = <int>[
      for (var i = 0; i < chars.length; i++)
        if (_isDigit(chars[i])) i,
    ];
    final total = int.parse(digitIndices.map((i) => chars[i]).join());
    final scaler = MediaQuery.textScalerOf(context);
    final line =
        scaler.scale(widget.style.fontSize ?? 14) * (widget.style.height ?? 1.2);
    final cell = digitCell(widget.style, scaler);

    return Semantics(
      label: widget.text,
      excludeSemantics: true,
      child: AnimatedBuilder(
        animation: controller,
        builder: (context, _) {
          final count = total * Curves.easeOutCubic.transform(controller.value);
          return Stack(
            alignment: Alignment.centerLeft,
            children: [
              Directionality(
                textDirection: TextDirection.ltr,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var i = 0; i < chars.length; i++)
                      if (!_isDigit(chars[i]))
                        SizedBox(
                          height: line,
                          child: Center(
                            child: Text(
                              chars[i],
                              style: widget.style,
                              textHeightBehavior: _tight,
                            ),
                          ),
                        )
                      else
                        _wheel(
                          count,
                          digitIndices.length - 1 - digitIndices.indexOf(i),
                          line,
                          cell,
                        ),
                  ],
                ),
              ),
              Positioned.fill(
                child: ExcludeSemantics(
                  child: Opacity(
                    opacity: 0,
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
            ],
          );
        },
      ),
    );
  }

  Widget _wheel(double count, int place, double line, double cell) {
    final scaled = count / math.pow(10, place);
    final whole = scaled.floor();
    var pos = whole.toDouble();
    if (place == 0) {
      pos = scaled;
    } else {
      final lower = count / math.pow(10, place - 1);
      if (lower.floor() % 10 == 9) pos += lower - lower.floor();
    }
    final low = pos.floor();
    final frac = pos - low;
    final rush = math.sin(frac * math.pi);

    Widget digit(int v, double dy) => Opacity(
      opacity: (1 - (dy / line).abs()).clamp(0.0, 1.0),
      child: Transform.translate(
        offset: Offset(0, dy),
        child: Transform.scale(
          scaleY: 1 + 0.12 * rush,
          child: Text(
            '${v % 10}',
            style: widget.style,
            textHeightBehavior: _tight,
          ),
        ),
      ),
    );

    return Opacity(
      opacity: place == 0 ? 1 : scaled.clamp(0.0, 1.0),
      child: ClipRect(
        child: SizedBox(
          width: cell,
          height: line,
          child: Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              digit(low, -frac * line),
              if (frac > 0.001) digit(low + 1, (1 - frac) * line),
            ],
          ),
        ),
      ),
    );
  }

  static bool _isDigit(String c) =>
      c.length == 1 && c.codeUnitAt(0) >= 48 && c.codeUnitAt(0) <= 57;
}
