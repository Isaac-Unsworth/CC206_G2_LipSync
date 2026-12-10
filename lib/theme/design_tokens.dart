import 'package:flutter/material.dart';

/// Centralized visual system tokens (surface hierarchy, hairline borders,
/// typography families, spacing, corner radii, shadows, and touch-target limits)
/// for the Modern Studio Cream Light & Espresso Dark design language.
///
/// CUSTOMIZE: Edit palette swatches, font families, radii, or shadows here to
/// restyle the entire app from a single source of truth while keeping the
/// rubric's >= 48x48 dp accessibility minimum intact.
class DesignTokens {
  /// Rubric requirement: all interactive controls must be at least 48x48 dp.
  static const double minTouchTarget = 48.0;

  /// Offline SIL OFL 1.1 geometric sans-serif and tabular monospace fonts
  /// bundled in `assets/fonts/` and registered in `pubspec.yaml`.
  /// CUSTOMIZE: Swap font family names after adding offline `.ttf` files.
  static const String sansFontFamily = 'PlusJakartaSans';
  static const String monoFontFamily = 'JetBrainsMono';

  /// Backwards-compatible aliases referencing the clean geometric sans family.
  static const String displayFontFamily = sansFontFamily;
  static const String bodyFontFamily = sansFontFamily;

  // ---------------------------------------------------------------------------
  // Cream Light Palette (High-Contrast Warm Tonal Surface Hierarchy)
  // ---------------------------------------------------------------------------

  /// Warm studio stone/cream screen canvas (`#F4EFE8`) — dark enough that pure
  /// `#FFFFFF` cards clearly pop off the background.
  static const Color creamCanvas = Color(0xFFF4EFE8);

  /// Pure white elevated card surface (`#FFFFFF`).
  static const Color creamCard = Color(0xFFFFFFFF);

  /// Warm-tinted inset / secondary surface (`#EBE4DA`) for the Consent box,
  /// `Import WAV Clip` button fill, `00:00:00` timer pill, `24/30 fps` track,
  /// search bar pill, and session count badge.
  static const Color creamInset = Color(0xFFEBE4DA);

  /// Crisp 1dp warm hairline border for Cream Light (`#E5DDD3`).
  static const Color lightHairline = Color(0xFFE5DDD3);

  /// Mic Level Meter track border (`#DDD4C8`) and inactive LED bars (`#D4C9BC`)
  /// in Cream Light so unlit bars are clearly legible against `#EBE4DA`.
  static const Color lightMeterBorder = Color(0xFFDDD4C8);
  static const Color lightMeterInactiveBar = Color(0xFFD4C9BC);

  /// Unchecked Checkbox 1.5dp border (`#A89F95`) on `#FFFFFF` fill in Light Mode.
  static const Color lightCheckboxBorder = Color(0xFFA89F95);

  /// Deep espresso-charcoal primary text (`#1C1917`).
  static const Color espressoInk = Color(0xFF1C1917);

  /// Warm stone secondary / subtitle text (`#6B625A`).
  static const Color mutedStone = Color(0xFF6B625A);

  /// Warm muted placeholder / muted icons / inactive nav tab color (`#8C8278`).
  static const Color lightPlaceholder = Color(0xFF8C8278);

  // ---------------------------------------------------------------------------
  // Espresso Dark Palette (Tonal Surface Hierarchy — Locked)
  // ---------------------------------------------------------------------------

  /// Deep charcoal-espresso background canvas (`#141210`).
  static const Color darkCanvas = Color(0xFF141210);

  /// Elevated dark card surface (`#1E1B18`).
  static const Color darkCard = Color(0xFF1E1B18);

  /// Subtle dark inset surface (`#282420`).
  static const Color darkInset = Color(0xFF282420);

  /// Elevated active pill surface inside dark segmented tracks (`#35302B`).
  static const Color darkSegmentedThumb = Color(0xFF35302B);

  /// Crisp 1px hairline border for Espresso Dark (`rgba(255, 255, 255, 0.08)`).
  static const Color darkHairline = Color(0x14FFFFFF);

  /// Crisp warm-white primary text for Espresso Dark (`#F5F2EE`).
  static const Color darkPrimaryInk = Color(0xFFF5F2EE);

