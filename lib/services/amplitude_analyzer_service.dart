import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import '../config/viseme_catalog.dart';
import '../models/viseme_key.dart';

/// Parsed PCM WAV audio amplitudes and duration extracted locally on-device.
class WavExtractionResult {
  final List<double> amplitudesDb;
  final int durationMs;
  final int sampleRate;
  final int channels;

  const WavExtractionResult({
    required this.amplitudesDb,
    required this.durationMs,
    required this.sampleRate,
    required this.channels,
  });
}

/// Implements Approach A (Amplitude-based) lip-sync analysis and frame math.
///
/// Pipeline:
/// 1. Convert dBFS loudness samples into normalized 0.0..1.0 levels using
///    [VisemeCatalog.normalizeDb].
/// 2. Bucket samples into animation frames (`floor(time_seconds * fps)`),
///    keeping the peak loudness within each frame so brief vowel peaks are not
///    lost when the timeline runs at 24 or 30 fps.
/// 3. Apply a minimum `>= 2`-frame hold filter to prevent 1-frame mouth flapping.
/// 4. Compress contiguous identical frames into sparse [VisemeKey] transitions.
/// 5. Shift transitions earlier by `1-2` frames (anticipation) and deduplicate
///    any frame-0 collisions so keyframes stay strictly ordered.
class AmplitudeAnalyzerService {
  /// Rubric frame formula: `frame = floor(time_seconds * fps)`.
  ///
  /// Uses integer millisecond arithmetic `(ms * fps) ~/ 1000` to avoid
  /// floating-point drift during playback and scrubbing.
  static int frameForPosition(Duration position, int fps) {
    if (position.isNegative || fps <= 0) return 0;
    return (position.inMilliseconds * fps) ~/ 1000;
  }

  /// Finds the active Preston Blair viseme ID at [frame] from a sorted track.
  static String visemeAtFrame(List<VisemeKey> mouthTrack, int frame) {
    if (mouthTrack.isEmpty) return 'rest';
    for (int i = mouthTrack.length - 1; i >= 0; i--) {
      if (mouthTrack[i].frame <= frame) {
        return mouthTrack[i].visemeId;
      }
    }
    return mouthTrack.first.visemeId;
  }

  /// Generates a smoothed, anticipated Preston Blair viseme track from dBFS samples.
  static List<VisemeKey> analyzeAmplitudes({
    required List<double> amplitudesDb,
    required int fps,
    double sampleRateMs = VisemeCatalog.defaultSampleWindowMs,
    int holdFrames = VisemeCatalog.defaultHoldFrames,
    int anticipationFrames = VisemeCatalog.defaultAnticipationFrames,
  }) {
    if (amplitudesDb.isEmpty || fps <= 0) return [];

    // Step 1: Map each amplitude window to its timeline frame using floor()
    // and retain the loudest normalized level observed within that frame.
    final Map<int, double> framePeakLevel = {};
    int maxFrame = 0;

    for (int i = 0; i < amplitudesDb.length; i++) {
      final double level = VisemeCatalog.normalizeDb(amplitudesDb[i]);
      final int frame = ((i * sampleRateMs * fps) / 1000.0).floor();
      final double existing = framePeakLevel[frame] ?? -1.0;
      if (level > existing) {
        framePeakLevel[frame] = level;
      }
      if (frame > maxFrame) {
        maxFrame = frame;
      }
    }

    // Fill every frame from 0..maxFrame so gaps inherit the previous level.
    final List<String> perFrameVisemes = [];
    String lastViseme = 'rest';
    for (int f = 0; f <= maxFrame; f++) {
      if (framePeakLevel.containsKey(f)) {
        lastViseme = VisemeCatalog.mapLevelToVisemeId(framePeakLevel[f]!);
      }
      perFrameVisemes.add(lastViseme);
    }

    if (perFrameVisemes.isEmpty) return [];

    // Step 2: Apply minimum hold smoothing (anti-flapping).
    // Any run shorter than `holdFrames` is absorbed into the preceding shape
    // (or into the following sustained shape if it occurs right at frame 0).
    if (holdFrames > 1 && perFrameVisemes.length > 1) {
      int i = 0;
      while (i < perFrameVisemes.length) {
        final String current = perFrameVisemes[i];
        int j = i;
        while (j < perFrameVisemes.length && perFrameVisemes[j] == current) {
          j++;
        }
        final int runLength = j - i;

        if (runLength < holdFrames) {
          if (i > 0) {
            final String prev = perFrameVisemes[i - 1];
            for (int k = i; k < j; k++) {
              perFrameVisemes[k] = prev;
            }
          } else if (j < perFrameVisemes.length) {
            final String next = perFrameVisemes[j];
            for (int k = i; k < j; k++) {
              perFrameVisemes[k] = next;
            }
          }
        }
        i = j;
      }
    }

    // Step 3: Compress contiguous identical frames into sparse keyframes.
    final List<VisemeKey> rawKeyframes = [];
    String? activeViseme;
    for (int f = 0; f < perFrameVisemes.length; f++) {
      if (perFrameVisemes[f] != activeViseme) {
        activeViseme = perFrameVisemes[f];
        rawKeyframes.add(VisemeKey(frame: f, visemeId: activeViseme));
      }
    }

    // Step 4: Shift keyframes earlier by `anticipationFrames` (clamped at 0).
    // Frame 0 always stays anchored at 0; later keys shifted onto an existing
    // frame overwrite that frame, and consecutive identical shapes are merged.
    final int shift = max(0, anticipationFrames);
    final List<VisemeKey> anticipated = [];

    for (int idx = 0; idx < rawKeyframes.length; idx++) {
      final raw = rawKeyframes[idx];
      final int shiftedFrame = idx == 0 ? 0 : max(0, raw.frame - shift);

      while (anticipated.isNotEmpty && anticipated.last.frame >= shiftedFrame) {
        anticipated.removeLast();
      }
      if (anticipated.isEmpty || anticipated.last.visemeId != raw.visemeId) {
        anticipated.add(VisemeKey(frame: shiftedFrame, visemeId: raw.visemeId));
      }
    }

    if (anticipated.isEmpty) {
      return const [VisemeKey(frame: 0, visemeId: 'rest')];
    }
    return anticipated;
  }

