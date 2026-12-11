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
import '../widgets/retro_studio_widgets.dart';
import '../widgets/viseme_avatar.dart';
import '../widgets/viseme_timeline.dart';
import 'export_screen.dart';

/// Synchronized Modern Studio lip-sync preview player powered by `just_audio`.
///
/// Drives the instant-switching Preston Blair mouth preview, Curved Timeline
/// playhead, pill scrollbar, and `floor(time_seconds * fps)` tabular-mono frame
/// readout from a single source of truth: `_player.positionStream`.
/// Supports scrub, `-1/+1` frame-stepping, mute/unmute, `0.5x` slow-mo,
/// `24`/`30` fps switching, and A–B loop selection (`setClip` + `LoopMode.one`).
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
  bool _isMuted = false;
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
    if (_session.durationMs > 0) {
      _fullDuration = Duration(milliseconds: _session.durationMs);
    }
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
      await _player.setVolume(_isMuted ? 0.0 : 1.0);
      if (mounted && loadedDuration != null) {
        setState(() {
          _fullDuration = loadedDuration;
        });
      }

      _durationSub = _player.durationStream.listen((d) {
        if (!mounted || d == null || _isLoopClipActive) return;
        setState(() {
          _fullDuration = d;
        });
      });

      _positionSub = _player.positionStream.listen((rawPos) {
        if (!mounted) return;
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
    final maxMs = max(0, _fullDuration.inMilliseconds);
    Duration clamped = Duration(
      milliseconds: target.inMilliseconds.clamp(0, maxMs),
    );

    if (_audioLoadError == null) {
      if (_isLoopClipActive && _loopStart != null && _loopEnd != null) {
        final inMs = _loopStart!.inMilliseconds;
        final outMs = _loopEnd!.inMilliseconds;
        final clippedMs = clamped.inMilliseconds.clamp(inMs, outMs);
        clamped = Duration(milliseconds: clippedMs);
        await _player.seek(clamped - _loopStart!);
      } else {
        await _player.seek(clamped);
      }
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

  /// Toggles audio mute/unmute while keeping visual mouth sync active.
  Future<void> _toggleMute() async {
    final nextMuted = !_isMuted;
    setState(() {
      _isMuted = nextMuted;
    });
    if (_audioLoadError == null) {
      await _player.setVolume(nextMuted ? 0.0 : 1.0);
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
          SnackBar(content: Text('Could not re-analyze at $newFps fps: $e')),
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
    final primaryInk = DesignTokens.textPrimary(context);
    final mutedInk = DesignTokens.textSecondary(context);
    final hairline = DesignTokens.hairlineColor(context);

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            DesignTokens.screenHorizontalPadding,
            10,
            DesignTokens.screenHorizontalPadding,
            10,
          ),
          child: Column(
            children: [
              // Top Navigation Bar: Tonal Back + Session Name + Segmented FPS + Export.
              Row(
                children: [
                  RetroCircleIconButton(
                    icon: Icons.arrow_back_rounded,
                    tooltip: 'Back to Projects',
                    variant: RetroStyleVariant.peach,
                    onPressed: () => Navigator.maybePop(context),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _session.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.titleMedium?.copyWith(
                            color: primaryInk,
                          ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          '${_session.mouthTrack.length} keys • ${VisemeCatalog.approachShortLabel}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: DesignTokens.monoStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                            color: mutedInk,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  RetroFpsPillSelector(
                    selectedFps: _session.fps,
                    onChanged: _isReanalyzingFps ? null : _changeFps,
                  ),
                  const SizedBox(width: 6),
                  RetroCircleIconButton(
                    icon: Icons.ios_share_rounded,
                    tooltip: 'Export Dope Sheet',
                    variant: RetroStyleVariant.peach,
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ExportScreen(session: _session),
                      ),
                    ),
                  ),
                ],
              ),

              if (_isReanalyzingFps) ...[
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: const LinearProgressIndicator(minHeight: 3),
                ),
              ],

              const SizedBox(height: 12),

              // Studio Readout Card: Tabular-Mono FRAME + Shape Pill on Left, TIME on Right.
              StudioSurfaceCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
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
                            'FRAME',
                            style: DesignTokens.sectionKickerStyle(context),
                          ),
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              Text(
                                _currentFrame.toString().padLeft(3, '0'),
                                style: DesignTokens.monoStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.w700,
                                  color: primaryInk,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Flexible(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: DesignTokens.insetSurface(context),
                                    borderRadius: BorderRadius.circular(
                                      DesignTokens.borderRadiusPill,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Container(
                                        width: 8,
                                        height: 8,
                                        decoration: BoxDecoration(
                                          color: shape.timelineColor,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Flexible(
                                        child: Text(
                                          shape.label,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: textTheme.labelMedium
                                              ?.copyWith(
                                                fontWeight: FontWeight.w600,
                                                color: primaryInk,
                                              ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          'TIME',
                          style: DesignTokens.sectionKickerStyle(context),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _formatStudioClock(_position),
                          style: DesignTokens.monoStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w600,
                            color: primaryInk,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // Center Hero Mouth Art Stage (frameless clean presentation using original PNGs).
              Expanded(
                child: _audioLoadError != null
                    ? Center(
                        child: StudioSurfaceCard(
                          backgroundColor: scheme.errorContainer,
                          padding: const EdgeInsets.all(
                            DesignTokens.spacingMedium,
                          ),
                          child: Text(
                            _audioLoadError!,
                            textAlign: TextAlign.center,
                            style: TextStyle(color: scheme.onErrorContainer),
                          ),
                        ),
                      )
                    : Center(
                        child: VisemeAvatar(
                          shape: shape,
                          size: DesignTokens.playerMouthSize,
                          showBorder: false,
                        ),
                      ),
              ),

              // Precision Studio Orange Scrub Slider.
              SliderTheme(
                data: Theme.of(context).sliderTheme.copyWith(
                  overlayShape: const RoundSliderOverlayShape(
                    overlayRadius: 14,
                  ),
                ),
                child: Slider(
                  value: min(
                    _position.inMilliseconds.toDouble(),
                    max(1.0, _fullDuration.inMilliseconds.toDouble()),
                  ),
                  max: max(1.0, _fullDuration.inMilliseconds.toDouble()),
                  onChanged: (val) =>
                      _seekAbsolute(Duration(milliseconds: val.round())),
                ),
              ),

              // Hero Transport Row: Mute, -1 fr, Studio Orange Play/Pause Circle (white icon), +1 fr, 0.5x Pill.
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  RetroCircleIconButton(
                    icon: _isMuted
                        ? Icons.volume_off_rounded
                        : Icons.volume_up_rounded,
                    tooltip: _isMuted ? 'Unmute Audio' : 'Mute Audio',
                    variant: _isMuted
                        ? RetroStyleVariant.outlined
                        : RetroStyleVariant.peach,
                    onPressed: _toggleMute,
                  ),
                  RetroDoubleChevronButton(
                    isForward: false,
                    tooltip: 'Previous Frame (-1)',
                    subLabel: '-1 fr',
                    onPressed: () => _stepFrames(-1),
                  ),

                  // Primary Vibrant Studio Orange Play / Pause Circle (74x74 dp, crisp white icon).
                  Semantics(
                    button: true,
                    label: _isPlaying ? 'Pause' : 'Play',
                    child: Tooltip(
                      message: _isPlaying ? 'Pause' : 'Play',
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: _togglePlayPause,
                          child: Container(
                            width: 74,
                            height: 74,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: DesignTokens.orangeVibrant,
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: DesignTokens.orangeVibrant.withAlpha(
                                    65,
                                  ),
                                  blurRadius: 16,
                                  offset: const Offset(0, 6),
                                ),
                              ],
                            ),
                            child: Icon(
                              _isPlaying
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                              size: 40,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),

                  RetroDoubleChevronButton(
                    isForward: true,
                    tooltip: 'Next Frame (+1)',
                    subLabel: '+1 fr',
                    onPressed: () => _stepFrames(1),
                  ),

                  // 0.5x Slow-Motion Pill Toggle (>= 48x48 dp, white text on orange when active).
                  Semantics(
                    button: true,
                    selected: _isSlowMo,
                    label: '0.5x Slow Motion',
                    child: Tooltip(
                      message: '0.5x Slow Motion',
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(
                            DesignTokens.borderRadiusPill,
                          ),
                          onTap: _toggleSlowMo,
                          child: Container(
                            constraints: const BoxConstraints(
                              minWidth: 56,
                              minHeight: DesignTokens.minTouchTarget,
                            ),
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: _isSlowMo
                                  ? DesignTokens.orangeVibrant
                                  : DesignTokens.insetSurface(context),
                              borderRadius: BorderRadius.circular(
                                DesignTokens.borderRadiusPill,
                              ),
                              border: Border.all(
                                color: _isSlowMo
                                    ? DesignTokens.orangeVibrant
                                    : hairline,
                                width: 1.0,
                              ),
                            ),
                            child: Text(
                              '0.5x',
                              style: DesignTokens.monoStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: _isSlowMo ? Colors.white : primaryInk,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 6),

              // Compact A–B Loop Pill Controls (`setClip` + `LoopMode.one`).
              _buildLoopSelectionStrip(),

              // Curved Viseme Timeline + Tonal Pill Scrollbar.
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

  /// Renders A–B loop selection pills (`Set A`, `Set B`, `Loop A–B`, and clear).
  Widget _buildLoopSelectionStrip() {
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
        _buildCompactLoopPill(
          label: labelA,
          activeOrange: false,
          hasMarker: _loopStart != null,
          onTap: _setLoopIn,
        ),
        _buildCompactLoopPill(
          label: labelB,
          activeOrange: false,
          hasMarker: _loopEnd != null,
          onTap: _setLoopOutAndEnable,
        ),
        if (hasValidRange)
          _buildCompactLoopPill(
            label: _isLoopClipActive ? 'Loop A–B On' : 'Loop A–B Off',
            activeOrange: _isLoopClipActive,
            hasMarker: true,
            onTap: () {
              if (_isLoopClipActive) {
                _disableLoopClip(clearMarkers: false);
              } else {
                _enableLoopClip(_loopStart!, _loopEnd!);
              }
            },
          ),
        if (_loopStart != null || _loopEnd != null)
          RetroCircleIconButton(
            icon: Icons.close_rounded,
            tooltip: 'Clear Loop Selection',
            variant: RetroStyleVariant.peach,
            onPressed: () => _disableLoopClip(clearMarkers: true),
          ),
      ],
    );
  }

  Widget _buildCompactLoopPill({
    required String label,
    required bool activeOrange,
    required bool hasMarker,
    required VoidCallback onTap,
  }) {
    final primaryInk = DesignTokens.textPrimary(context);
    final mutedInk = DesignTokens.textSecondary(context);
    final hairline = DesignTokens.hairlineColor(context);

    final Color bg;
    final Color fg;
    final Color borderColor;

    if (activeOrange) {
      bg = DesignTokens.orangeVibrant;
      fg = Colors.white;
      borderColor = DesignTokens.orangeVibrant;
    } else if (hasMarker) {
      bg = DesignTokens.softOrangeTint(context);
      fg = DesignTokens.orangeVibrant;
      borderColor = DesignTokens.orangeVibrant.withAlpha(80);
    } else {
      bg = DesignTokens.insetSurface(context);
      fg = mutedInk;
      borderColor = hairline;
    }

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(DesignTokens.borderRadiusPill),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: DesignTokens.minTouchTarget,
          ),
          child: Center(
            widthFactor: 1.0,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(
                  DesignTokens.borderRadiusPill,
                ),
                border: Border.all(color: borderColor, width: 1.0),
              ),
              child: Text(
                label,
                style: TextStyle(
                  fontFamily: DesignTokens.sansFontFamily,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: hasMarker || activeOrange ? fg : primaryInk,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Formats playback time in clean tabular-mono `00:34.59` (`mm:ss.cs`).
  String _formatStudioClock(Duration d) {
    final mins = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final secs = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    final centis = ((d.inMilliseconds.remainder(1000)) ~/ 10)
        .toString()
        .padLeft(2, '0');
    return '$mins:$secs.$centis';
  }

  String _formatShortTime(Duration d) {
    final secs = (d.inMilliseconds / 1000.0).toStringAsFixed(1);
    return '${secs}s';
  }
}
