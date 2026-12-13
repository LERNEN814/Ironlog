import 'dart:ui' as ui;

// ignore: deprecated_member_use
import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// Whether dynamic blur effects are active (tests may toggle cleanly).
bool blurEffects = true;

/// Global modal recession progress (`0.0` idle .. `1.0` modal open).
final ValueNotifier<double> sheetRecede = ValueNotifier<double>(0);

/// High-DPI raster override synced while [GlassRecede] captures its static
/// blurred snapshot so shader shaders & raster agree for one frame.
final ValueNotifier<double?> edgeBlurRaster = ValueNotifier<double?>(null);

/// Modal glass recession container inspired by GymMane (`glass_recede.dart`).
///
/// Must wrap individual page routes (`MaterialApp.home` and [SpringPageRoute])
/// rather than `MaterialApp.builder` (which wraps the root `Navigator` and
/// would erroneously scale and blur modal sheets/dialogs pushed on its `Overlay`).
/// When a modal glass sheet opens ([sheetRecede] > 0), the background page scales
/// down to 92% with 32px rounded corners, paints anti-aliased corner wedges, and
/// overlays a cached half-resolution blurred snapshot so modal opening/closing
/// stays smooth at 60/120fps without per-frame full-screen `BackdropFilter`s.
class GlassRecede extends StatefulWidget {
  const GlassRecede({
    super.key,
    required this.child,
    this.scale = 0.08,
    this.radius = 32,
    this.recede,
    this.enabled = true,
    this.cornerColorDark = const Color(0xFF06080C),
    this.cornerColorLight = const Color(0xFF232730),
  });

  final Widget child;
  final double scale;
  final double radius;
  final ValueListenable<double>? recede;
  final bool enabled;
  final Color cornerColorDark;
  final Color cornerColorLight;

  @override
  State<GlassRecede> createState() => GlassRecedeState();
}

class GlassRecedeState extends State<GlassRecede> {
  final _key = GlobalKey();

  ui.Image? _blurred;
  bool _queued = false;

  ValueListenable<double> get _recede => widget.recede ?? sheetRecede;

  @override
  void initState() {
    super.initState();
    _recede.addListener(_sync);
    _sync();
  }

  @override
  void didUpdateWidget(GlassRecede oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.recede != widget.recede) {
      oldWidget.recede?.removeListener(_sync);
      _recede.addListener(_sync);
      _sync();
    }
  }

  @override
  void dispose() {
    _recede.removeListener(_sync);
    _blurred?.dispose();
    edgeBlurRaster.value = null;
    super.dispose();
  }

  void _sync() {
    final p = _recede.value;
    if (p <= 0.001 || !blurEffects || !widget.enabled) {
      if (_blurred != null) {
        final old = _blurred;
        _blurred = null;
        WidgetsBinding.instance.addPostFrameCallback((_) => old?.dispose());
        if (mounted) setState(() {});
      }
      return;
    }
    if (_blurred == null) {
      _queueBlur();
    }
  }

  void _queueBlur() {
    if (_queued || !mounted) return;
    _queued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _queued = false;
      if (!mounted ||
          _recede.value <= 0.001 ||
          !blurEffects ||
          !widget.enabled ||
          !TickerMode.valuesOf(context).enabled ||
          (MediaQuery.maybeDisableAnimationsOf(context) ?? false)) {
        edgeBlurRaster.value = null;
        return;
      }
      final box = _key.currentContext?.findRenderObject();
      if (box is! RenderRepaintBoundary || !box.hasSize || box.debugNeedsPaint) {
        edgeBlurRaster.value = null;
        return;
      }
      final ratio = (MediaQuery.devicePixelRatioOf(context) * 0.35).clamp(0.25, 1.2);
      if (edgeBlurRaster.value != ratio) {
        edgeBlurRaster.value = ratio;
        _queued = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _queued = false;
          _queueBlur();
        });
        WidgetsBinding.instance.scheduleFrame();
        return;
      }
      try {
        final small = box.toImageSync(pixelRatio: ratio);
        final sigma = 2.0 * ratio;
        final recorder = ui.PictureRecorder();
        Canvas(recorder).drawImage(
          small,
          Offset.zero,
          Paint()
            ..imageFilter = ui.ImageFilter.blur(
              sigmaX: sigma,
              sigmaY: sigma,
              tileMode: TileMode.mirror,
            ),
        );
        final soft = recorder.endRecording().toImageSync(
          small.width,
          small.height,
        );
        small.dispose();
        final old = _blurred;
        if (mounted) {
          setState(() => _blurred = soft);
        } else {
          soft.dispose();
        }
        old?.dispose();
      } catch (_) {
        // Headless test backends or pre-paint frames silently skip snapshot capture.
      } finally {
        edgeBlurRaster.value = null;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final active = widget.enabled && !disableAnimations;
    return ValueListenableBuilder<double>(
      valueListenable: _recede,
      builder: (context, raw, child) {
        final p = active ? raw.clamp(0.0, 1.0) : 0.0;
        if (p <= 0.001) {
          return RepaintBoundary(key: _key, child: child);
        }
        final radius = widget.radius * p;
        return Stack(
          fit: StackFit.expand,
          children: [
            Transform.scale(
              scale: 1 - widget.scale * p,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(radius),
                clipBehavior: Clip.antiAlias,
                child: Stack(
                  children: [
                    RepaintBoundary(key: _key, child: child),
                    if (_blurred != null && blurEffects && p > 0.01)
                      Positioned.fill(
                        child: IgnorePointer(
                          child: CustomPaint(
                            painter: _SoftCopy(_blurred!, p),
                          ),
                        ),
                      ),
                    if (p > 0.01)
                      Positioned.fill(
                        child: IgnorePointer(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(radius),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.12 * p),
                                width: 1.2,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (p > 0.001)
              IgnorePointer(
                child: CustomPaint(
                  painter: _Corners(
                    scale: 1 - widget.scale * p,
                    radius: radius,
                    color: Theme.of(context).brightness == Brightness.dark
                        ? widget.cornerColorDark
                        : widget.cornerColorLight,
                  ),
                ),
              ),
          ],
        );
      },
      child: widget.child,
    );
  }
}

class _Corners extends CustomPainter {
  const _Corners({
    required this.scale,
    required this.radius,
    required this.color,
  });

  final double scale;
  final double radius;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final page = Rect.fromCenter(
      center: size.center(Offset.zero),
      width: size.width * scale,
      height: size.height * scale,
    );
    final path = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect((Offset.zero & size).inflate(1))
      ..addRRect(
        RRect.fromRectAndRadius(
          page.deflate(0.5),
          Radius.circular(radius * scale),
        ),
      );
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..isAntiAlias = true,
    );
  }

  @override
  bool shouldRepaint(_Corners old) =>
      old.scale != scale || old.radius != radius || old.color != color;
}

class _SoftCopy extends CustomPainter {
  const _SoftCopy(this.image, this.amount);

  final ui.Image image;
  final double amount;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      Offset.zero & size,
      Paint()
        ..filterQuality = FilterQuality.medium
        ..color = Color.fromRGBO(0, 0, 0, amount.clamp(0.0, 1.0)),
    );
  }

  @override
  bool shouldRepaint(_SoftCopy old) =>
      old.image != image || old.amount != amount;
}
