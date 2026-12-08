import 'package:flutter/material.dart';

/// Global visual tokens (colors, spacing, corner radii, and touch-target size).
///
/// CUSTOMIZE: Edit seed colors, spacing, or border radii here to restyle the
/// entire app while preserving the rubric's 48x48 dp accessibility minimum.
class DesignTokens {
  /// Rubric requirement: all interactive controls must be at least 48x48 dp.
  static const double minTouchTarget = 48.0;

  /// Brand seed colors for light and dark Material 3 ColorSchemes.
  /// CUSTOMIZE: Change primarySeed to give your group's build a custom accent.
  static const Color primarySeed = Color(0xFF1565C0);
  static const Color secondarySeed = Color(0xFF00897B);

  /// Standard spacing scale used across cards, paddings, and control bars.
  static const double spacingXs = 4.0;
  static const double spacingSmall = 8.0;
  static const double spacingMedium = 16.0;
  static const double spacingLarge = 24.0;

  /// Corner radii and border thickness for cards and timeline blocks.
  static const double borderRadiusSmall = 8.0;
  static const double borderRadius = 12.0;
  static const double borderRadiusLarge = 16.0;
  static const double borderWidth = 1.5;

  /// Preview & timeline sizing constants.
  static const double playerMouthSize = 210.0;
  static const double timelineHeight = 72.0;
  static const double pixelsPerFrame = 18.0;
}
