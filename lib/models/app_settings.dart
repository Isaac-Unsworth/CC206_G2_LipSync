import 'package:flutter/material.dart';

/// Lightweight user preferences persisted in `shared_preferences`.
///
/// Stores default analysis FPS (24 or 30), theme mode (system/light/dark),
/// and the reduced-motion accessibility preference.
class AppSettings {
  final int defaultFps;
  final ThemeMode themeMode;
  final bool reduceMotion;

  const AppSettings({
    this.defaultFps = 24,
    this.themeMode = ThemeMode.system,
    this.reduceMotion = false,
  });

  /// Convenience helper for simple dark-mode checks.
  bool get isDarkMode => themeMode == ThemeMode.dark;

  /// Returns an updated copy of these preferences.
  AppSettings copyWith({
    int? defaultFps,
    ThemeMode? themeMode,
    bool? reduceMotion,
  }) {
    return AppSettings(
      defaultFps: defaultFps ?? this.defaultFps,
      themeMode: themeMode ?? this.themeMode,
      reduceMotion: reduceMotion ?? this.reduceMotion,
    );
  }
}
