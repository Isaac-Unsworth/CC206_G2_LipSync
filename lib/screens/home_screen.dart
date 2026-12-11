import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import '../config/viseme_catalog.dart';
import '../models/app_settings.dart';
import '../models/lip_sync_session.dart';
import '../services/amplitude_analyzer_service.dart';
import '../services/audio_import_service.dart';
import '../services/audio_recorder_service.dart';
import '../services/session_storage_service.dart';
import '../theme/design_tokens.dart';
import '../theme/motion_tokens.dart';
import '../widgets/approach_limits_card.dart';
import '../widgets/retro_studio_widgets.dart';
import 'export_screen.dart';
import 'glossary_screen.dart';
import 'learn_screen.dart';
import 'lip_sync_player_screen.dart';
import 'mouth_chart_screen.dart';

/// Main application shell hosting three Modern Studio tabs with a floating pill dock:
/// 1. **Projects:** Consent + WAV recorder (with tabular-mono timer & segmented
///    LED audio level meter), WAV import, 24/30 fps Approach A analysis, method
///    limits accordion, search filter, and saved sessions list.
/// 2. **Learn:** Entry hub for Learn Mode lessons, 9-Shape Mouth Chart, and Glossary.
/// 3. **Settings:** Segmented theme & default FPS controls, reduced motion switch,
///    and Approach A / Local-Only Privacy disclosures.
class HomeScreen extends StatefulWidget {
  final AppSettings settings;
  final ValueChanged<AppSettings>? onSettingsChanged;

