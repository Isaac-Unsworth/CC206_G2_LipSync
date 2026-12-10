import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:lipsync_assistant/services/amplitude_analyzer_service.dart';

/// Builds a minimal in-memory 16-bit mono PCM WAV byte buffer for offline tests.
Uint8List _buildTestWavBytes({
  required int sampleRate,
  required List<int> samples,
}) {
  final int dataBytes = samples.length * 2;
  final buffer = ByteData(44 + dataBytes);

  // RIFF header
  buffer.setUint8(0, 0x52); // R
  buffer.setUint8(1, 0x49); // I
  buffer.setUint8(2, 0x46); // F
  buffer.setUint8(3, 0x46); // F
  buffer.setUint32(4, 36 + dataBytes, Endian.little);
  buffer.setUint8(8, 0x57); // W
  buffer.setUint8(9, 0x41); // A
  buffer.setUint8(10, 0x56); // V
  buffer.setUint8(11, 0x45); // E

  // fmt chunk (16-bit mono PCM)
  buffer.setUint8(12, 0x66); // f
  buffer.setUint8(13, 0x6D); // m
  buffer.setUint8(14, 0x74); // t
  buffer.setUint8(15, 0x20); // ' '
  buffer.setUint32(16, 16, Endian.little);
  buffer.setUint16(20, 1, Endian.little); // PCM
  buffer.setUint16(22, 1, Endian.little); // 1 channel
  buffer.setUint32(24, sampleRate, Endian.little);
  buffer.setUint32(28, sampleRate * 2, Endian.little);
  buffer.setUint16(32, 2, Endian.little);
  buffer.setUint16(34, 16, Endian.little);

  // data chunk
  buffer.setUint8(36, 0x64); // d
  buffer.setUint8(37, 0x61); // a
  buffer.setUint8(38, 0x74); // t
  buffer.setUint8(39, 0x61); // a
  buffer.setUint32(40, dataBytes, Endian.little);

  for (int i = 0; i < samples.length; i++) {
    buffer.setInt16(44 + i * 2, samples[i], Endian.little);
  }
  return buffer.buffer.asUint8List();
}

