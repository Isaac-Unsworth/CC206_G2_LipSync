import 'package:flutter/material.dart';

import 'models/app_settings.dart';
import 'screens/home_screen.dart';
import 'services/settings_service.dart';
import 'theme/app_theme.dart';

/// Application entry point for the CC 206 Lip Sync Assistant.
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const LipSyncAssistantApp());
}

/// Root widget that loads persisted [AppSettings] (default FPS, light/dark
/// theme, and reduced-motion preference) and applies [AppTheme] globally.
class LipSyncAssistantApp extends StatefulWidget {
  const LipSyncAssistantApp({super.key});

  @override
  State<LipSyncAssistantApp> createState() => _LipSyncAssistantAppState();
}

class _LipSyncAssistantAppState extends State<LipSyncAssistantApp> {
  final SettingsService _settingsService = SettingsService();
  AppSettings _settings = const AppSettings();

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  /// Hydrates saved theme, default FPS, and reduced-motion settings on startup.
  Future<void> _loadSettings() async {
    final loaded = await _settingsService.getSettings();
    if (!mounted) return;
    setState(() {
      _settings = loaded;
    });
  }

  /// Applies and persists preference updates triggered from the Settings tab.
  Future<void> _handleSettingsChanged(AppSettings updated) async {
    setState(() {
      _settings = updated;
    });
    await _settingsService.updateSettings(updated);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Lip Sync Assistant',
      theme: AppTheme.light(reduceMotion: _settings.reduceMotion),
      darkTheme: AppTheme.dark(reduceMotion: _settings.reduceMotion),
      themeMode: _settings.themeMode,
      home: HomeScreen(
        settings: _settings,
        onSettingsChanged: _handleSettingsChanged,
      ),
      debugShowCheckedModeBanner: false,
    );
  }
}