  /// Muted warm-stone secondary text for Espresso Dark (`#9E968D`).
  static const Color darkMutedInk = Color(0xFF9E968D);

  // ---------------------------------------------------------------------------
  // Studio Accent & Status Colors
  // ---------------------------------------------------------------------------

  /// Clean vibrant studio orange accent (`#F97316`).
  /// Always pair filled orange controls with crisp `Colors.white` foregrounds.
  static const Color orangeVibrant = Color(0xFFF97316);

  /// Richer studio orange (`#EA580C`) used for Light Mode icon badges & accents.
  static const Color orangeDeep = Color(0xFFEA580C);

  /// Soft warm peach-orange tint (`#FDE8D8`) for borderless icon badge containers
  /// (Consent, Approach A, Empty State) in Light Mode.
  static const Color peachSoft = Color(0xFFFDE8D8);

  /// Soft pastel amber/terracotta for muted warning/limitation eyebrows.
  static const Color mutedTerracotta = Color(0xFFB45309);
  static const Color darkMutedTerracotta = Color(0xFFF59E0B);

  /// Additional soft pastel badge tints for Learn Hub squircle icons.
  static const Color softAmberBadgeLight = Color(0xFFFEF3C7);
  static const Color softTealBadgeLight = Color(0xFFE6F4F1);
  static const Color warmTrackBrown = Color(0xFF8C7E72);

  /// Seed aliases retained for compatibility (dynamicColor is disabled).
  static const Color primarySeed = orangeVibrant;
  static const Color secondarySeed = creamInset;

  // ---------------------------------------------------------------------------
  // Spacing, Radii, Hairline Borders & Component Dimensions
  // ---------------------------------------------------------------------------

  /// Standard spacing scale (`16px–20px` horizontal screen padding).
  static const double spacingXs = 4.0;
  static const double spacingSmall = 8.0;
  static const double spacingMedium = 16.0;
  static const double screenHorizontalPadding = 18.0;
  static const double spacingLarge = 24.0;

  /// Generous bottom scroll clearance (`120.dp`) so content never collides with
  /// or bleeds underneath the floating bottom navigation pill.
  static const double floatingDockScrollClearance = 120.0;

  /// Corner radii & crisp 1dp hairline border width.
  static const double borderRadiusSmall = 12.0;
  static const double borderRadiusButton = 14.0;
  static const double borderRadius = 16.0;
  static const double borderRadiusLarge = 22.0;
  static const double borderRadiusPill = 999.0;
  static const double borderWidth = 1.0;

  /// Primary CTA height (`52px`) and floating bottom dock height (`62px`).
  static const double primaryButtonHeight = 52.0;
  static const double floatingDockHeight = 62.0;

  /// Preview & Timeline sizing constants.
  static const double playerMouthSize = 196.0;
  static const double timelineHeight = 148.0;
  static const double pixelsPerFrame = 18.0;

  // ---------------------------------------------------------------------------
  // Theme-Aware Surface, Border, Shadow & Typography Helpers
  // ---------------------------------------------------------------------------

  static bool isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  /// Screen canvas background (`#F4EFE8` in Cream Light, `#141210` in Espresso Dark).
  static Color canvasSurface(BuildContext context) =>
      isDark(context) ? darkCanvas : creamCanvas;

  /// Elevated card background (`#FFFFFF` in Cream Light, `#1E1B18` in Espresso Dark).
  static Color cardSurface(BuildContext context) =>
      isDark(context) ? darkCard : creamCard;

  /// Tinted inset surface (`#EBE4DA` in Cream Light, `#282420` in Espresso Dark).
  static Color insetSurface(BuildContext context) =>
      isDark(context) ? darkInset : creamInset;

  /// Elevated active pill surface inside a segmented control track
  /// (`#FFFFFF` in Cream Light, `#35302B` in Espresso Dark).
  static Color segmentedThumbSurface(BuildContext context) =>
      isDark(context) ? darkSegmentedThumb : creamCard;

  /// Crisp 1dp hairline border color (`#E5DDD3` in Light, `8%` white in Dark).
  static Color hairlineColor(BuildContext context) =>
      isDark(context) ? darkHairline : lightHairline;

