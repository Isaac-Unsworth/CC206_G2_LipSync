import 'package:flutter/material.dart';

/// Single source of truth for the Standard Preston Blair 9-shape viseme chart
/// and Approach A (Amplitude-based) threshold/smoothing defaults.
///
/// CUSTOMIZE: Edit labels, descriptions, example words, timeline colors, asset
/// paths, or amplitude thresholds here so every screen updates consistently.
class VisemeCatalog {
  /// Supported animation frame rates selectable during analysis and preview.
  static const List<int> supportedFps = [24, 30];

  /// Approach A loudness normalization floor in dBFS.
  /// CUSTOMIZE: Raise (e.g. -45.0) in noisy rooms or lower (-55.0) for quiet mics.
  static const double minDbFloor = -50.0;

  /// Normalized openness thresholds (0.0 = silence, 1.0 = 0 dBFS peak).
  /// CUSTOMIZE: Adjust cutoffs to make the mouth open more or less easily.
  static const double restThreshold = 0.15;
  static const double mediumOpenThreshold = 0.40;
  static const double wideOpenThreshold = 0.70;

  /// Approach A smoothing & timing defaults.
  /// CUSTOMIZE: Keep defaultHoldFrames >= 2 to prevent single-frame flapping,
  /// and defaultAnticipationFrames at 1 or 2 so shapes lead the sound slightly.
  static const int defaultHoldFrames = 2;
  static const int defaultAnticipationFrames = 1;
  static const double defaultSampleWindowMs = 33.33;

  /// Professional analysis method identifiers and honest limitation disclosures
  /// shown in-app (Studio / Player / Settings) and documented in README.md.
  /// CUSTOMIZE: Edit display terminology here to update headers and exports.
  static const String approachLabel = 'Acoustic Envelope Analysis';
  static const String approachShortLabel = 'Acoustic Envelope';
  static const String approachClassificationNote =
      'Classification: Approach A — local dBFS amplitude-to-openness mapping.';
  static const List<String> approachLimitations = [
    'Cannot distinguish vowels with similar loudness (e.g., O vs. E or U).',
    'Cannot detect consonant articulators or lip closures (M/B/P, F/V, L, W/Q).',
    'Background room noise is treated as loudness and can open the mouth.',
  ];

  /// All 9 Preston Blair mouth shapes backed by the group's original drawings
  /// copied from `Mouth Original ARt/` into `assets/visemes/default/`.
  ///
  /// CUSTOMIZE: Each shape uses a distinct color from the 9-shade Warm Retro
  /// Studio palette so the Curved Smile Timeline beads, Mouth Chart, and Dope
  /// Sheet keep consistent 1-color-per-viseme identification.
  static const List<VisemeShape> shapes = [
    VisemeShape(
      id: 'rest',
      label: 'Rest / etc.',
      description: 'Neutral, relaxed, or slightly parted mouth used during silence and soft transitional consonants.',
      exampleWords: 'Silence, breathing pauses',
      assetPath: 'assets/visemes/default/rest.png',
      timelineColor: Color(0xFFD9A679), // Warm Sand
    ),
    VisemeShape(
      id: 'wide_ai',
      label: 'A/I',
      description: 'Jaw dropped wide open for loud, open vowel peaks.',
      exampleWords: 'c(a)t, f(a)ther, b(i)te',
      assetPath: 'assets/visemes/default/wide_ai.png',
      timelineColor: Color(0xFFF97316), // Studio Orange
    ),
    VisemeShape(
      id: 'e',
      label: 'E',
      description: 'Corners of the mouth stretched wider horizontally with medium vertical opening.',
      exampleWords: 's(ee), b(e)d, h(ea)t',
      assetPath: 'assets/visemes/default/e.png',
      timelineColor: Color(0xFFFDB377), // Soft Apricot Peach
    ),
    VisemeShape(
      id: 'o',
      label: 'O',
      description: 'Rounded open oval mouth shape for mid-to-loud back vowels.',
      exampleWords: 'b(oa)t, (o)pen, g(o)',
      assetPath: 'assets/visemes/default/o.png',
      timelineColor: Color(0xFFD94E28), // Rich Terracotta
    ),
    VisemeShape(
      id: 'u',
      label: 'U',
      description: 'Small rounded opening with lips pushed forward.',
      exampleWords: 'b(oo)t, y(ou), t(oo)',
      assetPath: 'assets/visemes/default/u.png',
      timelineColor: Color(0xFFA63D40), // Warm Mulberry
    ),
    VisemeShape(
      id: 'closed_mbp',
      label: 'M/B/P',
      description: 'Both lips pressed completely together. Never skip this closure in speech!',
      exampleWords: '(m)an, (b)at, (p)op',
      assetPath: 'assets/visemes/default/closed_mbp.png',
      timelineColor: Color(0xFF7A8B3B), // Olive Sage
    ),
    VisemeShape(
      id: 'fv',
      label: 'F/V',
      description: 'Lower lip tucked gently beneath the upper front teeth.',
      exampleWords: '(f)ire, (v)oice, la(f)f',
      assetPath: 'assets/visemes/default/fv.png',
      timelineColor: Color(0xFF3E7C78), // Clay Teal
    ),
    VisemeShape(
      id: 'l',
      label: 'L',
      description:
          'Mouth open while the tongue tip lifts behind the upper front teeth.',
      exampleWords: '(l)ight, (l)ip, be(ll)',
      assetPath: 'assets/visemes/default/l.png',
      timelineColor: Color(0xFFF2A922), // Honey Amber
    ),
    VisemeShape(
      id: 'wq',
      label: 'W/Q',
      description: 'Tightly puckered, narrow circular opening—smaller than U.',
      exampleWords: '(w)et, (q)ueen, (wh)at',
      assetPath: 'assets/visemes/default/wq.png',
      timelineColor: Color(0xFF7B3E57), // Cinnamon Plum
    ),
  ];

  /// Looks up a viseme definition by its stable ID, falling back to `rest`.
  static VisemeShape getShape(String id) {
    return shapes.firstWhere(
      (shape) => shape.id == id,
      orElse: () => shapes.first,
    );
  }

  /// Normalizes a raw dBFS value (e.g. -60..0) into a 0.0..1.0 loudness level.
  static double normalizeDb(double db) {
    final span = -minDbFloor;
    if (span <= 0) return 0.0;
    return ((db - minDbFloor) / span).clamp(0.0, 1.0);
  }

  /// Maps a 0.0..1.0 normalized loudness level to an Approach A openness shape.
  static String mapLevelToVisemeId(double normalizedLevel) {
    if (normalizedLevel >= wideOpenThreshold) {
      return 'wide_ai';
    }
    if (normalizedLevel >= mediumOpenThreshold) {
      return 'o';
    }
    if (normalizedLevel >= restThreshold) {
      return 'e';
    }
    return 'rest';
  }
}

/// Immutable metadata for one Preston Blair viseme entry.
class VisemeShape {
  final String id;
  final String label;
  final String description;
  final String exampleWords;
  final String assetPath;
  final Color timelineColor;

  const VisemeShape({
    required this.id,
    required this.label,
    required this.description,
    required this.exampleWords,
    required this.assetPath,
    required this.timelineColor,
  });
}
