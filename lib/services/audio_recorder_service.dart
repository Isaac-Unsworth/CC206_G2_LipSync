import 'dart:async';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';

/// Categorized result of an Android microphone permission check.
enum MicPermissionResult { granted, denied, permanentlyDenied }

/// Captured output returned when a WAV recording finishes.
class RecordedClipResult {
  final String filePath;
  final List<double> liveAmplitudesDb;
  final Duration elapsed;

  const RecordedClipResult({
    required this.filePath,
    required this.liveAmplitudesDb,
    required this.elapsed,
  });
}

/// Manages speaker-consent verification, Android `RECORD_AUDIO` permissions,
/// lossless 48 kHz 16-bit PCM WAV capture in app documents storage, and live
/// dBFS metering across unlimited sessions.
///
/// Audio fidelity guarantee:
/// - Recordings are captured directly as uncompressed 16-bit PCM WAV
///   (`AudioEncoder.wav`) with hardware AGC/AEC/NS disabled (`autoGain: false`,
///   `echoCancel: false`, `noiseSuppress: false`) and are NEVER re-encoded,
///   compressed, or rewritten on disk after recording stops.
/// - All DC-offset removal, rumble filtering, and quiet-voice calibration are
///   performed read-only in memory by [AmplitudeAnalyzerService] so playback
///   always preserves the recorder's exact voice with zero quality loss.
///
/// Lifecycle design notes:
/// - `package:record`'s `AudioRecorder.onAmplitudeChanged()` internally creates
///   a single-subscription `StreamController` per `AudioRecorder` instance.
///   Reusing one `AudioRecorder` or re-subscribing to `onAmplitudeChanged()` on
///   a second take throws `Bad state: Stream has already been listened to`.
/// - To guarantee reliable multi-take recording, each `startRecording()` creates
///   a fresh [AudioRecorder] instance, polls `getAmplitude()` directly via a
///   33 ms [Timer.periodic] into our own broadcast [_liveDbController], and
///   disposes the native recorder immediately on stop or startup error.
class AudioRecorderService {
  final AudioRecorder Function() _recorderFactory;
  final Future<MicPermissionResult> Function() _permissionRequester;
  final Future<Directory> Function() _documentsDirProvider;

  AudioRecorder? _recorder;
  Timer? _amplitudePollTimer;
  bool _isPollingAmplitude = false;

  final StreamController<double> _liveDbController =
      StreamController<double>.broadcast();
  final List<double> _recordedAmplitudes = [];
  String? _activePath;
  DateTime? _startedAt;

  AudioRecorderService({
    AudioRecorder Function()? recorderFactory,
    Future<MicPermissionResult> Function()? permissionRequester,
    Future<Directory> Function()? documentsDirProvider,
  }) : _recorderFactory = recorderFactory ?? AudioRecorder.new,
       _permissionRequester = permissionRequester ?? _requestPlatformPermission,
       _documentsDirProvider =
           documentsDirProvider ?? getApplicationDocumentsDirectory;

  /// Broadcasts live dBFS readings (~33 ms interval) for the recording meter UI.
  Stream<double> get liveAmplitudeStream => _liveDbController.stream;

  /// Requests Android `RECORD_AUDIO` runtime permission and classifies the result.
  Future<MicPermissionResult> requestPermission() {
    return _permissionRequester();
  }

  static Future<MicPermissionResult> _requestPlatformPermission() async {
    final status = await Permission.microphone.request();
    if (status.isGranted) {
      return MicPermissionResult.granted;
    }
    if (status.isPermanentlyDenied || status.isRestricted) {
      return MicPermissionResult.permanentlyDenied;
    }
    return MicPermissionResult.denied;
  }

  /// Opens the Android system settings page so the user can re-enable microphone access.
  Future<bool> openSystemAppSettings() {
    return openAppSettings();
  }