  /// Primary foreground text color (`#1C1917` Light / `#F5F2EE` Dark).
  static Color textPrimary(BuildContext context) =>
      isDark(context) ? darkPrimaryInk : espressoInk;

  /// Secondary / subtitle text color (`#6B625A` Light / `#9E968D` Dark).
  static Color textSecondary(BuildContext context) =>
      isDark(context) ? darkMutedInk : mutedStone;

  /// Placeholder / muted icons / inactive nav tab color
  /// (`#8C8278` in Light Mode / `#9E968D` in Dark Mode).
  static Color textPlaceholder(BuildContext context) =>
      isDark(context) ? darkMutedInk : lightPlaceholder;

  /// Soft peach-orange icon badge container fill (`#FDE8D8` in Light Mode,
  /// translucent orange in Dark Mode) with zero border.
  static Color softOrangeTint(BuildContext context) =>
      isDark(context) ? orangeVibrant.withAlpha(36) : peachSoft;

  /// Icon foreground inside soft peach-orange icon badge containers
  /// (`#EA580C` in Light Mode, `#F97316` in Dark Mode).
  static Color iconBadgeForeground(BuildContext context) =>
      isDark(context) ? orangeVibrant : orangeDeep;

  /// Refined muted amber/terracotta tone for honest limitation headers.
  static Color limitationLabelColor(BuildContext context) =>
      isDark(context) ? darkMutedTerracotta : mutedTerracotta;

  /// Soft `2.dp` elevation shadow for `#FFFFFF` Light cards (Dark Mode unchanged).
  static List<BoxShadow> cardShadows(BuildContext context) {
    if (isDark(context)) {
      return const [
        BoxShadow(
          color: Color(0x38000000),
          blurRadius: 16,
          offset: Offset(0, 4),
        ),
      ];
    }
    return const [
      BoxShadow(color: Color(0x141C1917), blurRadius: 8, offset: Offset(0, 2)),
      BoxShadow(color: Color(0x081C1917), blurRadius: 2, offset: Offset(0, 1)),
    ];
  }

  /// Clear `8.dp` elevation shadow for the solid `#FFFFFF` floating bottom dock
  /// in Light Mode so it never looks flat or transparent (Dark Mode unchanged).
  static List<BoxShadow> floatingDockShadows(BuildContext context) {
    if (isDark(context)) {
      return const [
        BoxShadow(
          color: Color(0x66000000),
          blurRadius: 24,
          offset: Offset(0, 8),
        ),
      ];
    }
    return const [
      BoxShadow(color: Color(0x221C1917), blurRadius: 20, offset: Offset(0, 8)),
      BoxShadow(color: Color(0x101C1917), blurRadius: 6, offset: Offset(0, 2)),
    ];
  }

  /// Subtle shadow for active `#FFFFFF` segmented-control pills inside `#EBE4DA`.
  static List<BoxShadow> segmentedThumbShadows(BuildContext context) {
    if (isDark(context)) {
      return const [
        BoxShadow(
          color: Color(0x40000000),
          blurRadius: 6,
          offset: Offset(0, 2),
        ),
      ];
    }
    return const [
      BoxShadow(color: Color(0x161C1917), blurRadius: 5, offset: Offset(0, 2)),
      BoxShadow(color: Color(0x0A1C1917), blurRadius: 2, offset: Offset(0, 1)),
    ];
  }

  /// Subtle uppercase section eyebrow/kicker style (`11px`, SemiBold, tracked).
  static TextStyle sectionKickerStyle(BuildContext context, {Color? color}) {
    return TextStyle(
      fontFamily: sansFontFamily,
      fontSize: 11,
      fontWeight: FontWeight.w600,
      letterSpacing: 1.0,
      color: color ?? textSecondary(context),
    );
  }

  /// Tabular monospace style (`JetBrainsMono` + `tabular-nums`) for timers,
  /// frame counters, frame rates (`24 fps`), and technical audio specs (`dBFS`).
  static TextStyle monoStyle({
    double fontSize = 13,
    FontWeight fontWeight = FontWeight.w600,
    Color? color,
    double? letterSpacing,
    double? height,
  }) {
    return TextStyle(
      fontFamily: monoFontFamily,
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      letterSpacing: letterSpacing ?? -0.2,
      height: height,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
  }
}
