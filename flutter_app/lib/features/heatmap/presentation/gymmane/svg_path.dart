import 'dart:ui';

import 'package:path_parsing/path_parsing.dart';

/// Cached SVG path parser backed by `package:path_parsing`.
///
/// Every muscle outline/hit string in `body_svg.dart` and `body_svg_female.dart`
/// is constant immutable data, so parsing each path once keeps frame painting
/// and hit-testing allocation-free.
final Map<String, Path> _svgPathCache = <String, Path>{};

class _UiPathProxy implements PathProxy {
  _UiPathProxy(this.path);

  final Path path;

  @override
  void moveTo(double x, double y) => path.moveTo(x, y);

  @override
  void lineTo(double x, double y) => path.lineTo(x, y);

  @override
  void cubicTo(
    double x1,
    double y1,
    double x2,
    double y2,
    double x3,
    double y3,
  ) => path.cubicTo(x1, y1, x2, y2, x3, y3);

  @override
  void close() => path.close();
}

/// Parses an SVG path `d` attribute into a cached [Path].
Path svgPath(String d) => _svgPathCache.putIfAbsent(d, () {
  final path = Path();
  writeSvgPathDataToPath(d, _UiPathProxy(path));
  return path;
});

/// Drops the path cache (for tests or hot reload).
void clearSvgPathCache() => _svgPathCache.clear();

/// Number of cached paths for diagnostics and tests.
int get svgPathCacheSize => _svgPathCache.length;
