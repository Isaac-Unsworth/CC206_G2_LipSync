import 'package:flutter/material.dart';

import 'models/app_settings.dart';
import 'screens/home_screen.dart';
import 'screens/mimic_splash_screen.dart';
import 'services/settings_service.dart';
import 'theme/app_theme.dart';
import 'theme/motion_tokens.dart';

/// Application entry point for **Mimic** (CC 206 Lip-Sync Studio).
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const LipSyncAssistantApp());
}

/// Root widget that loads persisted [AppSettings] (default FPS, light/dark
/// theme, and reduced-motion preference), plays the brief [MimicSplashScreen]
/// intro on cold start, and applies [AppTheme] globally.
class LipSyncAssistantApp extends StatefulWidget {
  final bool showSplash;

  const LipSyncAssistantApp({super.key, this.showSplash = true});

  @override
  State<LipSyncAssistantApp> createState() => _LipSyncAssistantAppState();
}

class _LipSyncAssistantAppState extends State<LipSyncAssistantApp> {
  final SettingsService _settingsService = SettingsService();
  AppSettings _settings = const AppSettings();
  late bool _showingSplash;

  @override
  void initState() {
    super.initState();
    _showingSplash = widget.showSplash;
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
      title: 'Mimic',
      theme: AppTheme.light(reduceMotion: _settings.reduceMotion),
      darkTheme: AppTheme.dark(reduceMotion: _settings.reduceMotion),
      themeMode: _settings.themeMode,
      home: AnimatedSwitcher(
        duration: MotionTokens.effectiveMedium(_settings.reduceMotion),
        switchInCurve: MotionTokens.curveStandard,
        child: _showingSplash
            ? MimicSplashScreen(
                key: const ValueKey('mimic_splash'),
                reduceMotion: _settings.reduceMotion,
                onFinished: () {
                  if (!mounted) return;
                  setState(() {
                    _showingSplash = false;
                  });
                },
              )
            : HomeScreen(
                key: const ValueKey('mimic_home'),
                settings: _settings,
                onSettingsChanged: _handleSettingsChanged,
              ),
      ),
      debugShowCheckedModeBanner: false,
    );
  }
}
