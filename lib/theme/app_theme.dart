import 'package:flutter/material.dart';

import 'design_tokens.dart';

/// Builds the clean, contemporary Studio **Cream Light** and **Espresso Dark**
/// Material 3 themes from [DesignTokens].
///
/// Key visual rules:
/// - Material 3 dynamic color is explicitly disabled (`dynamicColor = false`)
///   and every [ColorScheme] slot is locked to warm studio neutrals so zero
///   Material baseline purple/indigo/blue tints leak into text, icons, or surfaces.
/// - Tonal surface separation:
///   - **Cream Light**: `#F4EFE8` canvas -> `#FFFFFF` cards (`#E5DDD3` 1dp border)
///     -> `#EBE4DA` inset surfaces, `#1C1917` primary text, `#6B625A` secondary
///     text, and `#8C8278` placeholders / muted icons / inactive tabs.
///   - **Espresso Dark**: `#141210` canvas -> `#1E1B18` cards -> `#282420` insets.
/// - Crisp **white** (`#FFFFFF`) text and icons on all filled orange primary
///   controls (`onPrimary: Colors.white`).
class AppTheme {
  /// Material You / OS wallpaper dynamic colors are strictly disabled so
  /// warm studio neutrals never shift toward purple or blue on Android 12+.
  static const bool dynamicColor = false;

  /// Cream Light studio theme (`#F4EFE8` canvas, `#FFFFFF` cards, `#EBE4DA` insets).
  /// Every Material 3 surface, container, fixed, inverse, and tint slot is
  /// explicitly bound to warm neutrals to prevent default M3 purple bleed.
  static ThemeData light({bool reduceMotion = false}) {
    const baseScheme = ColorScheme.light(
      primary: DesignTokens.orangeVibrant,
      onPrimary: Colors.white,
      primaryContainer: DesignTokens.peachSoft,
      onPrimaryContainer: DesignTokens.orangeDeep,
      primaryFixed: DesignTokens.peachSoft,
      primaryFixedDim: DesignTokens.peachSoft,
      onPrimaryFixed: DesignTokens.espressoInk,
      onPrimaryFixedVariant: DesignTokens.orangeDeep,
      secondary: DesignTokens.mutedStone,
      onSecondary: Colors.white,
      secondaryContainer: DesignTokens.creamInset,
      onSecondaryContainer: DesignTokens.espressoInk,
      secondaryFixed: DesignTokens.creamInset,
      secondaryFixedDim: DesignTokens.lightHairline,
      onSecondaryFixed: DesignTokens.espressoInk,
      onSecondaryFixedVariant: DesignTokens.mutedStone,
      tertiary: DesignTokens.mutedTerracotta,
      onTertiary: Colors.white,
      tertiaryContainer: DesignTokens.peachSoft,
      onTertiaryContainer: DesignTokens.orangeDeep,
      tertiaryFixed: DesignTokens.peachSoft,
      tertiaryFixedDim: DesignTokens.peachSoft,
      onTertiaryFixed: DesignTokens.espressoInk,
      onTertiaryFixedVariant: DesignTokens.mutedTerracotta,
      error: Color(0xFFDC2626),
      onError: Colors.white,
      errorContainer: Color(0xFFFEF2F2),
      onErrorContainer: Color(0xFF991B1B),
      surface: DesignTokens.creamCard,
      onSurface: DesignTokens.espressoInk,
      surfaceDim: DesignTokens.creamInset,
      surfaceBright: DesignTokens.creamCard,
      surfaceContainerLowest: DesignTokens.creamCard,
      surfaceContainerLow: DesignTokens.creamCanvas,
      surfaceContainer: DesignTokens.creamCard,
      surfaceContainerHigh: DesignTokens.creamInset,
      surfaceContainerHighest: DesignTokens.creamInset,
      onSurfaceVariant: DesignTokens.mutedStone,
      outline: DesignTokens.lightPlaceholder,
      outlineVariant: DesignTokens.lightHairline,
      shadow: DesignTokens.espressoInk,
      scrim: DesignTokens.espressoInk,
      inverseSurface: DesignTokens.espressoInk,
      onInverseSurface: DesignTokens.creamCard,
      inversePrimary: DesignTokens.orangeVibrant,
      surfaceTint: Colors.transparent,
    );
    return _buildTheme(
      baseScheme,
      scaffoldBg: DesignTokens.creamCanvas,
      cardBg: DesignTokens.creamCard,
      insetBg: DesignTokens.creamInset,
      hairline: DesignTokens.lightHairline,
      inkColor: DesignTokens.espressoInk,
      mutedColor: DesignTokens.mutedStone,
      placeholderColor: DesignTokens.lightPlaceholder,
      reduceMotion: reduceMotion,
    );
  }

