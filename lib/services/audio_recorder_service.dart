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
/// persistent WAV capture in app documents storage, and live dBFS metering.
class AudioRecorderService {
  final AudioRecorder _recorder = AudioRecorder();
  final StreamController<double> _liveDbController =
      StreamController<double>.broadcast();
  StreamSubscription<Amplitude>? _amplitudeSub;
  final List<double> _recordedAmplitudes = [];
  String? _activePath;
  DateTime? _startedAt;

  /// Broadcasts live dBFS readings (~33 ms interval) for the recording meter UI.
  Stream<double> get liveAmplitudeStream => _liveDbController.stream;

  /// Requests Android `RECORD_AUDIO` runtime permission and classifies the result.
  Future<MicPermissionResult> requestPermission() async {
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

    // Store recordings inside app-owned documents storage (not temp cache) so
    // saved sessions reopen reliably across app restarts.
    final docsDir = await getApplicationDocumentsDirectory();
    final recordingsDir = Directory('${docsDir.path}/recordings');
    if (!await recordingsDir.exists()) {
      await recordingsDir.create(recursive: true);
    }

    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final path = '${recordingsDir.path}/rec_$timestamp.wav';

    _recordedAmplitudes.clear();
    _activePath = path;
    _startedAt = DateTime.now();

    await _recorder.start(
      const RecordConfig(
        encoder: AudioEncoder.wav,
        sampleRate: 44100,
        numChannels: 1,
      ),
      path: path,
    );

    await _amplitudeSub?.cancel();
    _amplitudeSub = _recorder
        .onAmplitudeChanged(const Duration(milliseconds: 33))
        .listen((amp) {
          final clamped = amp.current.clamp(-100.0, 0.0);
          _recordedAmplitudes.add(clamped);
          if (!_liveDbController.isClosed) {
            _liveDbController.add(clamped);
          }
        });

    return path;
  }

  /// Stops the active recording and returns the saved WAV file path and captured metrics.
  Future<RecordedClipResult> stopRecording() async {
    await _amplitudeSub?.cancel();
    _amplitudeSub = null;

    final stoppedPath = await _recorder.stop();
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

  /// Releases native recorder resources and cancels active streams.
  Future<void> dispose() async {
    await _amplitudeSub?.cancel();
    await _liveDbController.close();
    await _recorder.dispose();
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