void main() {
  group('Frame Math & Lookup Tests', () {
    test('frameForPosition implements floor(time_seconds * fps)', () {
      expect(AmplitudeAnalyzerService.frameForPosition(Duration.zero, 24), 0);
      // 41 ms at 24 fps = 0.984 -> floor is frame 0
      expect(
        AmplitudeAnalyzerService.frameForPosition(
          const Duration(milliseconds: 41),
          24,
        ),
        0,
      );
      // 42 ms at 24 fps = 1.008 -> floor is frame 1
      expect(
        AmplitudeAnalyzerService.frameForPosition(
          const Duration(milliseconds: 42),
          24,
        ),
        1,
      );
      // 1.5 seconds at 30 fps = frame 45
      expect(
        AmplitudeAnalyzerService.frameForPosition(
          const Duration(milliseconds: 1500),
          30,
        ),
        45,
      );
    });
  });

  group('Approach A Amplitude Analyzer Tests', () {
    test('Maps dBFS openness tiers (rest, e, o, wide_ai) accurately', () {
      // 1 sample per frame at 25 fps with 40 ms sample windows.
      final List<double> dbAmps = [
        -80, // level 0.0 -> rest (frame 0)
        -40, // level 0.20 -> e (frame 1)
        -25, // level 0.50 -> o (frame 2)
        -5, // level 0.90 -> wide_ai (frame 3)
        -2, // level 0.96 -> wide_ai (frame 4, compressed into frame 3)
      ];

      final keys = AmplitudeAnalyzerService.analyzeAmplitudes(
        amplitudesDb: dbAmps,
        fps: 25,
        sampleRateMs: 40.0,
        holdFrames: 1,
        anticipationFrames: 0,
      );

      expect(keys.map((k) => k.visemeId).toList(), [
        'rest',
        'e',
        'o',
        'wide_ai',
      ]);
      expect(keys.map((k) => k.frame).toList(), [0, 1, 2, 3]);
    });

    test('>= 2-frame hold smoothing filters out 1-frame flapping', () {
      final List<double> dbAmps = [
        0,
        0,
        0, // wide_ai (frames 0, 1, 2)
        -100, // 1-frame rest dip at frame 3 -> absorbed by 2-frame hold
        0,
        0, // wide_ai (frames 4, 5)
      ];

      final keys = AmplitudeAnalyzerService.analyzeAmplitudes(
        amplitudesDb: dbAmps,
        fps: 25,
        sampleRateMs: 40.0,
        holdFrames: 2,
        anticipationFrames: 0,
      );

      expect(keys.length, 1);
      expect(keys.first.frame, 0);
      expect(keys.first.visemeId, 'wide_ai');
    });

    test(
      'Anticipation shifts keys earlier and deduplicates frame-0 collisions',
      () {
        final List<double> dbAmps = [
          -100,
          -100, // rest at frames 0..1
          0,
          0,
          0, // wide_ai starting raw at frame 2 -> shifts by 2 onto frame 0
        ];

        final keys = AmplitudeAnalyzerService.analyzeAmplitudes(
          amplitudesDb: dbAmps,
          fps: 25,
          sampleRateMs: 40.0,
          holdFrames: 2,
          anticipationFrames: 2,
        );

        // Frame 0 collision must not leave two keys at frame 0.
        expect(keys.length, 1);
        expect(keys.first.frame, 0);
        expect(keys.first.visemeId, 'wide_ai');
      },
    );

    test('WAV PCM byte parser extracts silence and loud sine wave dBFS', () {
      const int sampleRate = 16000;
      final List<int> samples = [
        // 50 ms of silence (800 samples)
        ...List<int>.filled(800, 0),
        // 50 ms of full-scale 440 Hz tone (800 samples)
        ...List<int>.generate(
          800,
          (i) => (sin(2 * pi * 440 * i / sampleRate) * 30000).round(),
        ),
      ];

      final wavBytes = _buildTestWavBytes(
        sampleRate: sampleRate,
        samples: samples,
      );
      final parsed = AmplitudeAnalyzerService.extractWavDataFromBytes(
        wavBytes,
        windowMs: 50.0,
      );

      expect(parsed.sampleRate, sampleRate);
      expect(parsed.durationMs, 100);
      expect(parsed.amplitudesDb.length, 2);
      expect(parsed.amplitudesDb[0], lessThan(-90));
      expect(parsed.amplitudesDb[1], greaterThan(-10));
    });

    test('Auto-calibrates quiet imported speech WAV across openness tiers without amplifying flat hum', () {
      const int sampleRate = 16000;
      // Quiet imported speech WAV peaking around -30 dBFS (amplitude ~1000 / 32768)
      // with leading/trailing silence and soft -> medium -> loud syllables.
      final List<int> quietSpeechSamples = [
        ...List<int>.filled(2400, 0), // 150 ms silence
        ...List<int>.generate(
          2400,
          (i) => (sin(2 * pi * 200 * i / sampleRate) * 260).round(),
        ),
        ...List<int>.generate(
          2400,
          (i) => (sin(2 * pi * 200 * i / sampleRate) * 550).round(),
        ),
        ...List<int>.generate(
          2400,
          (i) => (sin(2 * pi * 200 * i / sampleRate) * 1100).round(),
        ),
        ...List<int>.filled(2400, 0), // 150 ms silence
      ];

      final quietWav = _buildTestWavBytes(
        sampleRate: sampleRate,
        samples: quietSpeechSamples,
      );
      final parsedSpeech = AmplitudeAnalyzerService.extractWavDataFromBytes(
        quietWav,
      );
      final speechKeys = AmplitudeAnalyzerService.analyzeAmplitudes(
        amplitudesDb: parsedSpeech.amplitudesDb,
        fps: 24,
      );

      expect(speechKeys.first.visemeId, 'rest');
      expect(speechKeys.last.visemeId, 'rest');
      expect(
        speechKeys.any((k) => k.visemeId == 'o' || k.visemeId == 'wide_ai'),
        isTrue,
      );

      // Flat steady -55 dBFS background hum (< 6 dB modulation) must stay Rest.
      final List<int> flatHumSamples = List<int>.generate(
        8000,
        (i) => (sin(2 * pi * 60 * i / sampleRate) * 55).round(),
      );
      final humWav = _buildTestWavBytes(
        sampleRate: sampleRate,
        samples: flatHumSamples,
      );
      final parsedHum = AmplitudeAnalyzerService.extractWavDataFromBytes(
        humWav,
      );
      final humKeys = AmplitudeAnalyzerService.analyzeAmplitudes(
        amplitudesDb: parsedHum.amplitudesDb,
        fps: 24,
      );
      expect(humKeys.every((k) => k.visemeId == 'rest'), isTrue);
    });

    test('Read-only analyzer rejects DC offset, isolated clicks, and classroom room noise without mutating WAV bytes', () {
      const int sampleRate = 48000;
      // Build a raw 48 kHz recording with:
      // - Constant +1500 DC bias (hardware mic offset)
      // - Audible room noise floor (~-42 dBFS, ±250 amplitude)
      // - One isolated single-sample electrical click (+25000) during silence
      // - Quiet spoken syllables (~-26 dBFS to -18 dBFS)
      final List<int> samples = [];
      for (int i = 0; i < 48000; i++) {
        final int roomFloor = (sin(2 * pi * 180 * i / sampleRate) * 200)
            .round();
        int voice = 0;
        if (i >= 14400 && i < 21600) {
          // 300 ms..450 ms soft syllable
          voice = (sin(2 * pi * 260 * i / sampleRate) * 900).round();
        } else if (i >= 21600 && i < 31200) {
          // 450 ms..650 ms loud open vowel
          voice = (sin(2 * pi * 320 * i / sampleRate) * 2800).round();
        }
        samples.add(1500 + roomFloor + voice);
      }
      // Inject a sharp 1-sample electrical click inside the leading silence.
      samples[2400] = 26000;

      final rawWav = _buildTestWavBytes(
        sampleRate: sampleRate,
        samples: samples,
      );
      final originalSnapshot = Uint8List.fromList(rawWav);

      final parsed = AmplitudeAnalyzerService.extractWavDataFromBytes(rawWav);
      final keys = AmplitudeAnalyzerService.analyzeAmplitudes(
        amplitudesDb: parsed.amplitudesDb,
        fps: 24,
      );

      // Input WAV bytes must never be modified.
      expect(rawWav, equals(originalSnapshot));

      // Leading silence (despite DC offset + 1-sample click) & trailing pause
      // stay cleanly closed at Rest / etc., while speech opens to O / A/I.
      expect(keys.first.visemeId, 'rest');
      expect(keys.last.visemeId, 'rest');
      expect(
        keys.any((k) => k.visemeId == 'wide_ai' || k.visemeId == 'o'),
        isTrue,
      );
    });
  });
}
