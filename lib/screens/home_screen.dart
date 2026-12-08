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
import 'export_screen.dart';
import 'glossary_screen.dart';
import 'learn_screen.dart';
import 'lip_sync_player_screen.dart';
import 'mouth_chart_screen.dart';

/// Main application shell hosting three bottom-navigation destinations:
/// 1. **Projects:** Consent + WAV recorder (with timer & live meter), WAV import,
///    24/30 FPS Approach A analysis, method limits card, and saved sessions list.
/// 2. **Learn:** Entry hub for Learn Mode lessons, Interactive Mouth Chart, and Glossary.
/// 3. **Settings:** Theme mode, default 24/30 FPS, reduced motion, and privacy/method info.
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

  List<LipSyncSession> _sessions = [];
  bool _isLoadingSessions = true;
  bool _isRecording = false;
  bool _speakerConsent = false;
  bool _isAnalyzing = false;
  int _selectedFps = 24;
  int _currentIndex = 0;

  // Live recording feedback state (elapsed timer + normalized loudness bar).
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

      // Prefer exact PCM extraction from the saved WAV file so recorded and
      // imported clips share identical timing; fall back to live samples if needed.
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
        amps = clip.liveAmplitudesDb;
      }
      if (amps.isEmpty) {
        amps = clip.liveAmplitudesDb;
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
      if (imported == null) return; // User canceled picker.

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
          decoration: const InputDecoration(
            labelText: 'Session name',
            border: OutlineInputBorder(),
          ),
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
    final titles = ['Lip Sync Assistant', 'Learn Lip Sync', 'Settings & About'];

    return Scaffold(
      appBar: AppBar(title: Text(titles[_currentIndex])),
      body: AnimatedSwitcher(
        duration: MotionTokens.effectiveShort(widget.settings.reduceMotion),
        switchInCurve: MotionTokens.curveStandard,
        child: KeyedSubtree(
          key: ValueKey<int>(_currentIndex),
          child: _buildBody(),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (i) {
          if (_isRecording) {
            _showSnack('Stop the active recording before switching tabs.');
            return;
          }
          setState(() => _currentIndex = i);
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.folder_outlined),
            selectedIcon: Icon(Icons.folder),
            label: 'Projects',
          ),
          NavigationDestination(
            icon: Icon(Icons.school_outlined),
            selectedIcon: Icon(Icons.school),
            label: 'Learn',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings),
            label: 'Settings',
          ),
        ],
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

  /// Projects tab: consent + FPS selector + record/import controls + saved sessions.
  Widget _buildProjectsTab() {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return ListView(
      padding: const EdgeInsets.all(DesignTokens.spacingMedium),
      children: [
        // Analysis progress banner while Approach A computes viseme keys.
        if (_isAnalyzing) ...[
          Card(
            color: scheme.primaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(DesignTokens.spacingMedium),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Analyzing audio (${VisemeCatalog.approachLabel} @ $_selectedFps fps)...',
                    style: textTheme.titleSmall?.copyWith(
                      color: scheme.onPrimaryContainer,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: DesignTokens.spacingSmall),
                  const LinearProgressIndicator(),
                ],
              ),
            ),
          ),
          const SizedBox(height: DesignTokens.spacingMedium),
        ],

        // Microphone permission error & recovery card.
        if (_permissionError != null) ...[
          Card(
            color: scheme.errorContainer,
            child: Padding(
              padding: const EdgeInsets.all(DesignTokens.spacingMedium),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.mic_off, color: scheme.onErrorContainer),
                      const SizedBox(width: DesignTokens.spacingSmall),
                      Expanded(
                        child: Text(
                          _permissionError!,
                          style: textTheme.bodyMedium?.copyWith(
                            color: scheme.onErrorContainer,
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
                        icon: const Icon(Icons.open_in_new),
                        label: const Text('App Settings'),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: DesignTokens.spacingMedium),
        ],

        // Capture & Import Studio Card.
        Card(
          child: Padding(
            padding: const EdgeInsets.all(DesignTokens.spacingMedium),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'New Lip-Sync Session',
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: DesignTokens.spacingSmall),

                // Frame rate selector (24 or 30 fps) for the new analysis run.
                Row(
                  children: [
                    Text('Frame Rate:', style: textTheme.labelLarge),
                    const SizedBox(width: DesignTokens.spacingMedium),
                    Expanded(
                      child: SegmentedButton<int>(
                        segments: VisemeCatalog.supportedFps
                            .map(
                              (fps) => ButtonSegment<int>(
                                value: fps,
                                label: Text('$fps FPS'),
                                icon: const Icon(Icons.movie_creation_outlined),
                              ),
                            )
                            .toList(),
                        selected: {_selectedFps},
                        onSelectionChanged: (_isRecording || _isAnalyzing)
                            ? null
                            : (selection) {
                                setState(() => _selectedFps = selection.first);
                              },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: DesignTokens.spacingSmall),

                // Required explicit speaker-consent confirmation before recording.
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: const Text('Speaker gave consent to be recorded'),
                  subtitle: const Text(
                    'Required before microphone recording starts (saved locally only).',
                  ),
                  value: _speakerConsent,
                  onChanged: _isRecording
                      ? null
                      : (val) => setState(() => _speakerConsent = val ?? false),
                ),

                // Live recording elapsed timer and loudness meter.
                if (_isRecording) ...[
                  Container(
                    padding: const EdgeInsets.all(DesignTokens.spacingMedium),
                    margin: const EdgeInsets.only(
                      bottom: DesignTokens.spacingMedium,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.errorContainer.withAlpha(140),
                      borderRadius: BorderRadius.circular(
                        DesignTokens.borderRadius,
                      ),
                    ),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.fiber_manual_record,
                                  color: scheme.error,
                                  size: 18,
                                ),
                                const SizedBox(
                                  width: DesignTokens.spacingSmall,
                                ),
                                Text(
                                  'Recording WAV...',
                                  style: textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                            Text(
                              _formatDuration(_recordingElapsed),
                              style: textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: DesignTokens.spacingSmall),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(
                            DesignTokens.borderRadiusSmall,
                          ),
                          child: LinearProgressIndicator(
                            value: _liveNormalizedLevel,
                            minHeight: 10,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                // Primary Record WAV and Import WAV buttons (both >= 48dp tall).
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        style: _isRecording
                            ? FilledButton.styleFrom(
                                backgroundColor: scheme.error,
                                foregroundColor: scheme.onError,
                              )
                            : null,
                        icon: Icon(_isRecording ? Icons.stop : Icons.mic),
                        label: Text(
                          _isRecording ? 'Stop & Analyze' : 'Record WAV',
                        ),
                        onPressed: _isAnalyzing
                            ? null
                            : (_isRecording ? _stopRecording : _startRecording),
                      ),
                    ),
                    const SizedBox(width: DesignTokens.spacingSmall),
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.audio_file_outlined),
                        label: const Text('Import WAV'),
                        onPressed: (_isRecording || _isAnalyzing)
                            ? null
                            : _importAudio,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: DesignTokens.spacingMedium),

        // In-flow Approach A disclosure card.
        const ApproachLimitsCard(showPrivacyNote: false),

        const SizedBox(height: DesignTokens.spacingLarge),

        // Saved Sessions Header & List.
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Saved Sessions (${_sessions.length})',
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            if (_sessions.isNotEmpty)
              Text(
                'Tap to open player',
                style: textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
          ],
        ),
        const SizedBox(height: DesignTokens.spacingSmall),

        if (_isLoadingSessions)
          const Padding(
            padding: EdgeInsets.all(DesignTokens.spacingLarge),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_sessions.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(DesignTokens.spacingLarge),
              child: Column(
                children: [
                  Icon(
                    Icons.graphic_eq,
                    size: 44,
                    color: scheme.onSurfaceVariant,
                  ),
                  const SizedBox(height: DesignTokens.spacingSmall),
                  Text(
                    'No saved sessions yet',
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: DesignTokens.spacingXs),
                  Text(
                    'Check speaker consent and record a WAV dialogue line, or import an existing .wav clip to generate your first Preston Blair exposure sheet.',
                    textAlign: TextAlign.center,
                    style: textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          )
        else
          ..._sessions.map(_buildSessionTile),
      ],
    );
  }

  /// Renders one saved session card with Open, Rename, Export, and Delete actions.
  Widget _buildSessionTile(LipSyncSession session) {
    final durationLabel = session.durationMs > 0
        ? _formatDuration(Duration(milliseconds: session.durationMs))
        : '${session.mouthTrack.length} keys';

    return Card(
      margin: const EdgeInsets.only(bottom: DesignTokens.spacingSmall),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: DesignTokens.spacingMedium,
          vertical: DesignTokens.spacingXs,
        ),
        leading: CircleAvatar(
          child: Text(
            '${session.fps}',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
          ),
        ),
        title: Text(
          session.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          '${session.fps} FPS • $durationLabel • ${session.mouthTrack.length} keys\n${_formatShortTimestamp(session.date)}',
        ),
        isThreeLine: true,
        onTap: () async {
          await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => LipSyncPlayerScreen(session: session),
            ),
          );
          await _loadSessions();
        },
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: 'Export Dope Sheet',
              icon: const Icon(Icons.ios_share),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ExportScreen(session: session),
                ),
              ),
            ),
            PopupMenuButton<String>(
              tooltip: 'Session options',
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
      ),
    );
  }

  /// Learn tab: navigates to Learn Mode lessons, Interactive Mouth Chart, and Glossary.
  Widget _buildLearnHub() {
    return ListView(
      padding: const EdgeInsets.all(DesignTokens.spacingMedium),
      children: [
        _buildLearnCard(
          icon: Icons.menu_book_outlined,
          title: 'Learn Mode (5 Lessons)',
          subtitle: 'Visemes vs. phonemes, 1–2 frame anticipation, >=2-frame holds, and M/B/P closures.',
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const LearnScreen()),
          ),
        ),
        const SizedBox(height: DesignTokens.spacingSmall),
        _buildLearnCard(
          icon: Icons.grid_view_rounded,
          title: 'Interactive Mouth Chart (9 Shapes)',
          subtitle: 'Tap each Preston Blair drawing to inspect its mouth mechanics and example words.',
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const MouthChartScreen()),
          ),
        ),
        const SizedBox(height: DesignTokens.spacingSmall),
        _buildLearnCard(
          icon: Icons.abc,
          title: 'Lip-Sync Glossary',
          subtitle: 'Clear definitions for viseme, phoneme, key, hold, anticipation, exposure sheet, and frame rate.',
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
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Card(
      child: ListTile(
        minVerticalPadding: DesignTokens.spacingMedium,
        leading: CircleAvatar(child: Icon(icon)),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: DesignTokens.spacingXs),
          child: Text(subtitle),
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }

  /// Settings tab: theme mode, default FPS, reduced motion, and Approach A / privacy info.
  Widget _buildSettingsTab() {
    final settings = widget.settings;
    final textTheme = Theme.of(context).textTheme;

    return ListView(
      padding: const EdgeInsets.all(DesignTokens.spacingMedium),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(DesignTokens.spacingMedium),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Preferences',
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: DesignTokens.spacingMedium),
                Text('Theme Appearance', style: textTheme.labelLarge),
                const SizedBox(height: DesignTokens.spacingSmall),
                SegmentedButton<ThemeMode>(
                  segments: const [
                    ButtonSegment(
                      value: ThemeMode.system,
                      icon: Icon(Icons.brightness_auto),
                      label: Text('System'),
                    ),
                    ButtonSegment(
                      value: ThemeMode.light,
                      icon: Icon(Icons.light_mode_outlined),
                      label: Text('Light'),
                    ),
                    ButtonSegment(
                      value: ThemeMode.dark,
                      icon: Icon(Icons.dark_mode_outlined),
                      label: Text('Dark'),
                    ),
                  ],
                  selected: {settings.themeMode},
                  onSelectionChanged: (sel) {
                    widget.onSettingsChanged?.call(
                      settings.copyWith(themeMode: sel.first),
                    );
                  },
                ),
                const SizedBox(height: DesignTokens.spacingMedium),
                Text(
                  'Default Analysis Frame Rate',
                  style: textTheme.labelLarge,
                ),
                const SizedBox(height: DesignTokens.spacingSmall),
                SegmentedButton<int>(
                  segments: VisemeCatalog.supportedFps
                      .map(
                        (fps) => ButtonSegment<int>(
                          value: fps,
                          label: Text('$fps FPS'),
                        ),
                      )
                      .toList(),
                  selected: {settings.defaultFps},
                  onSelectionChanged: (sel) {
                    widget.onSettingsChanged?.call(
                      settings.copyWith(defaultFps: sel.first),
                    );
                  },
                ),
                const SizedBox(height: DesignTokens.spacingSmall),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Reduced Motion'),
                  subtitle: const Text(
                    'Disables decorative tab/screen animations. Mouth shapes always switch instantaneously on the frame.',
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
        ),
        const SizedBox(height: DesignTokens.spacingMedium),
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
