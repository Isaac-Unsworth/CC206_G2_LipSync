import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config/viseme_catalog.dart';
import '../models/app_settings.dart';

/// Persists small app-wide preferences (default FPS, theme mode, reduced motion)
/// locally via `shared_preferences`.
///
/// Audio tracks and session metadata are stored separately as JSON files by
/// `SessionStorageService`, never inside `shared_preferences`.
class SettingsService {
  static const String _fpsKey = 'default_fps';
  static const String _themeModeKey = 'theme_mode';
  static const String _legacyDarkModeKey = 'dark_mode';
  static const String _reduceMotionKey = 'reduce_motion';

  /// Loads saved preferences, migrating legacy boolean dark_mode if present.
  Future<AppSettings> getSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final rawFps = prefs.getInt(_fpsKey) ?? 24;
    final fps = VisemeCatalog.supportedFps.contains(rawFps) ? rawFps : 24;

    ThemeMode mode = ThemeMode.system;
    final storedTheme = prefs.getString(_themeModeKey);
    if (storedTheme != null) {
      mode = ThemeMode.values.firstWhere(
        (m) => m.name == storedTheme,
        orElse: () => ThemeMode.system,
      );
    } else if (prefs.containsKey(_legacyDarkModeKey)) {
      mode = (prefs.getBool(_legacyDarkModeKey) ?? false)
          ? ThemeMode.dark
          : ThemeMode.light;
    }

    return AppSettings(
      defaultFps: fps,
      themeMode: mode,
      reduceMotion: prefs.getBool(_reduceMotionKey) ?? false,
    );
  }

  /// Writes updated user preferences to local storage.
  Future<void> updateSettings(AppSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_fpsKey, settings.defaultFps);
    await prefs.setString(_themeModeKey, settings.themeMode.name);
    await prefs.setBool(_reduceMotionKey, settings.reduceMotion);
  }
}
