// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import '../glass/glass_recede.dart';
import 'iron_springs.dart';

/// Page route driven by [IronSprings.standard], gracefully degrading to a
/// cross-fade when `MediaQuery.disableAnimations` is active.
class SpringPageRoute<T> extends PageRouteBuilder<T> {
  SpringPageRoute({
    required WidgetBuilder builder,
    super.settings,
    super.fullscreenDialog,
  }) : super(
         transitionDuration: const Duration(milliseconds: 350),
         reverseTransitionDuration: const Duration(milliseconds: 300),
         pageBuilder: (context, animation, secondaryAnimation) =>
             GlassRecede(child: builder(context)),
         transitionsBuilder: _buildTransition,
       );

  static final Curve _springCurve = _SpringCurve(IronSprings.standard);

  static Widget _buildTransition(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return FadeTransition(opacity: animation, child: child);
    }

    final curved = CurvedAnimation(
      parent: animation,
      curve: _springCurve,
      reverseCurve: Curves.easeInCubic,
    );

    final slideAnimation = Tween<Offset>(
      begin: const Offset(0.05, 0.0),
      end: Offset.zero,
    ).animate(curved);

    final fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: animation,
        curve: const Interval(0.0, 0.7, curve: Curves.easeOut),
      ),
    );

    return FadeTransition(
      opacity: fadeAnimation,
      child: SlideTransition(position: slideAnimation, child: child),
    );
  }
}

class _SpringCurve extends Curve {
  _SpringCurve(SpringDescription spring)
    : _simulation = SpringSimulation(spring, 0.0, 1.0, 0.0);

  static const double _settleSeconds = 0.42;
  final SpringSimulation _simulation;

  @override
  double transformInternal(double t) {
    final end = _simulation.x(_settleSeconds);
    if (end == 0) return t;
    return (_simulation.x(t * _settleSeconds) / end).clamp(0.0, 1.0);
  }
}
