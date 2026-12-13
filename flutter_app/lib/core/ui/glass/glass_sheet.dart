import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import 'glass_recede.dart';
import 'iron_glass_surface.dart';

mixin _GlassCount<T> on ModalRoute<T> {
  static final Set<_GlassCount<dynamic>> _live = <_GlassCount<dynamic>>{};

  static void _recede() {
    var peak = 0.0;
    for (final route in _live) {
      final value = route.animation?.value ?? 0.0;
      if (value > peak) peak = value;
    }
    sheetRecede.value = Curves.easeOutCubic.transform(peak.clamp(0.0, 1.0));
  }

  @override
  void install() {
    super.install();
    _live.add(this);
    animation?.addListener(_recede);
  }

  @override
  void dispose() {
    animation?.removeListener(_recede);
    _live.remove(this);
    _recede();
    super.dispose();
  }
}

class _GlassSheetRoute<T> extends ModalBottomSheetRoute<T> with _GlassCount<T> {
  _GlassSheetRoute({
    required super.builder,
    required super.isScrollControlled,
    super.backgroundColor,
    super.modalBarrierColor,
    super.isDismissible,
    super.enableDrag,
    super.useSafeArea,
    super.capturedThemes,
    super.barrierLabel,
    this.disableMotion = false,
  });

  final bool disableMotion;

  @override
  bool canTransitionTo(TransitionRoute<dynamic> nextRoute) =>
      nextRoute is _GlassSheetRoute;

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (disableMotion) return child;
    final under = CurvedAnimation(
      parent: secondaryAnimation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    return AnimatedBuilder(
      animation: under,
      child: child,
      builder: (_, inner) {
        final v = under.value;
        return IgnorePointer(
          ignoring: v > 0.5,
          child: Opacity(
            opacity: (1 - v).clamp(0.0, 1.0),
            child: Transform.translate(
              offset: Offset(0, 36 * v),
              child: inner,
            ),
          ),
        );
      },
    );
  }
}

class _KeyboardLift extends StatelessWidget {
  const _KeyboardLift({required this.child, this.capRatio});

  final Widget child;
  final double? capRatio;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final bottomInset = media.viewInsets.bottom;
    final statusBar = MediaQuery.paddingOf(context).top;

    return LayoutBuilder(
      builder: (context, constraints) {
        final available = math.max(
          0.0,
          constraints.maxHeight - bottomInset - statusBar - 8,
        );
        final ratio = capRatio;
        final maxHeight = ratio == null
            ? available
            : math.min(constraints.maxHeight * ratio, available);

        return Padding(
          padding: EdgeInsets.only(bottom: bottomInset),
          child: MediaQuery(
            data: media.copyWith(
              viewInsets: media.viewInsets.copyWith(bottom: 0),
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: maxHeight),
              child: child,
            ),
          ),
        );
      },
    );
  }
}

class _PullToClose extends StatefulWidget {
  const _PullToClose({required this.child});

  final Widget child;

  @override
  State<_PullToClose> createState() => _PullToCloseState();
}

class _PullToCloseState extends State<_PullToClose> {
  static const double _limit = 72.0;
  double _pull = 0.0;
  bool _closing = false;

  void _setPull(double value) {
    if (value == _pull || _closing) return;
    setState(() => _pull = value);
  }

  void _close() {
    if (_closing) return;
    _closing = true;
    Navigator.of(context).maybePop();
  }

  bool _onScroll(ScrollNotification notification) {
    if (notification.metrics.axis != Axis.vertical) return false;
    if (notification is OverscrollNotification &&
        notification.dragDetails != null &&
        notification.overscroll < 0 &&
        notification.metrics.extentBefore == 0) {
      final next = _pull - notification.overscroll;
      if (next > _limit) {
        _close();
      } else {
        _setPull(next);
      }
    } else if (notification is ScrollUpdateNotification &&
        notification.dragDetails != null) {
      if (notification.metrics.pixels < -_limit) {
        _close();
      } else if ((notification.scrollDelta ?? 0) > 0) {
        _setPull(0);
      }
    } else if (notification is ScrollEndNotification) {
      _setPull(0);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return NotificationListener<ScrollNotification>(
      onNotification: _onScroll,
      child: Transform.translate(
        offset: Offset(0, _pull * 0.5),
        child: widget.child,
      ),
    );
  }
}

/// Presents a modal bottom sheet hosted inside a floating
/// [IronGlassSurface], driving background [GlassRecede], pull-down-to-close
/// from scroll top, keyboard lift, and stacked-sheet recession.
Future<T?> showIronGlassSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = true,
}) {
  final nav = Navigator.of(context);
  final disableMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  return nav.push<T>(
    _GlassSheetRoute<T>(
      isScrollControlled: isScrollControlled,
      backgroundColor: Colors.transparent,
      modalBarrierColor: Colors.black.withValues(alpha: 0.36),
      capturedThemes: InheritedTheme.capture(from: context, to: nav.context),
      barrierLabel: MaterialLocalizations.of(context).scrimLabel,
      disableMotion: disableMotion,
      builder: (sheetContext) {
        final colors = AppColors.of(sheetContext);

        return _PullToClose(
          child: _KeyboardLift(
            capRatio: isScrollControlled ? null : 9 / 16,
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                child: IronGlassSurface(
                  tier: IronGlassTier.floating,
                  borderRadius: BorderRadius.circular(28),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SizedBox(height: 10),
                      Container(
                        width: 36,
                        height: 4,
                        decoration: BoxDecoration(
                          color: colors.textSecondary.withValues(alpha: 0.35),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Flexible(child: builder(sheetContext)),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    ),
  );
}