  /// Starts a local 16-bit PCM WAV recording inside `getApplicationDocumentsDirectory()`.
  ///
  /// Requires explicit in-app speaker consent (`hasConsent == true`) AND granted
  /// Android microphone permission before opening the audio stream.
  Future<String> startRecording({required bool hasConsent}) async {
    if (!hasConsent) {
      throw StateError(
        'Please confirm speaker consent before starting a recording.',
      );
    }

    final permResult = await requestPermission();
    if (permResult == MicPermissionResult.permanentlyDenied) {
      throw const MicPermissionException(
        'Microphone permission is permanently denied. Tap "App Settings" to enable it.',
        permanentlyDenied: true,
      );
    }
    if (permResult != MicPermissionResult.granted) {
      throw const MicPermissionException(
        'Microphone permission was denied. Recording requires microphone access.',
        permanentlyDenied: false,
      );
    }

    // Clean up any lingering session before opening a fresh native recorder.
    await _cleanupActiveRecorder(stopFirst: true);

    // Store recordings inside app-owned documents storage (not temp cache) so
    // saved sessions reopen reliably across app restarts.
    final docsDir = await _documentsDirProvider();
    final recordingsDir = Directory('${docsDir.path}/recordings');
    if (!await recordingsDir.exists()) {
      await recordingsDir.create(recursive: true);
    }

    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final path = '${recordingsDir.path}/rec_$timestamp.wav';

    _recordedAmplitudes.clear();
    _activePath = path;
    _startedAt = DateTime.now();

    final recorder = _recorderFactory();
    _recorder = recorder;

    try {
      // Capture uncompressed 48 kHz mono 16-bit PCM WAV directly from the
      // Android microphone (`AudioRecord` passthrough) with hardware AGC,
      // echo cancellation, and noise suppression disabled so the speaker's
      // recorded voice is preserved with zero compression or quality loss.
      // CUSTOMIZE: Change `sampleRate` (e.g. 44100 or 48000) or `numChannels`
      // if targeting specific studio hardware requirements.
      await recorder.start(
        const RecordConfig(
          encoder: AudioEncoder.wav,
          sampleRate: 48000,
          numChannels: 1,
          autoGain: false,
          echoCancel: false,
          noiseSuppress: false,
          androidConfig: AndroidRecordConfig(
            audioSource: AndroidAudioSource.mic,
          ),
        ),
        path: path,
      );

      _startAmplitudePolling(recorder);
      return path;
    } catch (_) {
      await _cleanupActiveRecorder(stopFirst: true);
      _activePath = null;
      _startedAt = null;
      final partialFile = File(path);
      if (await partialFile.exists()) {
        try {
          await partialFile.delete();
        } catch (_) {}
      }
      rethrow;
    }
  }

  /// Polls `recorder.getAmplitude()` every ~33 ms into [_liveDbController]
  /// without ever touching `record`'s single-subscription `onAmplitudeChanged`.
  void _startAmplitudePolling(AudioRecorder recorder) {
    _amplitudePollTimer?.cancel();
    _isPollingAmplitude = false;
    _amplitudePollTimer = Timer.periodic(const Duration(milliseconds: 33), (
      _,
    ) async {
      if (_isPollingAmplitude || !identical(_recorder, recorder)) return;
      _isPollingAmplitude = true;
      try {
        final amp = await recorder.getAmplitude();
        if (!identical(_recorder, recorder)) return;
        final rawDb = amp.current.isFinite ? amp.current : -100.0;
        final clamped = rawDb.clamp(-100.0, 0.0);
        _recordedAmplitudes.add(clamped);
        if (!_liveDbController.isClosed) {
          _liveDbController.add(clamped);
        }
      } catch (_) {
        // Ignore transient native polling races while stopping the recorder.
      } finally {
        _isPollingAmplitude = false;
      }
    });
  }

  /// Stops the active recording, releases native `AudioRecord` resources,
  /// and returns the untouched lossless WAV file path and captured metrics.
  ///
  /// The saved `.wav` file is never compressed, gain-boosted, synthesized, or
  /// overwritten on disk—all loudness analysis runs read-only in memory inside
  /// `AmplitudeAnalyzerService`.
  Future<RecordedClipResult> stopRecording() async {
    _amplitudePollTimer?.cancel();
    _amplitudePollTimer = null;
    _isPollingAmplitude = false;

    final recorder = _recorder;
    _recorder = null;

    String? stoppedPath;
    if (recorder != null) {
      try {
        stoppedPath = await recorder.stop();
      } finally {
        try {
          await recorder.dispose();
        } catch (_) {}
      }
    }

    final path = stoppedPath ?? _activePath ?? '';
    final elapsed = _startedAt != null
        ? DateTime.now().difference(_startedAt!)
        : Duration.zero;

    _activePath = null;
    _startedAt = null;

    return RecordedClipResult(
      filePath: path,
      liveAmplitudesDb: List<double>.unmodifiable(_recordedAmplitudes),
      elapsed: elapsed,
    );
  }

  Future<void> _cleanupActiveRecorder({required bool stopFirst}) async {
    _amplitudePollTimer?.cancel();
    _amplitudePollTimer = null;
    _isPollingAmplitude = false;

    final recorder = _recorder;
    _recorder = null;
    if (recorder == null) return;

    if (stopFirst) {
      try {
        await recorder.stop();
      } catch (_) {}
    }
    try {
      await recorder.dispose();
    } catch (_) {}
  }

  /// Releases native recorder resources and closes the broadcast meter stream.
  Future<void> dispose() async {
    await _cleanupActiveRecorder(stopFirst: true);
    await _liveDbController.close();
  }
}

/// Typed exception carrying whether Android blocked further permission prompts.
class MicPermissionException implements Exception {
  final String message;
  final bool permanentlyDenied;

  const MicPermissionException(this.message, {required this.permanentlyDenied});

  @override
  String toString() => message;
}
