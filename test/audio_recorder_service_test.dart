import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:lipsync_assistant/services/amplitude_analyzer_service.dart';
import 'package:lipsync_assistant/services/audio_recorder_service.dart';
import 'package:record/record.dart';

/// Builds a 16-bit mono PCM WAV byte buffer for offline recorder/normalizer tests.
Uint8List _buildMonoPcm16Wav({
  required int sampleRate,
  required List<int> samples,
}) {
  final int dataBytes = samples.length * 2;
  final buffer = ByteData(44 + dataBytes);

  buffer.setUint8(0, 0x52); // R
  buffer.setUint8(1, 0x49); // I
  buffer.setUint8(2, 0x46); // F
  buffer.setUint8(3, 0x46); // F
  buffer.setUint32(4, 36 + dataBytes, Endian.little);
  buffer.setUint8(8, 0x57); // W
  buffer.setUint8(9, 0x41); // A
  buffer.setUint8(10, 0x56); // V
  buffer.setUint8(11, 0x45); // E

  buffer.setUint8(12, 0x66); // f
  buffer.setUint8(13, 0x6D); // m
  buffer.setUint8(14, 0x74); // t
  buffer.setUint8(15, 0x20); // ' '
  buffer.setUint32(16, 16, Endian.little);
  buffer.setUint16(20, 1, Endian.little);
  buffer.setUint16(22, 1, Endian.little);
  buffer.setUint32(24, sampleRate, Endian.little);
  buffer.setUint32(28, sampleRate * 2, Endian.little);
  buffer.setUint16(32, 2, Endian.little);
  buffer.setUint16(34, 16, Endian.little);

  buffer.setUint8(36, 0x64); // d
  buffer.setUint8(37, 0x61); // a
  buffer.setUint8(38, 0x74); // t
  buffer.setUint8(39, 0x61); // a
  buffer.setUint32(40, dataBytes, Endian.little);

  for (int i = 0; i < samples.length; i++) {
    buffer.setInt16(44 + i * 2, samples[i].clamp(-32768, 32767), Endian.little);
  }
  return buffer.buffer.asUint8List();
}

/// Fake [AudioRecorder] reproducing `package:record`'s lazy single-subscription
/// `onAmplitudeChanged` trap and verifying clean per-session disposal.
class _FakeAudioRecorder implements AudioRecorder {
  StreamController<Amplitude>? _singleSubController;
  final bool failOnStart;
  bool started = false;
  bool stopped = false;
  bool disposed = false;
  String? activePath;
  RecordConfig? lastConfig;
  int pollTick = 0;

  _FakeAudioRecorder({this.failOnStart = false});

  @override
  Future<void> start(RecordConfig config, {required String path}) async {
    if (disposed) {
      throw StateError('Cannot start a disposed AudioRecorder');
    }
    if (failOnStart) {
      throw StateError('Simulated native recorder startup error');
    }
    started = true;
    lastConfig = config;
    activePath = path;

    // Write a quiet 48 kHz mono WAV clip (silence -> speech -> silence).
    const int sr = 48000;
    final samples = <int>[
      ...List<int>.filled(4800, 4),
      ...List<int>.generate(
        9600,
        (i) => (sin(2 * pi * 220 * i / sr) * 1400).round(),
      ),
      ...List<int>.filled(4800, -4),
    ];
    await File(path)
        .writeAsBytes(_buildMonoPcm16Wav(sampleRate: sr, samples: samples));
  }

  @override
  Stream<Amplitude> onAmplitudeChanged(Duration interval) {
    // Mirrors `record`'s lazy single-subscription StreamController behavior.
    _singleSubController ??= StreamController<Amplitude>();
    return _singleSubController!.stream;
  }

  @override
  Future<Amplitude> getAmplitude() async {
    pollTick++;
    final double currentDb = pollTick.isEven ? -18.0 : -32.0;
    return Amplitude(current: currentDb, max: -12.0);
  }

  @override
  Future<String?> stop() async {
    stopped = true;
    return activePath;
  }