  const HomeScreen({
    super.key,
    this.settings = const AppSettings(),
    this.onSettingsChanged,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final SessionStorageService _storageService = SessionStorageService();
  final AudioImportService _importService = AudioImportService();
  final AudioRecorderService _recorderService = AudioRecorderService();
  final TextEditingController _searchController = TextEditingController();

  List<LipSyncSession> _sessions = [];
  String _searchQuery = '';
  bool _isLoadingSessions = true;
  bool _isRecording = false;
  bool _speakerConsent = false;
  bool _isAnalyzing = false;
  int _selectedFps = 24;
  int _currentIndex = 0;

  // Live recording feedback state (elapsed timer + normalized loudness level).
  Duration _recordingElapsed = Duration.zero;
  double _liveNormalizedLevel = 0.0;
  Timer? _recordingTimer;
  StreamSubscription<double>? _liveAmpSub;

  // Displayed when Android denies microphone permission so user can recover.
  String? _permissionError;
  bool _showOpenSettingsButton = false;

  @override
  void initState() {
    super.initState();
    _selectedFps = widget.settings.defaultFps;
    _liveAmpSub = _recorderService.liveAmplitudeStream.listen((db) {
      if (!mounted) return;
      setState(() {
        _liveNormalizedLevel = VisemeCatalog.normalizeDb(db);
      });
    });
    _loadSessions();
  }

  @override
  void didUpdateWidget(covariant HomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.settings.defaultFps != widget.settings.defaultFps &&
        !_isRecording &&
        !_isAnalyzing) {
      _selectedFps = widget.settings.defaultFps;
    }
  }

  @override
  void dispose() {
    _recordingTimer?.cancel();
    _liveAmpSub?.cancel();
    _searchController.dispose();
    _recorderService.dispose();
    super.dispose();
  }

  /// Reads saved sessions from local JSON storage (`getApplicationDocumentsDirectory()`).
  Future<void> _loadSessions() async {
    final loaded = await _storageService.loadSessions();
    if (!mounted) return;
    setState(() {
      _sessions = loaded;
      _isLoadingSessions = false;
    });
  }

  /// Validates speaker consent & mic permission, then starts WAV capture and the timer.
  Future<void> _startRecording() async {
    if (!_speakerConsent) {
      _showSnack(
        'Please check "Speaker gave consent to be recorded" before recording.',
      );
      return;
    }

    setState(() {
      _permissionError = null;
      _showOpenSettingsButton = false;
    });

    try {
      await _recorderService.startRecording(hasConsent: _speakerConsent);
      if (!mounted) return;

      _recordingTimer?.cancel();
      setState(() {
        _isRecording = true;
        _recordingElapsed = Duration.zero;
        _liveNormalizedLevel = 0.0;
      });

      _recordingTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted || !_isRecording) return;
        setState(() {
          _recordingElapsed += const Duration(seconds: 1);
        });
      });
    } on MicPermissionException catch (e) {
      if (!mounted) return;
      setState(() {
        _permissionError = e.message;
        _showOpenSettingsButton = e.permanentlyDenied;
      });
      _showSnack(e.message);
    } catch (e) {
      if (!mounted) return;
      _showSnack('Could not start recording: $e');
    }
  }

  /// Stops WAV capture, analyzes amplitudes with Approach A at `_selectedFps`,
  /// persists the session locally, and opens the Lip Sync Player.
  Future<void> _stopRecording() async {
    _recordingTimer?.cancel();
    setState(() {
      _isRecording = false;
      _isAnalyzing = true;
      _liveNormalizedLevel = 0.0;
    });

    try {
      final clip = await _recorderService.stopRecording();
      if (clip.filePath.isEmpty || !await File(clip.filePath).exists()) {
        throw StateError('Recorded WAV file could not be saved.');
      }

      List<double> amps = [];
      int durationMs = clip.elapsed.inMilliseconds;
      try {
        final wavData = await AmplitudeAnalyzerService.extractWavData(
          clip.filePath,
        );
        amps = wavData.amplitudesDb;
        if (wavData.durationMs > 0) {
          durationMs = wavData.durationMs;
        }
      } catch (_) {
        amps = AmplitudeAnalyzerService.calibrateQuietAmplitudes(
          clip.liveAmplitudesDb,
        );
      }

      final bool wavHasSpeechAboveRest = amps.any(
        (db) => VisemeCatalog.normalizeDb(db) >= VisemeCatalog.restThreshold,
      );
      final calibratedLive = AmplitudeAnalyzerService.calibrateQuietAmplitudes(
        clip.liveAmplitudesDb,
      );
      final bool liveHasSpeechAboveRest = calibratedLive.any(
        (db) => VisemeCatalog.normalizeDb(db) >= VisemeCatalog.restThreshold,
      );
      if (amps.isEmpty || (!wavHasSpeechAboveRest && liveHasSpeechAboveRest)) {
        amps = calibratedLive;
      }

      final keys = AmplitudeAnalyzerService.analyzeAmplitudes(
        amplitudesDb: amps,
        fps: _selectedFps,
      );

      final now = DateTime.now();
      final session = LipSyncSession(
        id: now.millisecondsSinceEpoch.toString(),
        name: 'Recording ${_formatShortTimestamp(now)}',
        date: now,
        fps: _selectedFps,
        method: VisemeCatalog.approachLabel,
        audioPath: clip.filePath,
        durationMs: durationMs,
        mouthTrack: keys,
      );

      await _storageService.addSession(session);
      await _loadSessions();

      if (!mounted) return;
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => LipSyncPlayerScreen(session: session),
        ),
      );
      await _loadSessions();
    } catch (e) {
      if (mounted) {
        _showSnack('Analysis failed: $e');
      }
    } finally {
      if (mounted) {
        setState(() {
          _isAnalyzing = false;
        });
      }
    }
  }

  /// Picks an existing WAV file via `file_picker`, copies it to app documents,
  /// runs Approach A analysis at `_selectedFps`, and opens the Player.
  Future<void> _importAudio() async {
    if (_isRecording || _isAnalyzing) return;

    try {
      final imported = await _importService.importAudio();
      if (imported == null) return;

      setState(() {
        _isAnalyzing = true;
      });

      final wavData = await AmplitudeAnalyzerService.extractWavData(
        imported.localPath,
      );
      final keys = AmplitudeAnalyzerService.analyzeAmplitudes(
        amplitudesDb: wavData.amplitudesDb,
        fps: _selectedFps,
      );

      final now = DateTime.now();
      final session = LipSyncSession(
        id: now.millisecondsSinceEpoch.toString(),
        name: imported.displayName,
        date: now,
        fps: _selectedFps,
        method: VisemeCatalog.approachLabel,
        audioPath: imported.localPath,
        durationMs: wavData.durationMs,
        mouthTrack: keys,
      );

      await _storageService.addSession(session);
      await _loadSessions();

      if (!mounted) return;
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => LipSyncPlayerScreen(session: session),
        ),
      );
      await _loadSessions();
    } on FormatException catch (e) {
      if (mounted) _showSnack(e.message);
    } catch (e) {
      if (mounted) _showSnack('Could not import audio: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isAnalyzing = false;
        });
      }
    }
  }

  /// Prompts the user to rename a saved session.
  Future<void> _renameSession(LipSyncSession session) async {
    final controller = TextEditingController(text: session.name);
    final newName = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rename Session'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Session name'),
          onSubmitted: (val) => Navigator.pop(ctx, val.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (newName != null && newName.isNotEmpty && newName != session.name) {
      await _storageService.updateSession(session.copyWith(name: newName));
      await _loadSessions();
    }
  }

  /// Confirms and deletes a saved session along with its copied WAV file.
  Future<void> _confirmDeleteSession(LipSyncSession session) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Session?'),
        content: Text(
          'Delete "${session.name}" and its local audio recording from this device?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Theme.of(ctx).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await _storageService.deleteSession(session);
      await _loadSessions();
      if (mounted) {
        _showSnack('Deleted "${session.name}".');
      }
    }
  }

  void _showSnack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final isDark = DesignTokens.isDark(context);

    return Scaffold(
      extendBody: true,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _buildStudioTopHeader(),
            Expanded(
              child: AnimatedSwitcher(
                duration: MotionTokens.effectiveShort(
                  widget.settings.reduceMotion,
                ),
                switchInCurve: MotionTokens.curveStandard,
                child: KeyedSubtree(
                  key: ValueKey<int>(_currentIndex),
                  child: _buildBody(),
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          gradient: isDark
              ? null
              : LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    DesignTokens.creamCanvas.withAlpha(0),
                    DesignTokens.creamCanvas.withAlpha(225),
                    DesignTokens.creamCanvas,
                  ],
                  stops: const [0.0, 0.36, 1.0],
                ),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              DesignTokens.screenHorizontalPadding,
              14,
              DesignTokens.screenHorizontalPadding,
              12,
            ),
            child: _buildFloatingBottomDock(),
          ),
        ),
      ),
    );
  }

  /// Clean two-line studio header on the left (`Lip Sync` + subtle subtitle)
  /// paired with a sleek tabular-mono `00:00:00` timer badge on the right.
  Widget _buildStudioTopHeader() {
    final textTheme = Theme.of(context).textTheme;
    final primaryInk = DesignTokens.textPrimary(context);
    final mutedInk = DesignTokens.textSecondary(context);
    final hairline = DesignTokens.hairlineColor(context);

    const topTitles = ['Mimic', 'Learn Hub', 'Settings'];
    const subTitles = [
      'Lip-Sync Studio',
      'Terms and Uses',
      'Theme & Local Privacy',
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        DesignTokens.screenHorizontalPadding,
        12,
        DesignTokens.screenHorizontalPadding,
        10,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  topTitles[_currentIndex],
                  style: textTheme.headlineLarge?.copyWith(
                    fontSize: 25,
                    height: 1.15,
                    color: primaryInk,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subTitles[_currentIndex],
                  style: textTheme.bodyMedium?.copyWith(
                    fontSize: 13.5,
                    color: mutedInk,
                  ),
                ),
              ],
            ),
          ),
          if (_currentIndex == 0)
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: _isRecording
                    ? DesignTokens.softOrangeTint(context)
                    : DesignTokens.insetSurface(context),
                borderRadius: BorderRadius.circular(
                  DesignTokens.borderRadiusPill,
                ),
                border: Border.all(
                  color: _isRecording
                      ? DesignTokens.orangeVibrant.withAlpha(90)
                      : hairline,
                  width: 1.0,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: _isRecording
                          ? DesignTokens.orangeVibrant
                          : (DesignTokens.isDark(context)
                                ? mutedInk.withAlpha(110)
                                : DesignTokens.lightPlaceholder),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    _formatMonoTimer(_recordingElapsed),
                    style: DesignTokens.monoStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: _isRecording
                          ? DesignTokens.iconBadgeForeground(context)
                          : primaryInk,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  /// Sleek floating bottom pill dock (`62px` height, `999px` radius) with an
  /// elevated card surface, hairline border, soft shadow, and vibrant orange
  /// active tab with crisp white icon and label.
  Widget _buildFloatingBottomDock() {
    final cardBg = DesignTokens.cardSurface(context);
    final hairline = DesignTokens.hairlineColor(context);
    final inactiveTabInk = DesignTokens.textPlaceholder(context);

    const items = [
      (Icons.graphic_eq_rounded, 'Projects'),
      (Icons.auto_stories_rounded, 'Learn'),
      (Icons.tune_rounded, 'Settings'),
    ];

    return Container(
      height: DesignTokens.floatingDockHeight,
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(DesignTokens.borderRadiusPill),
        border: Border.all(color: hairline, width: 1.0),
        boxShadow: DesignTokens.floatingDockShadows(context),
      ),
      child: Row(
        children: List.generate(items.length, (index) {
          final isSelected = _currentIndex == index;
          final (icon, label) = items[index];

          return Expanded(
            child: Semantics(
              button: true,
              selected: isSelected,
              label: label,
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(
                    DesignTokens.borderRadiusPill,
                  ),
                  onTap: () {
                    if (_isRecording) {
                      _showSnack(
                        'Stop the active recording before switching tabs.',
                      );
                      return;
                    }
                    setState(() => _currentIndex = index);
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    curve: Curves.easeOutCubic,
                    constraints: const BoxConstraints(
                      minHeight: DesignTokens.minTouchTarget,
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? DesignTokens.orangeVibrant
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(
                        DesignTokens.borderRadiusPill,
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          icon,
                          size: 19,
                          color: isSelected ? Colors.white : inactiveTabInk,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: DesignTokens.sansFontFamily,
                              fontSize: 13.5,
                              fontWeight: isSelected
                                  ? FontWeight.w600
                                  : FontWeight.w500,
                              color: isSelected ? Colors.white : inactiveTabInk,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _buildBody() {
    if (_currentIndex == 1) {
      return _buildLearnHub();
    }
    if (_currentIndex == 2) {
      return _buildSettingsTab();
    }
    return _buildProjectsTab();
  }

  /// Projects tab: consent + segmented FPS control + LED level meter + primary/tonal CTAs + sessions.
  Widget _buildProjectsTab() {
    final isDark = DesignTokens.isDark(context);
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final primaryInk = DesignTokens.textPrimary(context);
    final mutedInk = DesignTokens.textSecondary(context);
    final bottomClearance =
        DesignTokens.floatingDockScrollClearance +
        MediaQuery.paddingOf(context).bottom;

    final filteredSessions = _sessions.where((s) {
      if (_searchQuery.isEmpty) return true;
      return s.name.toLowerCase().contains(_searchQuery.toLowerCase());
    }).toList();

    return ListView(
      padding: EdgeInsets.fromLTRB(
        DesignTokens.screenHorizontalPadding,
        6,
        DesignTokens.screenHorizontalPadding,
        bottomClearance,
      ),
      children: [
        // Analysis progress banner while Approach A computes viseme keys.
        if (_isAnalyzing) ...[
          StudioSurfaceCard(
            padding: const EdgeInsets.all(DesignTokens.spacingMedium),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2.2),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Analyzing audio (${VisemeCatalog.approachLabel} @ $_selectedFps fps)…',
                        style: textTheme.titleSmall?.copyWith(
                          color: primaryInk,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: const LinearProgressIndicator(minHeight: 4),
                ),
              ],
            ),
          ),
          const SizedBox(height: DesignTokens.spacingMedium),
        ],

        // Microphone permission error & recovery card.
        if (_permissionError != null) ...[
          StudioSurfaceCard(
            backgroundColor: scheme.errorContainer,
            padding: const EdgeInsets.all(DesignTokens.spacingMedium),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.mic_off_rounded, color: scheme.onErrorContainer),
                    const SizedBox(width: DesignTokens.spacingSmall),
                    Expanded(
                      child: Text(
                        _permissionError!,
                        style: textTheme.bodyMedium?.copyWith(
                          color: scheme.onErrorContainer,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
                if (_showOpenSettingsButton) ...[
                  const SizedBox(height: DesignTokens.spacingSmall),
                  Align(
                    alignment: Alignment.centerRight,
                    child: OutlinedButton.icon(
                      onPressed: _recorderService.openSystemAppSettings,
                      icon: const Icon(Icons.open_in_new_rounded, size: 17),
                      label: const Text('App Settings'),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: DesignTokens.spacingMedium),
        ],

        // New Session Capture & Import Studio Card.
        StudioSurfaceCard(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Card Header + Compact 24/30 fps Segmented Control.
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'STUDIO CAPTURE',
                          style: DesignTokens.sectionKickerStyle(context),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'New Session',
                          style: textTheme.titleLarge?.copyWith(
                            fontSize: 17,
                            color: primaryInk,
                          ),
                        ),
                      ],
                    ),
                  ),
                  RetroFpsPillSelector(
                    selectedFps: _selectedFps,
                    onChanged: (_isRecording || _isAnalyzing)
                        ? null
                        : (fps) => setState(() => _selectedFps = fps),
                  ),
                ],
              ),

              const SizedBox(height: 16),

              // Clean, borderless tinted inset Consent Row (12px radius, no nested border).
              Material(
                color: DesignTokens.insetSurface(context),
                borderRadius: BorderRadius.circular(
                  DesignTokens.borderRadiusSmall,
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(
                    DesignTokens.borderRadiusSmall,
                  ),
                  onTap: _isRecording
                      ? null
                      : () =>
                            setState(() => _speakerConsent = !_speakerConsent),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minHeight: DesignTokens.minTouchTarget,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: isDark
                                  ? (_speakerConsent
                                        ? DesignTokens.orangeVibrant.withAlpha(
                                            32,
                                          )
                                        : DesignTokens.cardSurface(context))
                                  : DesignTokens.softOrangeTint(context),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              Icons.record_voice_over_rounded,
                              color: isDark
                                  ? (_speakerConsent
                                        ? DesignTokens.orangeVibrant
                                        : mutedInk)
                                  : DesignTokens.iconBadgeForeground(context),
                              size: 19,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Speaker gave consent to be recorded',
                                  style: textTheme.titleSmall?.copyWith(
                                    fontSize: 13.5,
                                    color: primaryInk,
                                  ),
                                ),
                                const SizedBox(height: 1),
                                Text(
                                  'Required before mic starts (saved locally only)',
                                  style: textTheme.bodySmall?.copyWith(
                                    fontSize: 12,
                                    color: mutedInk,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Checkbox(
                            value: _speakerConsent,
                            onChanged: _isRecording
                                ? null
                                : (val) => setState(
                                    () => _speakerConsent = val ?? false,
                                  ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 16),

              // Non-Interactive Audio Level Meter Header + Segmented LED Bars.
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Mic Level',
                    style: textTheme.labelMedium?.copyWith(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: primaryInk,
                    ),
                  ),
                  Text(
                    _isRecording
                        ? '${(_liveNormalizedLevel * 100).round()}% • 48 kHz WAV'
                        : '48 kHz PCM WAV',
                    style: DesignTokens.monoStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      color: _isRecording
                          ? DesignTokens.orangeVibrant
                          : mutedInk,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              StudioAudioLevelMeter(
                normalizedLevel: _liveNormalizedLevel,
                isRecording: _isRecording,
              ),

              const SizedBox(height: 18),

              // Primary Orange CTA + Refined Secondary Tonal CTA.
              RetroBigPillButton(
                label: _isRecording ? 'Stop & Analyze' : 'Record WAV',
                icon: _isRecording ? Icons.stop_rounded : Icons.mic_rounded,
                variant: RetroStyleVariant.orange,
                onPressed: _isAnalyzing
                    ? null
                    : (_isRecording ? _stopRecording : _startRecording),
              ),
              const SizedBox(height: 10),
              RetroBigPillButton(
                label: 'Import WAV Clip',
                icon: Icons.audio_file_outlined,
                variant: RetroStyleVariant.peach,
                onPressed: (_isRecording || _isAnalyzing) ? null : _importAudio,
              ),
            ],
          ),
        ),

        const SizedBox(height: 14),

        // Clean Approach A Accordion Card.
        const ApproachLimitsCard(showPrivacyNote: false),

        const SizedBox(height: 24),

        // Saved Sessions Section Header.
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'STUDIO PROJECTS',
                  style: DesignTokens.sectionKickerStyle(context),
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Text(
                      'Saved Sessions',
                      style: textTheme.titleLarge?.copyWith(
                        fontSize: 17,
                        color: primaryInk,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: DesignTokens.insetSurface(context),
                        borderRadius: BorderRadius.circular(
                          DesignTokens.borderRadiusPill,
                        ),
                        border: isDark
                            ? null
                            : Border.all(
                                color: DesignTokens.lightHairline,
                                width: 1.0,
                              ),
                      ),
                      child: Text(
                        '${_sessions.length}',
                        style: DesignTokens.monoStyle(
                          fontSize: 12,
                          color: mutedInk,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            if (_sessions.isNotEmpty)
              Text(
                'Tap to open player',
                style: textTheme.bodySmall?.copyWith(color: mutedInk),
              ),
          ],
        ),
        const SizedBox(height: 12),

        // Soft-filled Pill Search Bar (no `|` divider, orange focus ring).
        RetroSearchPillBar(
          controller: _searchController,
          hintText: 'Search saved sessions…',
          onChanged: (val) => setState(() => _searchQuery = val.trim()),
          onClear: () {
            _searchController.clear();
            setState(() => _searchQuery = '');
          },
        ),
        const SizedBox(height: 12),

        if (_isLoadingSessions)
          const Padding(
            padding: EdgeInsets.all(DesignTokens.spacingLarge),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_sessions.isEmpty)
          StudioSurfaceCard(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
            child: Column(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: DesignTokens.softOrangeTint(context),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    Icons.graphic_eq_rounded,
                    size: 24,
                    color: DesignTokens.iconBadgeForeground(context),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'No saved sessions yet',
                  style: textTheme.titleMedium?.copyWith(color: primaryInk),
                ),
                const SizedBox(height: 6),
                Text(
                  'Confirm speaker consent and record a WAV dialogue line, or import an existing .wav clip to generate your first Preston Blair exposure sheet.',
                  textAlign: TextAlign.center,
                  style: textTheme.bodySmall?.copyWith(color: mutedInk),
                ),
              ],
            ),
          )
        else if (filteredSessions.isEmpty)
          StudioSurfaceCard(
            padding: const EdgeInsets.all(DesignTokens.spacingLarge),
            child: Text(
              'No saved sessions match "$_searchQuery".',
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium?.copyWith(color: mutedInk),
            ),
          )
        else
          ...filteredSessions.map(_buildSessionTile),
      ],
    );
  }

  /// Renders one saved session card with Open, Export, Rename, and Delete actions.
  Widget _buildSessionTile(LipSyncSession session) {
    final textTheme = Theme.of(context).textTheme;
    final primaryInk = DesignTokens.textPrimary(context);
    final mutedInk = DesignTokens.textSecondary(context);
    final durationLabel = session.durationMs > 0
        ? _formatDuration(Duration(milliseconds: session.durationMs))
        : '${session.mouthTrack.length} keys';

    return StudioSurfaceCard(
      margin: const EdgeInsets.only(bottom: 10),
      onTap: () async {
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => LipSyncPlayerScreen(session: session),
          ),
        );
        await _loadSessions();
      },
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          // Soft-tinted squircle FPS badge with tabular monospace readout.
          Container(
            width: 46,
            height: 46,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: session.fps == 30
                  ? DesignTokens.softOrangeTint(context)
                  : DesignTokens.insetSurface(context),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '${session.fps}',
                  style: DesignTokens.monoStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    height: 1.05,
                    color: session.fps == 30
                        ? DesignTokens.orangeVibrant
                        : primaryInk,
                  ),
                ),
                Text(
                  'fps',
                  style: DesignTokens.monoStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w500,
                    height: 1.1,
                    color: mutedInk,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),

          // Session Title & Tabular Specs.
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  session.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.titleMedium?.copyWith(
                    fontSize: 15,
                    color: primaryInk,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${session.fps} fps • $durationLabel • ${session.mouthTrack.length} keys',
                  style: DesignTokens.monoStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: mutedInk,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _formatShortTimestamp(session.date),
                  style: textTheme.bodySmall?.copyWith(
                    fontSize: 11.5,
                    color: mutedInk.withAlpha(190),
                  ),
                ),
              ],
            ),
          ),

          // Tonal Export & Options Buttons (>= 48x48 dp).
          RetroCircleIconButton(
            icon: Icons.ios_share_rounded,
            tooltip: 'Export Dope Sheet',
            variant: RetroStyleVariant.peach,
            size: DesignTokens.minTouchTarget,
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => ExportScreen(session: session)),
            ),
          ),
          const SizedBox(width: 4),
          PopupMenuButton<String>(
            tooltip: 'Session options',
            icon: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: DesignTokens.insetSurface(context),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.more_horiz_rounded,
                size: 20,
                color: primaryInk,
              ),
            ),
            onSelected: (action) {
              if (action == 'rename') {
                _renameSession(session);
              } else if (action == 'delete') {
                _confirmDeleteSession(session);
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'rename',
                child: ListTile(
                  leading: Icon(Icons.edit_outlined),
                  title: Text('Rename'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              PopupMenuItem(
                value: 'delete',
                child: ListTile(
                  leading: Icon(Icons.delete_outline),
                  title: Text('Delete'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Learn Hub tab: 3 clean elevated cards with soft pastel squircle icon containers.
  Widget _buildLearnHub() {
    final isDark = DesignTokens.isDark(context);
    final bottomClearance =
        DesignTokens.floatingDockScrollClearance +
        MediaQuery.paddingOf(context).bottom;

    return ListView(
      padding: EdgeInsets.fromLTRB(
        DesignTokens.screenHorizontalPadding,
        8,
        DesignTokens.screenHorizontalPadding,
        bottomClearance,
      ),
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Text(
            'ANIMATOR GUIDES',
            style: DesignTokens.sectionKickerStyle(context),
          ),
        ),
        _buildLearnCard(
          icon: Icons.menu_book_rounded,
          badgeBg: DesignTokens.softOrangeTint(context),
          iconColor: DesignTokens.iconBadgeForeground(context),
          title: 'Learn Mode (5 Lessons)',
          subtitle: 'Visemes vs. phonemes, 1–2 frame anticipation, ≥2-frame holds, and M/B/P closures.',
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const LearnScreen()),
          ),
        ),
        const SizedBox(height: 12),
        _buildLearnCard(
          icon: Icons.grid_view_rounded,
          badgeBg: isDark
              ? const Color(0xFFF59E0B).withAlpha(36)
              : DesignTokens.softAmberBadgeLight,
          iconColor: isDark ? const Color(0xFFFBBF24) : const Color(0xFFD97706),
          title: '9-Shape Mouth Chart',
          subtitle: 'Tap each Preston Blair drawing to inspect its mouth mechanics and example words.',
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const MouthChartScreen()),
          ),
        ),
        const SizedBox(height: 12),
        _buildLearnCard(
          icon: Icons.manage_search_rounded,
          badgeBg: isDark
              ? const Color(0xFF14B8A6).withAlpha(36)
              : DesignTokens.softTealBadgeLight,
          iconColor: isDark ? const Color(0xFF2DD4BF) : const Color(0xFF0F766E),
          title: 'Lip-Sync Glossary',
          subtitle: 'Searchable definitions for viseme, phoneme, key, hold, anticipation, exposure sheet, and frame rate.',
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const GlossaryScreen()),
          ),
        ),
      ],
    );
  }

  Widget _buildLearnCard({
    required IconData icon,
    required Color badgeBg,
    required Color iconColor,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    final textTheme = Theme.of(context).textTheme;
    final primaryInk = DesignTokens.textPrimary(context);
    final mutedInk = DesignTokens.textSecondary(context);
    final chevronInk = DesignTokens.textPlaceholder(context);

    return StudioSurfaceCard(
      borderRadius: 16,
      padding: const EdgeInsets.all(16),
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: badgeBg,
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(icon, color: iconColor, size: 23),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: textTheme.titleMedium?.copyWith(
                    fontSize: 15.5,
                    color: primaryInk,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: textTheme.bodySmall?.copyWith(
                    fontSize: 13,
                    color: mutedInk,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Icon(Icons.chevron_right_rounded, color: chevronInk, size: 22),
        ],
      ),
    );
  }

  /// Settings tab: segmented Theme & Default FPS controls, modern Reduced Motion
  /// pill switch, and Approach A / Local-Only Privacy card.
  Widget _buildSettingsTab() {
    final settings = widget.settings;
    final textTheme = Theme.of(context).textTheme;
    final primaryInk = DesignTokens.textPrimary(context);
    final mutedInk = DesignTokens.textSecondary(context);
    final hairline = DesignTokens.hairlineColor(context);
    final bottomClearance =
        DesignTokens.floatingDockScrollClearance +
        MediaQuery.paddingOf(context).bottom;

    return ListView(
      padding: EdgeInsets.fromLTRB(
        DesignTokens.screenHorizontalPadding,
        8,
        DesignTokens.screenHorizontalPadding,
        bottomClearance,
      ),
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Text(
            'STUDIO PREFERENCES',
            style: DesignTokens.sectionKickerStyle(context),
          ),
        ),
        StudioSurfaceCard(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Theme Appearance',
                style: textTheme.titleSmall?.copyWith(color: primaryInk),
              ),
              const SizedBox(height: 4),
              Text(
                'Choose between warm Cream Light, low-glare Espresso Dark, or device default.',
                style: textTheme.bodySmall?.copyWith(color: mutedInk),
              ),
              const SizedBox(height: 12),
              StudioSegmentedControl<ThemeMode>(
                expand: true,
                selectedValue: settings.themeMode,
                onChanged: (mode) {
                  widget.onSettingsChanged?.call(
                    settings.copyWith(themeMode: mode),
                  );
                },
                options: const [
                  StudioSegmentOption(
                    value: ThemeMode.light,
                    label: 'Cream Light',
                  ),
                  StudioSegmentOption(
                    value: ThemeMode.dark,
                    label: 'Espresso Dark',
                  ),
                  StudioSegmentOption(value: ThemeMode.system, label: 'System'),
                ],
              ),

              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Divider(color: hairline, height: 1),
              ),

              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Default Analysis Frame Rate',
                          style: textTheme.titleSmall?.copyWith(
                            color: primaryInk,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Applied to new recordings and imports',
                          style: textTheme.bodySmall?.copyWith(color: mutedInk),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  RetroFpsPillSelector(
                    selectedFps: settings.defaultFps,
                    onChanged: (fps) {
                      widget.onSettingsChanged?.call(
                        settings.copyWith(defaultFps: fps),
                      );
                    },
                  ),
                ],
              ),

              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Divider(color: hairline, height: 1),
              ),

              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  'Reduced Motion',
                  style: textTheme.titleSmall?.copyWith(color: primaryInk),
                ),
                subtitle: Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Text(
                    'Disables decorative tab and screen animations. Mouth shapes always switch instantaneously on the frame.',
                    style: textTheme.bodySmall?.copyWith(color: mutedInk),
                  ),
                ),
                value: settings.reduceMotion,
                onChanged: (val) {
                  widget.onSettingsChanged?.call(
                    settings.copyWith(reduceMotion: val),
                  );
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        const ApproachLimitsCard(
          showPrivacyNote: true,
          initiallyExpanded: true,
        ),
      ],
    );
  }

  String _formatDuration(Duration d) {
    final mins = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final secs = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  /// Tabular-mono `00:00:00` (`HH:MM:SS`) recording timer format.
  String _formatMonoTimer(Duration d) {
    final hrs = d.inHours.toString().padLeft(2, '0');
    final mins = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final secs = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$hrs:$mins:$secs';
  }

  String _formatShortTimestamp(DateTime dt) {
    final local = dt.toLocal();
    final y = local.year;
    final m = local.month.toString().padLeft(2, '0');
    final d = local.day.toString().padLeft(2, '0');
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    return '$y-$m-$d $hh:$mm';
  }
}