  /// Espresso Dark studio theme (`#141210` canvas, `#1E1B18` cards, `#282420` insets).
  /// Preserved untouched per studio dark-mode specification.
  static ThemeData dark({bool reduceMotion = false}) {
    const baseScheme = ColorScheme.dark(
      primary: DesignTokens.orangeVibrant,
      onPrimary: Colors.white,
      primaryContainer: Color(0xFF3B2012),
      onPrimaryContainer: Color(0xFFFFD8B8),
      secondary: DesignTokens.darkInset,
      onSecondary: DesignTokens.darkPrimaryInk,
      secondaryContainer: DesignTokens.darkInset,
      onSecondaryContainer: DesignTokens.darkPrimaryInk,
      tertiary: DesignTokens.darkMutedTerracotta,
      onTertiary: DesignTokens.espressoInk,
      surface: DesignTokens.darkCanvas,
      onSurface: DesignTokens.darkPrimaryInk,
      surfaceContainerLow: DesignTokens.darkInset,
      surfaceContainerHighest: DesignTokens.darkCard,
      onSurfaceVariant: DesignTokens.darkMutedInk,
      outline: DesignTokens.darkHairline,
      outlineVariant: DesignTokens.darkHairline,
      error: Color(0xFFF87171),
      onError: DesignTokens.darkCanvas,
      errorContainer: Color(0xFF3B1818),
      onErrorContainer: Color(0xFFFECACA),
      surfaceTint: Colors.transparent,
    );
    return _buildTheme(
      baseScheme,
      scaffoldBg: DesignTokens.darkCanvas,
      cardBg: DesignTokens.darkCard,
      insetBg: DesignTokens.darkInset,
      hairline: DesignTokens.darkHairline,
      inkColor: DesignTokens.darkPrimaryInk,
      mutedColor: DesignTokens.darkMutedInk,
      placeholderColor: DesignTokens.darkMutedInk,
      reduceMotion: reduceMotion,
    );
  }

  static ThemeData get lightTheme => light();
  static ThemeData get darkTheme => dark();

