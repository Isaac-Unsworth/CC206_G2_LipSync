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

    int audioFormat = 1; // 1 = PCM, 3 = IEEE float, 0xFFFE = extensible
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

        // Support WAVE_FORMAT_EXTENSIBLE (0xFFFE) produced by DAWs/recorders
        // by inspecting the subformat GUID's leading 16-bit format tag.
        if (audioFormat == 0xFFFE &&
            chunkSize >= 40 &&
            chunkDataStart + 26 <= bytes.length) {
          audioFormat = header.getUint16(chunkDataStart + 24, Endian.little);
        }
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
    if (totalSampleFrames <= 0) {
      return WavExtractionResult(
        amplitudesDb: const [],
        durationMs: 0,
        sampleRate: sampleRate,
        channels: numChannels,
      );
    }

    final int framesPerWindow = max(
      1,
      ((sampleRate * windowMs) / 1000.0).round(),
    );

    final ByteData pcm = ByteData.sublistView(
      bytes,
      dataOffset,
      dataOffset + dataSize,
    );

    // Read-only Pass 1: Estimate per-channel DC offset purely in memory so
    // hardware microphone bias never falsely opens the mouth during silence,
    // while leaving the WAV file on disk 100% bit-for-bit untouched.
    final List<double> channelMeans = List<double>.filled(numChannels, 0.0);
    for (int f = 0; f < totalSampleFrames; f++) {
      final int frameByteOffset = f * bytesPerFrame;
      for (int ch = 0; ch < numChannels; ch++) {
        channelMeans[ch] += _readNormalizedSample(
          pcm,
          frameByteOffset + ch * bytesPerSample,
          bitsPerSample: bitsPerSample,
          audioFormat: audioFormat,
        );
      }
    }
    for (int ch = 0; ch < numChannels; ch++) {
      channelMeans[ch] /= totalSampleFrames;
    }

    // Read-only Pass 2: 60 Hz 1st-order high-pass DC/rumble filter + click-
    // resistant sub-block RMS loudness extraction (~33 ms windows).
    //
    // Why this improves voice tracking without touching the audio file:
    // - Suppresses residual DC drift, mic handling thumps, and breath rumble
    //   below 60 Hz while leaving speech formants (120 Hz–4 kHz) transparent.
    // - Splitting each window into 4 sub-blocks (~8 ms) rejects isolated
    //   single-sample electrical clicks/pops while capturing natural syllables
    //   and returning exact RMS on steady tones and silence.
    // CUSTOMIZE: Raise hpfCutoffHz (e.g. 80.0) in windy/boomy environments.
    const double hpfCutoffHz = 60.0;
    final double rc = 1.0 / (2.0 * pi * hpfCutoffHz);
    final double dt = 1.0 / sampleRate;
    final double hpfAlpha = rc / (rc + dt);

    final List<double> prevX = List<double>.filled(numChannels, 0.0);
    final List<double> prevY = List<double>.filled(numChannels, 0.0);
    final List<double> rawAmplitudesDb = [];

    for (
      int startFrame = 0;
      startFrame < totalSampleFrames;
      startFrame += framesPerWindow
    ) {
      final int endFrame = min(totalSampleFrames, startFrame + framesPerWindow);
      final int windowFrames = endFrame - startFrame;
      if (windowFrames <= 0) break;

      final int subBlockCount = windowFrames >= 16 ? 4 : 1;
      final List<double> subSumSquares = List<double>.filled(
        subBlockCount,
        0.0,
      );
      final List<int> subCounts = List<int>.filled(subBlockCount, 0);
      double totalSumSquares = 0.0;
      int totalSampleCount = 0;

      for (int f = startFrame; f < endFrame; f++) {
        final int relFrame = f - startFrame;
        final int subIdx = min(
          subBlockCount - 1,
          (relFrame * subBlockCount) ~/ windowFrames,
        );
        final int frameByteOffset = f * bytesPerFrame;

        for (int ch = 0; ch < numChannels; ch++) {
          final double centered =
              _readNormalizedSample(
                pcm,
                frameByteOffset + ch * bytesPerSample,
                bitsPerSample: bitsPerSample,
                audioFormat: audioFormat,
              ) -
              channelMeans[ch];
          final double filtered = hpfAlpha * (prevY[ch] + centered - prevX[ch]);
          prevX[ch] = centered;
          prevY[ch] = filtered;

          final double sq = filtered * filtered;
          totalSumSquares += sq;
          totalSampleCount++;
          subSumSquares[subIdx] += sq;
          subCounts[subIdx]++;
        }
      }

      if (totalSampleCount == 0) break;
      final double fullWindowRms = sqrt(totalSumSquares / totalSampleCount);
      double effectiveAmp = fullWindowRms;

      if (subBlockCount >= 4) {
        final List<double> subRms = List<double>.generate(
          subBlockCount,
          (i) => subCounts[i] > 0 ? sqrt(subSumSquares[i] / subCounts[i]) : 0.0,
        )..sort((a, b) => b.compareTo(a));

        final double peakSubRms = subRms[0];
        final double secondSubRms = subRms[1];

        // Reject isolated <8 ms electrical clicks/pops confined to a single
        // sub-block while preserving sustained speech syllables.
        if (peakSubRms > secondSubRms * 4.0) {
          effectiveAmp = secondSubRms;
        } else {
          effectiveAmp = max(fullWindowRms, secondSubRms);
        }
      }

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

  /// Read-only SNR-aware speech envelope calibration for untouched WAV captures.
  ///
  /// Because recorded WAV files are preserved bit-for-bit untouched without
  /// lossy compression or in-place gain rewriting, this calibrator adapts the
  /// in-memory dBFS curve to the speaker's actual dynamic range:
  /// - Estimates ambient noise floor (15th percentile) and robust voiced peak
  ///   (92nd percentile of active windows, resistant to single mic bumps).
  /// - Leaves pure silence, flat background hum (`< 6 dB` modulation), and
  ///   already well-leveled clips untouched.
  /// - Anchors quiet pauses safely below `Rest / etc.` (`<= -44.5 dBFS`) while
  ///   mapping spoken syllables cleanly across `E`, `O`, and `A/I`.
  static List<double> calibrateQuietAmplitudes(List<double> amplitudesDb) {
    if (amplitudesDb.length < 3) return amplitudesDb;

    double maxDb = -100.0;
    for (final db in amplitudesDb) {
      if (db > maxDb) maxDb = db;
    }

    // Skip pure digital silence.
    if (maxDb <= -72.0) {
      return amplitudesDb;
    }

    final sorted = List<double>.from(amplitudesDb)..sort();
    final double floorDb = sorted[(sorted.length * 0.15).floor()];

    // Estimate the speaker's voiced ceiling using the 92nd percentile of active
    // windows so one loud mic bump or plosive does not suppress normal speech.
    final double activeCutoffDb = max(-75.0, floorDb + 6.0);
    final activeWindows = sorted.where((db) => db >= activeCutoffDb).toList();
    final double speechPeakDb = activeWindows.length >= 4
        ? activeWindows[((activeWindows.length - 1) * 0.92).floor()]
        : maxDb;

    final double dynamicRangeDb = speechPeakDb - floorDb;

    // Require at least 6 dB of dynamic speech modulation above the floor so
    // steady room hum or fan noise is never amplified into mouth movement.
    if (dynamicRangeDb < 6.0) {
      return amplitudesDb;
    }

    // CUSTOMIZE: targetSpeechPeakDb controls how eagerly loud syllables reach
    // wide_ai (-5.0 dBFS ≈ 0.90 normalized); maxSafeFloorDb keeps quiet pauses
    // safely below Rest / etc. (-42.5 dBFS).
    const double targetSpeechPeakDb = -5.0;
    const double maxSafeFloorDb = -44.5;

    // Already well-leveled clip with clean quiet pauses.
    if (speechPeakDb >= -10.0 && floorDb <= maxSafeFloorDb) {
      return amplitudesDb;
    }

    // Case 1: Pure additive dB shift works without pushing noise floor above Rest.
    final double additiveGainDb = (targetSpeechPeakDb - speechPeakDb).clamp(
      0.0,
      42.0,
    );
    if (floorDb <= -95.0 || (floorDb + additiveGainDb <= maxSafeFloorDb)) {
      if (additiveGainDb < 0.5) return amplitudesDb;
      return amplitudesDb
          .map(
            (db) => db <= -95.0 ? db : (db + additiveGainDb).clamp(-100.0, 0.0),
          )
          .toList();
    }

    // Case 2: Modest SNR (6..10 dB) — apply conservative additive headroom only.
    if (dynamicRangeDb < 10.0) {
      final double safeGainDb = max(0.0, maxSafeFloorDb - floorDb);
      if (safeGainDb < 0.5) return amplitudesDb;
      return amplitudesDb
          .map((db) => db <= -95.0 ? db : (db + safeGainDb).clamp(-100.0, 0.0))
          .toList();
    }

    // Case 3: Clear speech (>= 10 dB SNR) over an audible room noise floor.
    // Anchor pauses safely inside Rest / etc. and linearly map active speech
    // onto [-44.0 dBFS .. targetSpeechPeakDb] purely in memory.
    final double noiseGateDb = floorDb + 2.5;
    final double spanDb = max(1.0, speechPeakDb - noiseGateDb);
    return amplitudesDb.map((db) {
      if (db <= -95.0) return db;
      if (db <= noiseGateDb) {
        return min(db, -46.0);
      }
      final double t = ((db - noiseGateDb) / spanDb).clamp(0.0, 1.0);
      return (-44.0 + t * (targetSpeechPeakDb - (-44.0))).clamp(-100.0, 0.0);
    }).toList();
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
