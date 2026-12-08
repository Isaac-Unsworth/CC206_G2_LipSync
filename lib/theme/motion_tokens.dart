import 'package:flutter/material.dart';

/// Decorative UI motion durations and curves (tabs, cards, dialogs).
///
/// IMPORTANT: Never apply these durations to lip-sync mouth switching during
/// playback or scrubbing—visemes must switch instantaneously on the frame.
///
/// CUSTOMIZE: Tune UI animation speeds here. When `reduceMotion` is enabled,
/// helpers return `Duration.zero` to skip decorative transitions.
class MotionTokens {
  static const Duration durationShort = Duration(milliseconds: 150);
  static const Duration durationMedium = Duration(milliseconds: 260);
  static const Curve curveStandard = Curves.easeInOutCubic;

  /// Returns zero duration when the user enables Reduced Motion in Settings.
  static Duration effectiveShort(bool reduceMotion) =>
      reduceMotion ? Duration.zero : durationShort;

  /// Returns zero duration when the user enables Reduced Motion in Settings.
  static Duration effectiveMedium(bool reduceMotion) =>
      reduceMotion ? Duration.zero : durationMedium;
}
