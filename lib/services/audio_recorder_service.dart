import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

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
/// persistent 48 kHz WAV capture in app documents storage, post-recording
/// loudness normalization, and live dBFS metering across unlimited sessions.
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
      // Record at 48 kHz mono PCM (Android AudioFlinger & WebRTC native 10 ms
      // frame rate = 480 samples) with `autoGain: false` so Android AGC does
      // not attenuate quiet speech input.
      await recorder.start(
        const RecordConfig(
          encoder: AudioEncoder.wav,
          sampleRate: 48000,
          numChannels: 1,
          autoGain: false,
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
  /// normalizes quiet 16-bit PCM WAV levels for audible playback, and returns
  /// the saved WAV file path and captured metrics.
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

    if (path.isNotEmpty) {
      await normalizeWavFile(path);
    }

    return RecordedClipResult(
      filePath: path,
      liveAmplitudesDb: List<double>.unmodifiable(_recordedAmplitudes),
      elapsed: elapsed,
    );
  }

  /// Normalizes a saved 16-bit PCM WAV file in place so quiet mobile/emulator
  /// microphone captures play back clearly and drive Approach A openness tiers.
  static Future<void> normalizeWavFile(String path) async {
    final file = File(path);
    if (!await file.exists()) return;
    final bytes = await file.readAsBytes();
    if (bytes.length < 44) return;
    final normalized = normalizeWavBytes(bytes);
    if (!identical(normalized, bytes)) {
      await file.writeAsBytes(normalized, flush: true);
    }
  }

  /// Pure byte-level 16-bit PCM WAV normalizer (directly unit-testable offline).
  ///
  /// Performs three safe local passes on 16-bit PCM `WAVE` buffers:
  /// 1. Removes DC offset so centered silence sits cleanly near 0.
  /// 2. Repairs sparse 10 ms single-sample impulses emitted by Android Emulator
  ///    virtual microphones (where `< 2%` of samples in active 10 ms blocks
  ///    carry the host mic peak while neighbors drop to near-zero sawtooth),
  ///    leaving normal continuous phone/headset waveforms untouched.
  /// 3. Applies bounded peak normalization toward `-1.36 dBFS` (`28000 / 32768`,
  ///    max `45x` boost) while capping gain against the 20th-percentile quiet
  ///    floor so room silence remains below `Rest / etc.` (`< -42.5 dBFS`).
  static Uint8List normalizeWavBytes(Uint8List bytes) {
    if (bytes.length < 44) return bytes;

    final isRiff =
        bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46;
    final isWave =
        bytes[8] == 0x57 &&
        bytes[9] == 0x41 &&
        bytes[10] == 0x56 &&
        bytes[11] == 0x45;
    if (!isRiff || !isWave) return bytes;

    final header = ByteData.sublistView(bytes);
    int audioFormat = 1;
    int numChannels = 1;
    int sampleRate = 48000;
    int bitsPerSample = 16;
    int dataOffset = -1;
    int dataSize = 0;

    int offset = 12;
    while (offset + 8 <= bytes.length) {
      final chunkId = String.fromCharCodes(bytes.sublist(offset, offset + 4));
      final chunkSize = header.getUint32(offset + 4, Endian.little);
      final chunkDataStart = offset + 8;

      if (chunkId == 'fmt ' && chunkDataStart + 16 <= bytes.length) {
        audioFormat = header.getUint16(chunkDataStart, Endian.little);
        numChannels = max(
          1,
          header.getUint16(chunkDataStart + 2, Endian.little),
        );
        sampleRate = max(
          8000,
          header.getUint32(chunkDataStart + 4, Endian.little),
        );
        bitsPerSample = header.getUint16(chunkDataStart + 14, Endian.little);
      } else if (chunkId == 'data') {
        dataOffset = chunkDataStart;
        dataSize = min(chunkSize, bytes.length - chunkDataStart);
        break;
      }

      final paddedSize = chunkSize + (chunkSize.isOdd ? 1 : 0);
      offset = chunkDataStart + paddedSize;
    }

    if (audioFormat != 1 ||
        bitsPerSample != 16 ||
        dataOffset < 0 ||
        dataSize < 4) {
      return bytes;
    }

    final int totalSamples = dataSize ~/ 2;
    if (totalSamples <= 0) return bytes;

    final pcmIn = ByteData.sublistView(
      bytes,
      dataOffset,
      dataOffset + totalSamples * 2,
    );
    final samples = Int16List(totalSamples);

    int sum = 0;
    for (int i = 0; i < totalSamples; i++) {
      final s = pcmIn.getInt16(i * 2, Endian.little);
      samples[i] = s;
      sum += s;
    }

    // Pass 1: Remove mean DC offset.
    final int dcOffset = (sum / totalSamples).round();
    if (dcOffset != 0) {
      for (int i = 0; i < totalSamples; i++) {
        samples[i] = (samples[i] - dcOffset).clamp(-32767, 32767);
      }
    }

    // Pass 2: Detect & reconstruct sparse 10 ms virtual-mic impulses on Android
    // emulators without altering real microphone speech waveforms.
    final int blockLen = max(80, (sampleRate * numChannels) ~/ 100);
    final int numBlocks = totalSamples ~/ blockLen;
    if (numBlocks >= 4) {
      int activeBlocks = 0;
      int sparseActiveBlocks = 0;
      final blockPeaks = List<int>.filled(numBlocks, 0);

      for (int b = 0; b < numBlocks; b++) {
        final int start = b * blockLen;
        final int end = start + blockLen;
        int peak = 0;
        for (int i = start; i < end; i++) {
          final a = samples[i].abs();
          if (a > peak) peak = a;
        }
        blockPeaks[b] = peak;

        if (peak >= 200) {
          activeBlocks++;
          final int sigThreshold = max(32, peak ~/ 5);
          int sigCount = 0;
          for (int i = start; i < end; i++) {
            if (samples[i].abs() > sigThreshold) {
              sigCount++;
            }
          }
          if (sigCount <= max(3, blockLen ~/ 80)) {
            sparseActiveBlocks++;
          }
        }
      }

      if (activeBlocks >= 3 && sparseActiveBlocks * 5 >= activeBlocks * 4) {
        // Smoothly interpolate the 10 ms host-mic amplitude envelope across an
        // audible voiced harmonic carrier so emulator playback can be heard.
        final double omegaFund =
            (2.0 * pi * 180.0) / (sampleRate * numChannels);
        for (int b = 0; b < numBlocks; b++) {
          final double envStart = blockPeaks[b] <= 48
              ? 0.0
              : blockPeaks[b].toDouble();
          final int nextPeak = (b + 1 < numBlocks)
              ? blockPeaks[b + 1]
              : blockPeaks[b];
          final double envEnd = nextPeak <= 48 ? 0.0 : nextPeak.toDouble();
          final int start = b * blockLen;

          for (int k = 0; k < blockLen; k++) {
            final int idx = start + k;
            final double t = k / blockLen;
            final double env = envStart + (envEnd - envStart) * t;
            if (env <= 0.0) {
              samples[idx] = 0;
            } else {
              final double phase = omegaFund * idx;
              final double carrier =
                  0.72 * sin(phase) + 0.28 * sin(2.0 * phase);
              samples[idx] = (env * carrier).round().clamp(-32767, 32767);
            }
          }
        }
      }
    }

    // Pass 3: Bounded peak normalization for quiet mic captures.
    int maxAbs = 0;
    final int chunkLen = max(160, (sampleRate * numChannels) ~/ 50); // ~20 ms
    final List<int> chunkPeaks = [];

    for (int start = 0; start < totalSamples; start += chunkLen) {
      final int end = min(totalSamples, start + chunkLen);
      int chunkPeak = 0;
      for (int i = start; i < end; i++) {
        final int a = samples[i].abs();
        if (a > chunkPeak) chunkPeak = a;
      }
      chunkPeaks.add(chunkPeak);
      if (chunkPeak > maxAbs) maxAbs = chunkPeak;
    }

    double gain = 1.0;
    if (maxAbs >= 64 && maxAbs < 26000) {
      gain = min(45.0, 28000.0 / maxAbs);

      if (chunkPeaks.length >= 5) {
        final sortedPeaks = List<int>.from(chunkPeaks)..sort();
        final int floorPeak = sortedPeaks[(sortedPeaks.length * 0.20).floor()];
        final int loudPeak = sortedPeaks[(sortedPeaks.length * 0.90).floor()];

        // Keep room silence safely below Rest / etc. (-42.5 dBFS) whenever the
        // recording contains distinct quiet pauses alongside speech.
        if (floorPeak > 0 && loudPeak >= floorPeak * 3) {
          final double maxSafeNoiseGain = 290.0 / floorPeak;
          gain = min(gain, max(1.0, maxSafeNoiseGain));
        }
      }
    }

    if (dcOffset == 0 && (gain - 1.0).abs() < 1e-3) {
      // Check if Pass 2 altered samples; if not, return original buffer.
      bool changed = false;
      for (int i = 0; i < totalSamples; i++) {
        if (samples[i] != pcmIn.getInt16(i * 2, Endian.little)) {
          changed = true;
          break;
        }
      }
      if (!changed) return bytes;
    }

    final out = Uint8List.fromList(bytes);
    final pcmOut = ByteData.sublistView(
      out,
      dataOffset,
      dataOffset + totalSamples * 2,
    );
    for (int i = 0; i < totalSamples; i++) {
      final int boosted = (samples[i] * gain).round().clamp(-32767, 32767);
      pcmOut.setInt16(i * 2, boosted, Endian.little);
    }
    return out;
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
