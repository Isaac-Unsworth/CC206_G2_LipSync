import 'package:flutter/material.dart';

import 'design_tokens.dart';

/// Builds consistent Material 3 light and dark themes from [DesignTokens].
///
/// Enforces >= 48x48 dp touch targets across buttons, icon buttons, chips, and
/// navigation items, and optionally disables page-route transitions when
/// `reduceMotion` is active.
class AppTheme {
  /// Light theme configuration.
  static ThemeData light({bool reduceMotion = false}) {
    final scheme = ColorScheme.fromSeed(
      seedColor: DesignTokens.primarySeed,
      secondary: DesignTokens.secondarySeed,
      brightness: Brightness.light,
    );
    return _buildTheme(scheme, reduceMotion: reduceMotion);
  }

  /// Dark theme configuration.
  static ThemeData dark({bool reduceMotion = false}) {
    final scheme = ColorScheme.fromSeed(
      seedColor: DesignTokens.primarySeed,
      secondary: DesignTokens.secondarySeed,
      brightness: Brightness.dark,
    );
    return _buildTheme(scheme, reduceMotion: reduceMotion);
  }

  // Backward-compatible getters for default light/dark themes.
  static ThemeData get lightTheme => light();
  static ThemeData get darkTheme => dark();

  /// Shared component styling enforcing DesignTokens spacing, radii, and 48dp targets.
  static ThemeData _buildTheme(
    ColorScheme scheme, {
    required bool reduceMotion,
  }) {
    const minTarget = Size(
      DesignTokens.minTouchTarget,
      DesignTokens.minTouchTarget,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      visualDensity: VisualDensity.standard,
      appBarTheme: AppBarTheme(
        centerTitle: false,
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        elevation: 0,
      ),
      cardTheme: CardThemeData(
        elevation: 1,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DesignTokens.borderRadius),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          minimumSize: minTarget,
          padding: const EdgeInsets.symmetric(
            horizontal: DesignTokens.spacingMedium,
            vertical: DesignTokens.spacingSmall,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(DesignTokens.borderRadius),
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: minTarget,
          padding: const EdgeInsets.symmetric(
            horizontal: DesignTokens.spacingMedium,
            vertical: DesignTokens.spacingSmall,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(DesignTokens.borderRadius),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: minTarget,
          padding: const EdgeInsets.symmetric(
            horizontal: DesignTokens.spacingMedium,
            vertical: DesignTokens.spacingSmall,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(DesignTokens.borderRadius),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(minimumSize: minTarget),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(minimumSize: minTarget),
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