  /// Convenience wrapper returning only the dBFS list from a WAV file path.
  static Future<List<double>> extractAmplitudesFromWav(
    String path, {
    double windowMs = VisemeCatalog.defaultSampleWindowMs,
    bool autoCalibrateQuietClips = true,
  }) async {
    final result = await extractWavData(
      path,
      windowMs: windowMs,
      autoCalibrateQuietClips: autoCalibrateQuietClips,
    );
    return result.amplitudesDb;
  }

  /// Parses RIFF/WAVE headers and computes windowed loudness in dBFS.
  ///
  /// Supports 8-bit unsigned, 16/24/32-bit signed PCM, and 32-bit IEEE float
  /// WAV files across mono or multi-channel recordings at any sample rate.
  static Future<WavExtractionResult> extractWavData(
    String path, {
    double windowMs = VisemeCatalog.defaultSampleWindowMs,
    bool autoCalibrateQuietClips = true,
  }) async {
    final file = File(path);
    if (!await file.exists()) {
      return const WavExtractionResult(
        amplitudesDb: [],
        durationMs: 0,
        sampleRate: 44100,
        channels: 1,
      );
    }

    final bytes = await file.readAsBytes();
    return extractWavDataFromBytes(
      bytes,
      windowMs: windowMs,
      autoCalibrateQuietClips: autoCalibrateQuietClips,
    );
  }

  /// Pure byte-level WAV parser (also directly testable in unit tests without I/O).
  static WavExtractionResult extractWavDataFromBytes(
    Uint8List bytes, {
    double windowMs = VisemeCatalog.defaultSampleWindowMs,
    bool autoCalibrateQuietClips = true,
  }) {
    if (bytes.length < 44) {
      throw const FormatException(
        'Audio file is too small to be a valid WAV clip.',
      );
    }

    final header = ByteData.sublistView(bytes);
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

    if (!isRiff || !isWave) {
      throw const FormatException(
        'Unsupported audio container. Please import an uncompressed .wav file.',
      );
    }

    int audioFormat = 1; // 1 = PCM, 3 = IEEE float
    int numChannels = 1;
    int sampleRate = 44100;
    int bitsPerSample = 16;
    int dataOffset = -1;
    int dataSize = 0;

    // Walk RIFF chunks to locate `fmt ` and `data` reliably (handles extra
    // metadata chunks like LIST/JUNK/fact emitted by recorders and DAWs).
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

      // RIFF chunks are word-aligned (padded to even byte lengths).
      final paddedSize = chunkSize + (chunkSize.isOdd ? 1 : 0);
      offset = chunkDataStart + paddedSize;
    }

    if (dataOffset < 0 || dataSize <= 0) {
      return WavExtractionResult(
        amplitudesDb: const [],
        durationMs: 0,
        sampleRate: sampleRate,
        channels: numChannels,
      );
    }

    if (audioFormat != 1 && audioFormat != 3) {
      throw const FormatException(
        'Compressed WAV encoding detected. Please use standard PCM or Float WAV.',
      );
    }

    final int bytesPerSample = max(1, bitsPerSample ~/ 8);
    final int bytesPerFrame = bytesPerSample * numChannels;
    final int totalSampleFrames = dataSize ~/ bytesPerFrame;
    final int framesPerWindow = max(
      1,
      ((sampleRate * windowMs) / 1000.0).round(),
    );

    final ByteData pcm = ByteData.sublistView(
      bytes,
      dataOffset,
      dataOffset + dataSize,
    );
    final List<double> rawAmplitudesDb = [];

