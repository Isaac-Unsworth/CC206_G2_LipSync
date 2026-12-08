import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';

import '../config/viseme_catalog.dart';
import '../models/lip_sync_session.dart';
import '../services/amplitude_analyzer_service.dart';
import '../services/session_storage_service.dart';
import '../theme/design_tokens.dart';
import '../widgets/viseme_avatar.dart';
import '../widgets/viseme_timeline.dart';
import 'export_screen.dart';

/// Synchronized lip-sync preview player powered by `just_audio`.
///
/// Drives the instant-switching Preston Blair mouth preview, timeline playhead,
/// and `floor(time_seconds * fps)` frame readout from a single source of truth:
/// `_player.positionStream`. Supports scrub, frame-stepping, `0.5x` slow-mo,
/// `24`/`30` FPS switching, and A–B loop selection (`setClip` + `LoopMode.one`).
class LipSyncPlayerScreen extends StatefulWidget {
  final LipSyncSession session;

  const LipSyncPlayerScreen({super.key, required this.session});

  @override
  State<LipSyncPlayerScreen> createState() => _LipSyncPlayerScreenState();
}

class _LipSyncPlayerScreenState extends State<LipSyncPlayerScreen> {
  final SessionStorageService _storageService = SessionStorageService();
  late final AudioPlayer _player;
  late LipSyncSession _session;

  StreamSubscription<Duration?>? _durationSub;
  StreamSubscription<Duration>? _positionSub;
  StreamSubscription<PlayerState>? _playerStateSub;

  Duration _fullDuration = Duration.zero;
  Duration _position = Duration.zero;
  int _currentFrame = 0;
  String _currentVisemeId = 'rest';

  bool _isPlaying = false;
  ProcessingState _processingState = ProcessingState.idle;
  bool _isSlowMo = false;
  bool _isReanalyzingFps = false;
  String? _audioLoadError;

  // A-B Loop Selection state (`setClip` + `LoopMode.one`).
  Duration? _loopStart;
  Duration? _loopEnd;
  bool _isLoopClipActive = false;

  @override
  void initState() {
    super.initState();
    _session = widget.session;
    _currentVisemeId = AmplitudeAnalyzerService.visemeAtFrame(
      _session.mouthTrack,
      0,
    );
    _player = AudioPlayer();
    _initAudio();
  }

