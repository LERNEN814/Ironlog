import 'dart:ui' as ui;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import 'glass_recede.dart';

/// Progressive top/bottom blur fade powered by `assets/shaders/edge_fade.frag`
/// with a safe gradient/strip fallback when shaders are unavailable (e.g.
/// headless test hosts).
class EdgeBlur extends StatefulWidget {
  const EdgeBlur({
    super.key,
    required this.height,
    this.top = true,
    this.sigma = 14,
    this.shade = 1,
  });

  final double height;
  final bool top;
  final double sigma;
  final double shade;

  @override
  State<EdgeBlur> createState() => _EdgeBlurState();
}

class _EdgeBlurState extends State<EdgeBlur> {
  static Future<ui.FragmentProgram>? _loading;
  static ui.FragmentProgram? _program;

  final List<ui.FragmentShader> _shaders = <ui.FragmentShader>[];
  List<ui.ImageFilter>? _filters;
  Object? _filtersFor;

  @override
  void initState() {
    super.initState();
    edgeBlurRaster.addListener(_rerender);
    if (_program != null || !ui.ImageFilter.isShaderFilterSupported) return;
    (_loading ??= ui.FragmentProgram.fromAsset(
      'assets/shaders/edge_fade.frag',
    )).then((program) {
      _program = program;
      if (mounted) setState(() {});
    }, onError: (_) {});
  }

  void _rerender() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    edgeBlurRaster.removeListener(_rerender);
    _dropShaders();
    super.dispose();
  }

  void _dropShaders() {
    for (final shader in _shaders) {
      shader.dispose();
    }
    _shaders.clear();
  }

  List<ui.ImageFilter> _layers(ui.FragmentProgram program, double dpr) {
    final key = (widget.height, widget.top, widget.sigma, dpr);
    if (_filters != null && _filtersFor == key) return _filters!;
    _dropShaders();

    ui.ImageFilter layer(double sigma, double from, double to) {
      final shader = program.fragmentShader()
        ..setFloat(2, widget.height * dpr)
        ..setFloat(3, from)
        ..setFloat(4, to)
        ..setFloat(5, widget.top ? 1 : 0);
      _shaders.add(shader);
      return ui.ImageFilter.compose(
        outer: ui.ImageFilter.shader(shader),
        inner: ui.ImageFilter.blur(
          sigmaX: sigma,
          sigmaY: sigma,
          tileMode: ui.TileMode.clamp,
        ),
      );
    }

    _filtersFor = key;
    return _filters = <ui.ImageFilter>[
      layer(widget.sigma * 0.85, 0.06, 0.85),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final program = _program;
    final disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    return IgnorePointer(
      child: SizedBox(
        height: widget.height,
        child: Stack(
          children: [
            if (blurEffects && !disableAnimations && program != null)
              for (final filter in _layers(
                program,
                edgeBlurRaster.value ?? MediaQuery.devicePixelRatioOf(context),
              ))
                Positioned.fill(
                  child: ClipRect(
                    child: BackdropFilter(
                      filter: filter,
                      child: const SizedBox.expand(),
                    ),
                  ),
                ),
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: widget.top
                        ? Alignment.topCenter
                        : Alignment.bottomCenter,
                    end: widget.top
                        ? Alignment.bottomCenter
                        : Alignment.topCenter,
                    colors: [
                      for (final alpha in const [
                        0.82,
                        0.60,
                        0.36,
                        0.15,
                        0.04,
                        0.0,
                      ])
                        colors.canvas.withValues(alpha: alpha * widget.shade),
                    ],
                    stops: const [0, 0.2, 0.42, 0.64, 0.84, 1],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
