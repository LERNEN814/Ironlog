// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'body_art.dart';
import 'body_svg.dart';
import 'heat_levels.dart';
import 'heat_palette.dart';
import 'kit_colors_bridge.dart';
import 'svg_path.dart';

/// Fixed width of the unified GymMane anatomical canvas (`bodyViewW`).
const double kBodyW = bodyViewW;

/// Fixed height of the unified GymMane anatomical canvas (`bodyViewH`).
const double kBodyH = bodyViewH;

/// Aspect ratio (`height / width`) of the unified anatomical canvas.
const double kBodyAspect = bodyViewH / bodyViewW;

/// Default anatomical art instance when none is supplied explicitly.
BodyArt currentBody = maleBody;

/// Hit-tests [p] in `535x462` coordinate space against [art]'s hit regions
/// (falling back to fill paths), ensuring 1:1 geometric agreement with paint.
String? muscleAt(Offset p, {BodyArt? art}) {
  final target = art ?? currentBody;
  for (final id in target.fills.keys) {
    final hits = target.hits[id];
    final probes = (hits != null && hits.isNotEmpty)
        ? hits
        : target.fills[id]!;
    for (final d in probes) {
      if (svgPath(d).contains(p)) return id;
    }
  }
  return null;
}

/// Paints the body silhouette contours for [art].
void paintBodyBase(Canvas canvas, BodyArt art, Color main, Color lite) {
  final paint = Paint()..isAntiAlias = true;
  final cut = art.head.isNotEmpty;
  if (cut) {
    canvas.save();
    canvas.clipRect(
      Rect.fromLTRB(-bodyViewW, art.headCut, bodyViewW * 2, bodyViewH * 2),
    );
  }
  for (final d in art.base) {
    canvas.drawPath(svgPath(d), paint..color = main);
  }
  for (final d in art.lite) {
    canvas.drawPath(svgPath(d), paint..color = lite);
  }
  if (cut) {
    canvas.restore();
    for (final d in art.head) {
      canvas.drawPath(svgPath(d), paint..color = lite);
    }
  }
}

final Map<String, Path> _muscleClips = <String, Path>{};

/// Clips drawn muscles cleanly outside female hair/head contours when present.
void clipMuscles(Canvas canvas, BodyArt art) {
  if (art.headInner.isEmpty) return;
  canvas.clipPath(
    _muscleClips.putIfAbsent(art.id, () {
      final p = Path()
        ..addRect(
          Rect.fromLTRB(-bodyViewW, art.headCut, bodyViewW * 2, bodyViewH * 2),
        );
      for (final d in art.headInner) {
        p.addPath(svgPath(d), Offset.zero);
      }
      return p;
    }),
  );
}

/// Unified single-painter anatomical renderer drawing base silhouette, per-muscle
/// heat or selection fills, and selection outline inside one scaled transform.
class BodyPainter extends CustomPainter {
  BodyPainter({
    required this.gc,
    required this.color,
    required this.token,
    this.outline,
    this.crop,
    this.quiet = false,
    BodyArt? art,
  }) : art = art ?? currentBody;

  final BodyArt art;
  final bool quiet;
  final HeatmapKitColors gc;
  final Color Function(String id) color;
  final String token;
  final String? outline;
  final Rect? crop;

