import 'package:flutter/physics.dart';

/// Shared spring motion constants for IronLog, incorporating Neon Motion UI's
/// asymmetric press-down/release physics and silky segmented-pill curves.
abstract final class IronSprings {
  /// Critically damped spring (ratio 1.0, ~0.35s response) for route pushes,
  /// panel expansions, and layout transitions without overshoot.
  static final SpringDescription standard = SpringDescription.withDampingRatio(
    mass: 1.0,
    stiffness: 320.0,
    ratio: 1.0,
  );

  /// Lightly under-damped spring (ratio 0.8, ~0.32s response) for general
  /// interactive transitions.
  static final SpringDescription interactive =
      SpringDescription.withDampingRatio(
        mass: 1.0,
        stiffness: 385.0,
        ratio: 0.8,
      );

  /// Asymmetric finger-down compression (`stiffness 1500, ratio 0.92`) —
  /// instant, crisp, zero wobble.
  static final SpringDescription pressDown = SpringDescription.withDampingRatio(
    mass: 1.0,
    stiffness: 1500.0,
    ratio: 0.92,
  );

  /// Asymmetric release rebound (`stiffness 440, ratio 0.46`) — tactile
  /// overshoot with a single clean settle.
  static final SpringDescription pressUp = SpringDescription.withDampingRatio(
    mass: 1.0,
    stiffness: 440.0,
    ratio: 0.46,
  );

  /// Smooth concentric pill glide across segmented options (`220 / 0.78`).
  static final SpringDescription selectorGlide =
      SpringDescription.withDampingRatio(
        mass: 1.0,
        stiffness: 220.0,
        ratio: 0.78,
      );

  /// Bouncy modal/dialog pop-in (`190 / 0.42`, scale `0.90 -> 1.0`).
  static final SpringDescription dialogEnter =
      SpringDescription.withDampingRatio(
        mass: 1.0,
        stiffness: 190.0,
        ratio: 0.42,
      );

  /// Cascading panel item entrance (`260 / 0.55`).
  static final SpringDescription staggerEnter =
      SpringDescription.withDampingRatio(
        mass: 1.0,
        stiffness: 260.0,
        ratio: 0.55,
      );

  /// Reduced-motion fallback duration when `MediaQuery.disableAnimations`
  /// is active.
  static const Duration reducedMotionDuration = Duration(milliseconds: 150);
}