    // Compute combined RMS + sine-equivalent peak loudness (`peak / sqrt(2)`)
    // over ~33ms windows so high-crest human speech matches the live mic meter
    // while pure sine waves and silence produce exact RMS dBFS readings.
    const double invSqrt2 = 0.7071067811865476;
    for (
      int startFrame = 0;
      startFrame < totalSampleFrames;
      startFrame += framesPerWindow
    ) {
      final int endFrame = min(totalSampleFrames, startFrame + framesPerWindow);
      double sumSquares = 0.0;
      double windowPeak = 0.0;
      int sampleCount = 0;

      for (int f = startFrame; f < endFrame; f++) {
        final int frameByteOffset = f * bytesPerFrame;
        for (int ch = 0; ch < numChannels; ch++) {
          final int sampleOffset = frameByteOffset + ch * bytesPerSample;
          final double normalizedSample = _readNormalizedSample(
            pcm,
            sampleOffset,
            bitsPerSample: bitsPerSample,
            audioFormat: audioFormat,
          );
          final double absSample = normalizedSample.abs();
          if (absSample > windowPeak) {
            windowPeak = absSample;
          }
          sumSquares += normalizedSample * normalizedSample;
          sampleCount++;
        }
      }

      if (sampleCount == 0) break;
      final double rms = sqrt(sumSquares / sampleCount);
      final double effectiveAmp = max(rms, windowPeak * invSqrt2);
      final double dbfs = effectiveAmp > 1e-5
          ? (20.0 * log(effectiveAmp) / ln10)
          : -100.0;
      rawAmplitudesDb.add(dbfs.clamp(-100.0, 0.0));
    }

    final List<double> amplitudesDb = autoCalibrateQuietClips
        ? calibrateQuietAmplitudes(rawAmplitudesDb)
        : rawAmplitudesDb;

    final int durationMs = ((totalSampleFrames * 1000) / sampleRate).round();
    return WavExtractionResult(
      amplitudesDb: amplitudesDb,
      durationMs: durationMs,
      sampleRate: sampleRate,
      channels: numChannels,
    );
  }

  /// Auto-levels quiet speech dBFS envelopes (such as unnormalized imported
  /// microphone WAVs peaking below `-14 dBFS`) while keeping quiet pauses in
  /// `Rest / etc.` (`<= -44.5 dBFS`) and leaving flat background hum untouched.
  static List<double> calibrateQuietAmplitudes(List<double> amplitudesDb) {
    if (amplitudesDb.length < 3) return amplitudesDb;

    double maxDb = -100.0;
    for (final db in amplitudesDb) {
      if (db > maxDb) maxDb = db;
    }

    // Skip clips that are already loud (>= -14 dBFS) or pure digital silence.
    if (maxDb <= -72.0 || maxDb >= -14.0) {
      return amplitudesDb;
    }

    final sorted = List<double>.from(amplitudesDb)..sort();
    final double floorDb = sorted[(sorted.length * 0.15).floor()];

    // Require at least 6 dB of dynamic speech modulation between quiet pauses
    // and voiced peaks so flat room hum is never amplified into mouth movement.
    if (maxDb - floorDb < 6.0) {
      return amplitudesDb;
    }

    double gainDb = (-6.0 - maxDb).clamp(0.0, 34.0);
    if (floorDb + gainDb > -44.5) {
      gainDb = max(0.0, -44.5 - floorDb);
    }
    if (gainDb < 0.5) {
      return amplitudesDb;
    }

    return amplitudesDb
        .map((db) => db <= -95.0 ? db : (db + gainDb).clamp(-100.0, 0.0))
        .toList();
  }

  /// Reads one PCM/Float sample and normalizes its amplitude to -1.0..1.0.
  static double _readNormalizedSample(
    ByteData pcm,
    int byteOffset, {
    required int bitsPerSample,
    required int audioFormat,
  }) {
    if (audioFormat == 3 && bitsPerSample == 32) {
      return pcm.getFloat32(byteOffset, Endian.little).clamp(-1.0, 1.0);
    }
    if (bitsPerSample == 8) {
      final int unsigned = pcm.getUint8(byteOffset);
      return (unsigned - 128) / 128.0;
    }
    if (bitsPerSample == 16) {
      return pcm.getInt16(byteOffset, Endian.little) / 32768.0;
    }
    if (bitsPerSample == 24) {
      final int b0 = pcm.getUint8(byteOffset);
      final int b1 = pcm.getUint8(byteOffset + 1);
      final int b2 = pcm.getUint8(byteOffset + 2);
      int signed24 = b0 | (b1 << 8) | (b2 << 16);
      if ((signed24 & 0x800000) != 0) {
        signed24 |= ~0xFFFFFF;
      }
      return signed24 / 8388608.0;
    }
    if (bitsPerSample == 32) {
      return pcm.getInt32(byteOffset, Endian.little) / 2147483648.0;
    }
    return 0.0;
  }
}