  @override
  void paint(Canvas canvas, Size size) {
    final view = crop ?? const Rect.fromLTWH(0, 0, bodyViewW, bodyViewH);
    canvas.clipRect(Offset.zero & size);
    canvas.scale(size.width / view.width, size.height / view.height);
    canvas.translate(-view.left, -view.top);

    final bodyMain = quiet
        ? Color.lerp(gc.bgRaised2, gc.textTertiary, 0.1)!
        : gc.bgRaised2;
    final bodyLite = Color.lerp(
      gc.bgRaised2,
      gc.textTertiary,
      quiet ? 0.22 : 0.14,
    )!;

    final fillPaint = Paint()
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    paintBodyBase(canvas, art, bodyMain, bodyLite);
    canvas.save();
    clipMuscles(canvas, art);
    for (final entry in art.fills.entries) {
      fillPaint.color = color(entry.key);
      for (final d in entry.value) {
        canvas.drawPath(svgPath(d), fillPaint);
      }
    }

    final id = outline;
    if (id != null) {
      final stroke = Paint()
        ..color = gc.text
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..isAntiAlias = true;
      for (final d in art.fills[id] ?? const <String>[]) {
        canvas.drawPath(svgPath(d), stroke);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(BodyPainter old) =>
      old.gc != gc ||
      old.token != token ||
      old.outline != outline ||
      old.crop != crop ||
      old.quiet != quiet ||
      old.art.id != art.id;
}

final Map<String, Rect> _zoneViews = <String, Rect>{};

/// Computes whether [muscles] belong to front, back, or both halves of [art],
/// returning the cropped `Rect` to keep detail sheet previews clean and focused.
Rect bodyViewFor(List<String> muscles, {BodyArt? art}) {
  final target = art ?? currentBody;
  return _zoneViews.putIfAbsent('${target.id}:${muscles.join(',')}', () {
    const half = bodyViewW / 2;
    var front = false;
    var back = false;
    for (final id in muscles) {
      for (final d in target.fills[id] ?? const <String>[]) {
        if (svgPath(d).getBounds().center.dx < half) {
          front = true;
        } else {
          back = true;
        }
      }
    }
    if (front == back) return const Rect.fromLTWH(0, 0, bodyViewW, bodyViewH);
    return Rect.fromLTWH(front ? 0 : half, 0, half, bodyViewH);
  });
}

/// Auto-cropped muscle focus preview for exercise detail sheets, highlighting
/// [primaryMuscles] brightly and [secondaryMuscles] softly using the unified
/// [BodyArt] geometry.
class BodyZoneArt extends StatelessWidget {
  const BodyZoneArt({
    super.key,
    required this.muscles,
    this.secondaryMuscles = const <String>[],
    required this.height,
    this.color,
    this.tone,
    this.art,
  });

  final List<String> muscles;
  final List<String> secondaryMuscles;
  final double height;
  final Color? color;
  final String? tone;
  final BodyArt? art;

  @override
  Widget build(BuildContext context) {
    final gc = HeatmapKitColors.of(context);
    final bodyArt = art ?? currentBody;
    final all = <String>{...muscles, ...secondaryMuscles}.toList();
    final view = bodyViewFor(all, art: bodyArt);
    final idle = idleMuscle(gc);
    final ramp = heatRamp(gc, tone);
    final primaryColor = color ?? ramp[heatLevels - 1];
    final secondaryColor = ramp[1];

    return CustomPaint(
      size: Size(height * view.width / view.height, height),
      painter: BodyPainter(
        gc: gc,
        art: bodyArt,
        token:
            'z:${bodyArt.id}:${muscles.join(',')}:${secondaryMuscles.join(',')}:$primaryColor:$secondaryColor:${tone ?? heatTone}',
        crop: view,
        color: (id) {
          if (muscles.contains(id)) return primaryColor;
          if (secondaryMuscles.contains(id)) return secondaryColor;
          return idle;
        },
      ),
    );
  }
}

/// Interactive single/multi-muscle selector using GymMane's unified geometry.
class BodyMap extends StatelessWidget {
  const BodyMap({
    super.key,
    required this.selected,
    required this.onToggle,
    this.tone,
    this.art,
  });

  final Set<String> selected;
  final ValueChanged<String> onToggle;
  final String? tone;
  final BodyArt? art;

  @override
  Widget build(BuildContext context) {
    final gc = HeatmapKitColors.of(context);
    final idle = idleMuscle(gc);
    final ramp = heatRamp(gc, tone);
    final activeColor = ramp[heatLevels - 1];
    final bodyArt = art ?? currentBody;

    return _UnifiedBodyCanvas(
      onTap: onToggle,
      painter: BodyPainter(
        gc: gc,
        art: bodyArt,
        token:
            'pick:${bodyArt.id}:${(selected.toList()..sort()).join(',')}:${tone ?? heatTone}',
        outline: selected.length == 1 ? selected.first : null,
        color: (id) => selected.contains(id) ? activeColor : idle,
      ),
    );
  }
}

/// Interactive muscle load heatmap using GymMane's unified geometry.
class BodyHeatMap extends StatelessWidget {
  const BodyHeatMap({
    super.key,
    required this.intensity,
    this.focus,
    this.onTap,
    this.tone,
    this.art,
  });

  final Map<String, double> intensity;
  final String? focus;
  final ValueChanged<String>? onTap;
  final String? tone;
  final BodyArt? art;

  @override
  Widget build(BuildContext context) {
    final gc = HeatmapKitColors.of(context);
    final bodyArt = art ?? currentBody;
    return _UnifiedBodyCanvas(
      onTap: onTap,
      painter: BodyPainter(
        gc: gc,
        art: bodyArt,
        token: 'heat:${bodyArt.id}:${heatToken(intensity)}:${tone ?? heatTone}',
        color: (id) => heatColor(gc, intensity[id] ?? 0, tone: tone),
        outline: focus,
      ),
    );
  }
}

/// Maps a muscle recovery fraction (`0.0` fatigued -> `1.0` fully recovered)
/// to GymMane's exact danger -> warn -> sage color ramp.
Color recoveryColor(HeatmapKitColors gc, double recovered) {
  final v = recovered.clamp(0.0, 1.0);
  final fresh = Color.lerp(idleMuscle(gc), gc.sage, 0.62)!;
  if (v < 0.5) return Color.lerp(gc.danger, gc.warn, v / 0.5)!;
  return Color.lerp(gc.warn, fresh, (v - 0.5) / 0.5)!;
}

/// Interactive muscle recovery progress heatmap using GymMane's unified geometry.
class BodyRecoveryMap extends StatelessWidget {
  const BodyRecoveryMap({
    super.key,
    required this.recovery,
    this.focus,
    this.onTap,
    this.art,
  });

  final Map<String, double> recovery;
  final String? focus;
  final ValueChanged<String>? onTap;
  final BodyArt? art;

  @override
  Widget build(BuildContext context) {
    final gc = HeatmapKitColors.of(context);
    final bodyArt = art ?? currentBody;
    return _UnifiedBodyCanvas(
      onTap: onTap,
      painter: BodyPainter(
        gc: gc,
        art: bodyArt,
        token: 'rec:${bodyArt.id}:${heatToken(recovery)}',
        color: (id) => recoveryColor(gc, recovery[id] ?? 1.0),
        outline: focus,
      ),
    );
  }
}

class _UnifiedBodyCanvas extends StatelessWidget {
  const _UnifiedBodyCanvas({required this.painter, this.onTap});

  final BodyPainter painter;
  final ValueChanged<String>? onTap;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: AspectRatio(
        aspectRatio: kBodyW / kBodyH,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final scale = width / kBodyW;
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: onTap == null || scale <= 0
                  ? null
                  : (details) {
                      final designPt = Offset(
                        details.localPosition.dx / scale,
                        details.localPosition.dy / scale,
                      );
                      final id = muscleAt(designPt, art: painter.art);
                      if (id != null) onTap!(id);
                    },
              child: RepaintBoundary(
                child: CustomPaint(
                  size: Size(width, width * kBodyAspect),
                  painter: painter,
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
