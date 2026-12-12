import 'package:flutter/physics.dart';

/// Shared spring motion constants for IronLog.
abstract final class IronSprings {
  /// Critically damped spring (ratio 1.0, ~0.35s response) for route pushes,
  /// panel expansions, and layout transitions without overshoot.
  static final SpringDescription standard = SpringDescription.withDampingRatio(
    mass: 1.0,
    stiffness: 320.0,
    ratio: 1.0,
  );

  /// Lightly under-damped spring (ratio 0.8, ~0.32s response) for direct
  /// manipulation release, press rebound, and capsule pill tracking.
  static final SpringDescription interactive =
      SpringDescription.withDampingRatio(
        mass: 1.0,
        stiffness: 385.0,
        ratio: 0.8,
      );

  /// Reduced-motion fallback duration when `MediaQuery.disableAnimations`
  /// is active.
  static const Duration reducedMotionDuration = Duration(milliseconds: 150);
}