  /// Loads the local WAV file and wires `positionStream` & `playerStateStream`.
  Future<void> _initAudio() async {
    try {
      final audioFile = File(_session.audioPath);
      if (_session.audioPath.isEmpty || !await audioFile.exists()) {
        if (!mounted) return;
        setState(() {
          _audioLoadError =
              'Local WAV file not found at:\n${_session.audioPath}';
        });
        return;
      }

      final loadedDuration = await _player.setFilePath(_session.audioPath);
      if (mounted && loadedDuration != null) {
        setState(() {
          _fullDuration = loadedDuration;
        });
      }

      _durationSub = _player.durationStream.listen((d) {
        // Ignore clipped sub-durations while an A-B clip is active so the
        // master timeline keeps showing the full dialogue clip.
        if (!mounted || d == null || _isLoopClipActive) return;
        setState(() {
          _fullDuration = d;
        });
      });

      _positionSub = _player.positionStream.listen((rawPos) {
        if (!mounted) return;
        // When `setClip(start: A, end: B)` is active, `just_audio` reports
        // positions relative to `A` (0..B-A). Add `_loopStart` back so frame
        // numbers, mouth shapes, and the timeline playhead remain absolute.
        final effectivePos = (_isLoopClipActive && _loopStart != null)
            ? (_loopStart! + rawPos)
            : rawPos;
        final clampedPos =
            effectivePos > _fullDuration && _fullDuration > Duration.zero
            ? _fullDuration
            : effectivePos;

        setState(() {
          _position = clampedPos;
          _syncVisemeToPosition(clampedPos);
        });
      });

      _playerStateSub = _player.playerStateStream.listen((state) {
        if (!mounted) return;
        setState(() {
          _isPlaying = state.playing;
          _processingState = state.processingState;
        });

        // Auto-pause at the end of an unlooped clip so pressing Play replays cleanly.
        if (state.processingState == ProcessingState.completed &&
            !_isLoopClipActive &&
            state.playing) {
          _player.pause();
          _player.seek(Duration.zero);
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _audioLoadError = 'Could not load audio clip: $e';
      });
    }
  }

  /// Updates `_currentFrame` and `_currentVisemeId` using `floor(time_seconds * fps)`.
  void _syncVisemeToPosition(Duration pos) {
    _currentFrame = AmplitudeAnalyzerService.frameForPosition(
      pos,
      _session.fps,
    );
    _currentVisemeId = AmplitudeAnalyzerService.visemeAtFrame(
      _session.mouthTrack,
      _currentFrame,
    );
  }

  /// Seeks to an absolute timestamp on the clip, translating for active `setClip` offsets.
  Future<void> _seekAbsolute(Duration target) async {
    if (_audioLoadError != null) return;
    final maxMs = max(0, _fullDuration.inMilliseconds);
    Duration clamped = Duration(
      milliseconds: target.inMilliseconds.clamp(0, maxMs),
    );

    if (_isLoopClipActive && _loopStart != null && _loopEnd != null) {
      final inMs = _loopStart!.inMilliseconds;
      final outMs = _loopEnd!.inMilliseconds;
      final clippedMs = clamped.inMilliseconds.clamp(inMs, outMs);
      clamped = Duration(milliseconds: clippedMs);
      await _player.seek(clamped - _loopStart!);
    } else {
      await _player.seek(clamped);
    }

    if (mounted) {
      setState(() {
        _position = clamped;
        _syncVisemeToPosition(clamped);
      });
    }
  }

  /// Steps forward or backward by `deltaFrames` for frame-accurate pose checking.
  Future<void> _stepFrames(int deltaFrames) async {
    if (_isPlaying) {
      await _player.pause();
    }
    final nextFrame = max(0, _currentFrame + deltaFrames);
    // Add +1 ms inside the target frame bucket so integer truncation lands cleanly on `nextFrame`.
    final targetMs = ((nextFrame * 1000) / _session.fps).ceil();
    await _seekAbsolute(Duration(milliseconds: targetMs));
  }

  /// Toggles play/pause, rewinding if playback previously reached the end.
  Future<void> _togglePlayPause() async {
    if (_audioLoadError != null) return;
    if (_isPlaying) {
      await _player.pause();
    } else {
      if (_processingState == ProcessingState.completed) {
        await _seekAbsolute(
          _isLoopClipActive ? (_loopStart ?? Duration.zero) : Duration.zero,
        );
      }
      await _player.play();
    }
  }

  /// Toggles 0.5x half-speed slow motion for close lip-sync inspection.
  Future<void> _toggleSlowMo() async {
    if (_audioLoadError != null) return;
    final nextSlowMo = !_isSlowMo;
    setState(() {
      _isSlowMo = nextSlowMo;
    });
    await _player.setSpeed(nextSlowMo ? 0.5 : 1.0);
  }

  /// Marks the Loop In (`A`) point at the current playhead timestamp.
  Future<void> _setLoopIn() async {
    final newStart = _position;
    Duration? newEnd = _loopEnd;
    if (newEnd != null &&
        newEnd <= newStart + const Duration(milliseconds: 120)) {
      newEnd = null;
    }
    if (_isLoopClipActive) {
      await _disableLoopClip();
    }
    setState(() {
      _loopStart = newStart;
      _loopEnd = newEnd;
    });
  }

  /// Marks the Loop Out (`B`) point and activates A–B looping via `setClip` + `LoopMode.one`.
  Future<void> _setLoopOutAndEnable() async {
    final start = _loopStart ?? Duration.zero;
    if (_position <= start + const Duration(milliseconds: 120)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Move playhead at least 0.15s past Point A to set Point B.',
          ),
        ),
      );
      return;
    }

    setState(() {
      _loopStart = start;
      _loopEnd = _position;
    });
    await _enableLoopClip(start, _position);
  }

  /// Applies `just_audio`'s `setClip(start, end)` + `LoopMode.one` for seamless A–B looping.
  Future<void> _enableLoopClip(Duration start, Duration end) async {
    if (_audioLoadError != null) return;
    final wasPlaying = _isPlaying;
    await _player.pause();
    setState(() {
      _isLoopClipActive = true;
    });
    await _player.setClip(start: start, end: end);
    await _player.setLoopMode(LoopMode.one);
    if (_isSlowMo) {
      await _player.setSpeed(0.5);
    }
    await _player.seek(Duration.zero);
    if (wasPlaying) {
      await _player.play();
    }
  }

  /// Restores the full unclipped audio source while preserving the playhead position.
  Future<void> _disableLoopClip({bool clearMarkers = false}) async {
    final savedPos = _position;
    final wasPlaying = _isPlaying;
    await _player.pause();
    await _player.setLoopMode(LoopMode.off);
    setState(() {
      _isLoopClipActive = false;
      if (clearMarkers) {
        _loopStart = null;
        _loopEnd = null;
      }
    });
    if (_audioLoadError == null) {
      await _player.setClip();
      if (_isSlowMo) {
        await _player.setSpeed(0.5);
      }
      await _player.seek(savedPos);
      if (wasPlaying) {
        await _player.play();
      }
    }
  }

  /// Switches the session between 24 and 30 FPS by re-analyzing the local WAV clip.
  Future<void> _changeFps(int newFps) async {
    if (newFps == _session.fps || _isReanalyzingFps) return;
    setState(() {
      _isReanalyzingFps = true;
    });

    try {
      final wavData = await AmplitudeAnalyzerService.extractWavData(
        _session.audioPath,
      );
      final updatedTrack = wavData.amplitudesDb.isNotEmpty
          ? AmplitudeAnalyzerService.analyzeAmplitudes(
              amplitudesDb: wavData.amplitudesDb,
              fps: newFps,
            )
          : _session.mouthTrack;

      final updatedSession = _session.copyWith(
        fps: newFps,
        durationMs: wavData.durationMs > 0
            ? wavData.durationMs
            : _session.durationMs,
        mouthTrack: updatedTrack,
      );
      await _storageService.updateSession(updatedSession);

      if (!mounted) return;
      setState(() {
        _session = updatedSession;
        _syncVisemeToPosition(_position);
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not re-analyze at $newFps FPS: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isReanalyzingFps = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _durationSub?.cancel();
    _positionSub?.cancel();
    _playerStateSub?.cancel();
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shape = VisemeCatalog.getShape(_currentVisemeId);
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(_session.name),
        actions: [
          IconButton(
            tooltip: 'Export Dope Sheet',
            icon: const Icon(Icons.ios_share),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => ExportScreen(session: _session),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: DesignTokens.spacingMedium,
            vertical: DesignTokens.spacingSmall,
          ),
          child: Column(
            children: [
              if (_isReanalyzingFps) const LinearProgressIndicator(),

              // Top FPS switcher + active viseme badge bar.
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  SegmentedButton<int>(
                    segments: VisemeCatalog.supportedFps
                        .map(
                          (fps) => ButtonSegment<int>(
                            value: fps,
                            label: Text('$fps FPS'),
                          ),
                        )
                        .toList(),
                    selected: {_session.fps},
                    onSelectionChanged: _isReanalyzingFps
                        ? null
                        : (sel) => _changeFps(sel.first),
                  ),
                  Chip(
                    avatar: CircleAvatar(
                      backgroundColor: shape.timelineColor,
                      radius: 7,
                    ),
                    label: Text(
                      'Shape: ${shape.label}',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),

              // Main mouth preview + large readable Frame & Timecode readout.
              Expanded(
                child: _audioLoadError != null
                    ? Center(
                        child: Card(
                          color: scheme.errorContainer,
                          child: Padding(
                            padding: const EdgeInsets.all(
                              DesignTokens.spacingMedium,
                            ),
                            child: Text(
                              _audioLoadError!,
                              textAlign: TextAlign.center,
                              style: TextStyle(color: scheme.onErrorContainer),
                            ),
                          ),
                        ),
                      )
                    : Center(
                        child: SingleChildScrollView(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              VisemeAvatar(
                                shape: shape,
                                size: DesignTokens.playerMouthSize,
                              ),
                              const SizedBox(
                                height: DesignTokens.spacingMedium,
                              ),
                              Text(
                                'Frame $_currentFrame',
                                style: textTheme.headlineMedium?.copyWith(
                                  fontWeight: FontWeight.bold,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                              const SizedBox(height: DesignTokens.spacingXs),
                              Text(
                                '${_formatPreciseTime(_position)} / ${_formatPreciseTime(_fullDuration)}',
                                style: textTheme.bodyMedium?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
              ),

              // Scrub slider.
              Slider(
                value: min(
                  _position.inMilliseconds.toDouble(),
                  max(1.0, _fullDuration.inMilliseconds.toDouble()),
                ),
                max: max(1.0, _fullDuration.inMilliseconds.toDouble()),
                onChanged: (val) =>
                    _seekAbsolute(Duration(milliseconds: val.round())),
              ),

              // Primary transport controls (Frame -1, Play/Pause, Frame +1, 0.5x Slow-Mo).
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  IconButton.outlined(
                    tooltip: 'Previous Frame',
                    icon: const Icon(Icons.skip_previous),
                    onPressed: () => _stepFrames(-1),
                  ),
                  FilledButton.icon(
                    onPressed: _togglePlayPause,
                    icon: Icon(_isPlaying ? Icons.pause : Icons.play_arrow),
                    label: Text(_isPlaying ? 'Pause' : 'Play'),
                  ),
                  IconButton.outlined(
                    tooltip: 'Next Frame',
                    icon: const Icon(Icons.skip_next),
                    onPressed: () => _stepFrames(1),
                  ),
                  FilterChip(
                    label: const Text('0.5x Slow'),
                    avatar: const Icon(Icons.slow_motion_video, size: 18),
                    selected: _isSlowMo,
                    onSelected: (_) => _toggleSlowMo(),
                  ),
                ],
              ),

              const SizedBox(height: DesignTokens.spacingSmall),

              // A-B Loop Selection controls (`setClip` + `LoopMode.one`).
              _buildLoopSelectionBar(scheme),

              const SizedBox(height: DesignTokens.spacingSmall),

              // Scrollable color-coded viseme exposure timeline with moving playhead.
              VisemeTimeline(
                mouthTrack: _session.mouthTrack,
                position: _position,
                duration: _fullDuration,
                fps: _session.fps,
                loopStart: _loopStart,
                loopEnd: _loopEnd,
                isLoopActive: _isLoopClipActive,
                onSeek: _seekAbsolute,
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Renders A–B loop selection buttons (`Set A`, `Set B & Loop`, toggle, clear).
  Widget _buildLoopSelectionBar(ColorScheme scheme) {
    final hasValidRange =
        _loopStart != null && _loopEnd != null && _loopEnd! > _loopStart!;
    final labelA = _loopStart != null
        ? 'A: ${_formatShortTime(_loopStart!)}'
        : 'Set A (In)';
    final labelB = _loopEnd != null
        ? 'B: ${_formatShortTime(_loopEnd!)}'
        : 'Set B (Loop)';

    return Wrap(
      spacing: DesignTokens.spacingSmall,
      runSpacing: DesignTokens.spacingXs,
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        OutlinedButton(onPressed: _setLoopIn, child: Text(labelA)),
        OutlinedButton(onPressed: _setLoopOutAndEnable, child: Text(labelB)),
        if (hasValidRange)
          FilterChip(
            label: const Text('Loop A–B'),
            selected: _isLoopClipActive,
            onSelected: (enable) {
              if (enable) {
                _enableLoopClip(_loopStart!, _loopEnd!);
              } else {
                _disableLoopClip(clearMarkers: false);
              }
            },
          ),
        if (_loopStart != null || _loopEnd != null)
          IconButton(
            tooltip: 'Clear Loop Selection',
            icon: Icon(Icons.close, color: scheme.error),
            onPressed: () => _disableLoopClip(clearMarkers: true),
          ),
      ],
    );
  }

  String _formatPreciseTime(Duration d) {
    final mins = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final secs = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    final tenths = ((d.inMilliseconds.remainder(1000)) ~/ 100).toString();
    return '$mins:$secs.$tenths';
  }

  String _formatShortTime(Duration d) {
    final secs = (d.inMilliseconds / 1000.0).toStringAsFixed(1);
    return '${secs}s';
  }
}