  static ThemeData _buildTheme(
    ColorScheme scheme, {
    required Color scaffoldBg,
    required Color cardBg,
    required Color insetBg,
    required Color hairline,
    required Color inkColor,
    required Color mutedColor,
    required Color placeholderColor,
    required bool reduceMotion,
  }) {
    final isDark = scheme.brightness == Brightness.dark;
    const minTarget = Size(
      DesignTokens.minTouchTarget,
      DesignTokens.minTouchTarget,
    );

    const textThemeBase = TextTheme();
    final textTheme = textThemeBase.copyWith(
      displayLarge: TextStyle(
        fontFamily: DesignTokens.sansFontFamily,
        fontSize: 48,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.6,
        color: inkColor,
      ),
      displayMedium: TextStyle(
        fontFamily: DesignTokens.sansFontFamily,
        fontSize: 38,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.5,
        color: inkColor,
      ),
      displaySmall: TextStyle(
        fontFamily: DesignTokens.sansFontFamily,
        fontSize: 32,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.4,
        color: inkColor,
      ),
      headlineLarge: TextStyle(
        fontFamily: DesignTokens.sansFontFamily,
        fontSize: 26,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.4,
        color: inkColor,
      ),
      headlineMedium: TextStyle(
        fontFamily: DesignTokens.sansFontFamily,
        fontSize: 24,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.35,
        color: inkColor,
      ),
      headlineSmall: TextStyle(
        fontFamily: DesignTokens.sansFontFamily,
        fontSize: 20,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.25,
        color: inkColor,
      ),
      titleLarge: TextStyle(
        fontFamily: DesignTokens.sansFontFamily,
        fontSize: 18,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.2,
        color: inkColor,
      ),
      titleMedium: TextStyle(
        fontFamily: DesignTokens.sansFontFamily,
        fontSize: 15.5,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.1,
        color: inkColor,
      ),
      titleSmall: TextStyle(
        fontFamily: DesignTokens.sansFontFamily,
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: inkColor,
      ),
      bodyLarge: TextStyle(
        fontFamily: DesignTokens.sansFontFamily,
        fontSize: 15,
        fontWeight: FontWeight.w400,
        height: 1.45,
        color: inkColor,
      ),
      bodyMedium: TextStyle(
        fontFamily: DesignTokens.sansFontFamily,
        fontSize: 13.5,
        fontWeight: FontWeight.w400,
        height: 1.45,
        color: inkColor,
      ),
      bodySmall: TextStyle(
        fontFamily: DesignTokens.sansFontFamily,
        fontSize: 12.5,
        fontWeight: FontWeight.w400,
        color: mutedColor,
        height: 1.4,
      ),
      labelLarge: TextStyle(
        fontFamily: DesignTokens.sansFontFamily,
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: inkColor,
      ),
      labelMedium: TextStyle(
        fontFamily: DesignTokens.sansFontFamily,
        fontSize: 12,
        fontWeight: FontWeight.w500,
        color: mutedColor,
      ),
      labelSmall: TextStyle(
        fontFamily: DesignTokens.sansFontFamily,
        fontSize: 11,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.9,
        color: mutedColor,
      ),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: scaffoldBg,
      canvasColor: scaffoldBg,
      cardColor: cardBg,
      fontFamily: DesignTokens.sansFontFamily,
      textTheme: textTheme,
      primaryTextTheme: textTheme,
      dividerColor: hairline,
      splashColor: inkColor.withAlpha(14),
      highlightColor: inkColor.withAlpha(10),
      hoverColor: inkColor.withAlpha(10),
      focusColor: DesignTokens.orangeVibrant.withAlpha(24),
      iconTheme: IconThemeData(color: inkColor, size: 22),
      primaryIconTheme: const IconThemeData(color: Colors.white, size: 22),
      materialTapTargetSize: MaterialTapTargetSize.padded,
      visualDensity: VisualDensity.standard,
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: DesignTokens.orangeVibrant,
        selectionColor: DesignTokens.orangeVibrant.withAlpha(45),
        selectionHandleColor: DesignTokens.orangeVibrant,
      ),
      listTileTheme: ListTileThemeData(
        textColor: inkColor,
        iconColor: mutedColor,
        subtitleTextStyle: textTheme.bodySmall?.copyWith(color: mutedColor),
      ),
      expansionTileTheme: ExpansionTileThemeData(
        textColor: inkColor,
        collapsedTextColor: inkColor,
        iconColor: placeholderColor,
        collapsedIconColor: placeholderColor,
        backgroundColor: Colors.transparent,
        collapsedBackgroundColor: Colors.transparent,
        shape: const Border(),
        collapsedShape: const Border(),
      ),
      appBarTheme: AppBarTheme(
        centerTitle: false,
        backgroundColor: scaffoldBg,
        foregroundColor: inkColor,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        titleTextStyle: textTheme.headlineMedium?.copyWith(color: inkColor),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: cardBg,
        margin: EdgeInsets.zero,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DesignTokens.borderRadius),
          side: BorderSide(color: hairline, width: DesignTokens.borderWidth),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: cardBg,
        surfaceTintColor: Colors.transparent,
        elevation: 8,
        shadowColor: Colors.black.withAlpha(35),
        titleTextStyle: textTheme.headlineSmall?.copyWith(color: inkColor),
        contentTextStyle: textTheme.bodyMedium?.copyWith(color: inkColor),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DesignTokens.borderRadiusLarge),
          side: BorderSide(color: hairline, width: DesignTokens.borderWidth),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: cardBg,
        surfaceTintColor: Colors.transparent,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: insetBg,
        hintStyle: TextStyle(
          fontFamily: DesignTokens.sansFontFamily,
          color: placeholderColor,
          fontSize: 14,
        ),
        labelStyle: TextStyle(
          fontFamily: DesignTokens.sansFontFamily,
          color: mutedColor,
          fontSize: 14,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(DesignTokens.borderRadiusSmall),
          borderSide: BorderSide(color: hairline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(DesignTokens.borderRadiusSmall),
          borderSide: BorderSide(color: hairline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(DesignTokens.borderRadiusSmall),
          borderSide: const BorderSide(
            color: DesignTokens.orangeVibrant,
            width: 1.5,
          ),
        ),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: DesignTokens.orangeVibrant,
        inactiveTrackColor: insetBg,
        thumbColor: DesignTokens.orangeVibrant,
        overlayColor: DesignTokens.orangeVibrant.withAlpha(32),
        trackHeight: 4.0,
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7.5),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return DesignTokens.orangeVibrant;
          }
          // In Light Mode, crisp #FFFFFF fill inside the 1.5dp #A89F95 border.
          return cardBg;
        }),
        checkColor: WidgetStateProperty.all(Colors.white),
        side: WidgetStateBorderSide.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const BorderSide(
              color: DesignTokens.orangeVibrant,
              width: 1.5,
            );
          }
          return BorderSide(
            color: isDark
                ? const Color(0x40FFFFFF)
                : DesignTokens.lightCheckboxBorder,
            width: 1.5,
          );
        }),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return Colors.white;
          }
          return mutedColor;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return DesignTokens.orangeVibrant;
          }
          return insetBg;
        }),
        trackOutlineColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return Colors.transparent;
          }
          return hairline;
        }),
        trackOutlineWidth: WidgetStateProperty.all(1.0),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          minimumSize: minTarget,
          backgroundColor: insetBg,
          foregroundColor: inkColor,
          surfaceTintColor: Colors.transparent,
          shadowColor: Colors.transparent,
          elevation: 0,
          padding: const EdgeInsets.symmetric(
            horizontal: DesignTokens.spacingLarge,
            vertical: 13,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(
              DesignTokens.borderRadiusButton,
            ),
          ),
          textStyle: const TextStyle(
            fontFamily: DesignTokens.sansFontFamily,
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: minTarget,
          backgroundColor: DesignTokens.orangeVibrant,
          foregroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          padding: const EdgeInsets.symmetric(
            horizontal: DesignTokens.spacingLarge,
            vertical: 13,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(
              DesignTokens.borderRadiusButton,
            ),
          ),
          textStyle: const TextStyle(
            fontFamily: DesignTokens.sansFontFamily,
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: minTarget,
          foregroundColor: inkColor,
          backgroundColor: cardBg,
          surfaceTintColor: Colors.transparent,
          side: BorderSide(color: hairline, width: DesignTokens.borderWidth),
          padding: const EdgeInsets.symmetric(
            horizontal: DesignTokens.spacingLarge,
            vertical: 13,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(
              DesignTokens.borderRadiusButton,
            ),
          ),
          textStyle: const TextStyle(
            fontFamily: DesignTokens.sansFontFamily,
            fontSize: 14.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: minTarget,
          foregroundColor: inkColor,
          textStyle: const TextStyle(
            fontFamily: DesignTokens.sansFontFamily,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          minimumSize: minTarget,
          foregroundColor: inkColor,
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: cardBg,
        surfaceTintColor: Colors.transparent,
        elevation: 6,
        shadowColor: Colors.black.withAlpha(35),
        textStyle: textTheme.bodyMedium?.copyWith(color: inkColor),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DesignTokens.borderRadiusSmall),
          side: BorderSide(color: hairline),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: DesignTokens.orangeVibrant,
        linearTrackColor: insetBg,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: isDark
            ? DesignTokens.darkInset
            : DesignTokens.espressoInk,
        contentTextStyle: const TextStyle(
          fontFamily: DesignTokens.sansFontFamily,
          color: Colors.white,
          fontSize: 13.5,
          fontWeight: FontWeight.w500,
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DesignTokens.borderRadiusSmall),
        ),
      ),
      pageTransitionsTheme: reduceMotion
          ? const PageTransitionsTheme(
              builders: {
                TargetPlatform.android: _NoAnimationPageTransitionsBuilder(),
                TargetPlatform.iOS: _NoAnimationPageTransitionsBuilder(),
                TargetPlatform.windows: _NoAnimationPageTransitionsBuilder(),
                TargetPlatform.linux: _NoAnimationPageTransitionsBuilder(),
                TargetPlatform.macOS: _NoAnimationPageTransitionsBuilder(),
              },
            )
          : const PageTransitionsTheme(),
    );
  }
}

/// Instant page transition builder used when Reduced Motion is turned on.
class _NoAnimationPageTransitionsBuilder extends PageTransitionsBuilder {
  const _NoAnimationPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return child;
  }
}