  @override
  Future<void> dispose() async {
    disposed = true;
    if (_singleSubController != null && _singleSubController!.hasListener) {
      await _singleSubController!.close();
    }
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('AudioRecorderService Multi-Session & Normalization Tests', () {
    late Directory tempDocsDir;

    setUp(() async {
      tempDocsDir = await Directory.systemTemp.createTemp('lipsync_rec_test_');
    });

    tearDown(() async {
      if (await tempDocsDir.exists()) {
        await tempDocsDir.delete(recursive: true);
      }
    });

    test('Supports repeated start/stop recording takes without Stream Bad state', () async {
      final createdRecorders = <_FakeAudioRecorder>[];
      final service = AudioRecorderService(
        recorderFactory: () {
          final fake = _FakeAudioRecorder();
          createdRecorders.add(fake);
          return fake;
        },
        permissionRequester: () async => MicPermissionResult.granted,
        documentsDirProvider: () async => tempDocsDir,
      );

      final receivedLiveDb = <double>[];
      final sub = service.liveAmplitudeStream.listen(receivedLiveDb.add);

      // Run three consecutive takes (including deleting the first take's file,
      // matching the exact user bug reproduction steps).
      for (int take = 0; take < 3; take++) {
        final path = await service.startRecording(hasConsent: true);
        expect(createdRecorders.last.lastConfig?.sampleRate, 48000);
        await Future<void>.delayed(const Duration(milliseconds: 90));
        final result = await service.stopRecording();

        expect(result.filePath, path);
        expect(await File(result.filePath).exists(), isTrue);
        expect(createdRecorders[take].stopped, isTrue);
        expect(createdRecorders[take].disposed, isTrue);

        if (take == 0) {
          await File(result.filePath).delete();
        }
        // Avoid identical millisecond timestamps across fast loop iterations.
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }

      expect(createdRecorders.length, 3);
      expect(receivedLiveDb, isNotEmpty);

      await sub.cancel();
      await service.dispose();
    });

    test('Cleans up failed recorder startup and succeeds on next recording attempt', () async {
      int attempt = 0;
      final created = <_FakeAudioRecorder>[];
      final service = AudioRecorderService(
        recorderFactory: () {
          attempt++;
          final fake = _FakeAudioRecorder(failOnStart: attempt == 1);
          created.add(fake);
          return fake;
        },
        permissionRequester: () async => MicPermissionResult.granted,
        documentsDirProvider: () async => tempDocsDir,
      );

      await expectLater(
        () => service.startRecording(hasConsent: true),
        throwsA(isA<StateError>()),
      );
      expect(created.first.disposed, isTrue);

      // Next recording attempt must succeed cleanly.
      final path = await service.startRecording(hasConsent: true);
      final clip = await service.stopRecording();
      expect(clip.filePath, path);
      expect(created.last.disposed, isTrue);

      await service.dispose();
    });

    test('normalizeWavBytes boosts quiet speech to audible peak while keeping pauses in Rest', () {
      const int sr = 48000;
      // 150 ms room floor (±6) -> 200 ms quiet vowel (±1200, -28.7 dBFS) -> 150 ms floor (±6)
      final samples = <int>[
        ...List<int>.generate(7200, (i) => (i % 4 == 0) ? 6 : -6),
        ...List<int>.generate(
          9600,
          (i) => (sin(2 * pi * 200 * i / sr) * 1200).round(),
        ),
        ...List<int>.generate(7200, (i) => (i % 4 == 0) ? 6 : -6),
      ];

      final rawWav = _buildMonoPcm16Wav(sampleRate: sr, samples: samples);
      final normalizedWav = AudioRecorderService.normalizeWavBytes(rawWav);

      final parsed = AmplitudeAnalyzerService.extractWavDataFromBytes(
        normalizedWav,
      );
      final keys = AmplitudeAnalyzerService.analyzeAmplitudes(
        amplitudesDb: parsed.amplitudesDb,
        fps: 24,
      );

      // Silence stays Rest / etc., and the boosted vowel opens to wide_ai / o.
      expect(keys.first.visemeId, 'rest');
      expect(
        keys.any((k) => k.visemeId == 'wide_ai' || k.visemeId == 'o'),
        isTrue,
      );
    });

    test('normalizeWavBytes repairs sparse 10 ms emulator virtual-mic impulses into audible speech', () {
      const int sr = 48000;
      final samples = List<int>.filled(28800, 0); // 600 ms at 48 kHz

      // Quiet sawtooth baseline (±8) across all samples.
      for (int i = 0; i < samples.length; i++) {
        samples[i] = ((i % 17) - 8);
      }
      // Inject single-sample host-mic peaks every 480 samples (10 ms) between
      // 200 ms..450 ms (frames 4..10 at 24 fps, shifting to frame 2 with
      // 2-frame anticipation), reproducing the Android Emulator virtual-mic quirk.
      for (int block = 20; block < 45; block++) {
        samples[block * 480] = 1800;
      }

      final sparseWav = _buildMonoPcm16Wav(sampleRate: sr, samples: samples);
      final repairedWav = AudioRecorderService.normalizeWavBytes(sparseWav);
      final parsed = AmplitudeAnalyzerService.extractWavDataFromBytes(
        repairedWav,
        autoCalibrateQuietClips: false,
      );
      final keys = AmplitudeAnalyzerService.analyzeAmplitudes(
        amplitudesDb: parsed.amplitudesDb,
        fps: 24,
      );

      // Repaired WAV now has genuine audible RMS energy (> -12 dBFS) during
      // speech blocks while leading/trailing pauses stay at Rest / etc.
      expect(parsed.amplitudesDb.reduce(max), greaterThan(-12.0));
      expect(keys.first.visemeId, 'rest');
      expect(keys.last.visemeId, 'rest');
      expect(keys.any((k) => k.visemeId != 'rest'), isTrue);
    });
  });
}
