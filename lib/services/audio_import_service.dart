import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';

/// Result metadata for an audio clip imported into app-owned local storage.
class ImportedAudioClip {
  final String localPath;
  final String displayName;

  const ImportedAudioClip({required this.localPath, required this.displayName});
}

/// Lets the user pick an existing WAV clip from device storage and copies it
/// into `getApplicationDocumentsDirectory()` so sessions stay self-contained.
class AudioImportService {
  /// Opens the platform audio picker, validates WAV header bytes, and copies
  /// the selected clip into `documents/imports/`.
  ///
  /// Returns `null` if the user cancels the picker without choosing a file.
  Future<ImportedAudioClip?> importAudio() async {
    final FilePickerResult? result = await FilePicker.platform.pickFiles(
      type: FileType.audio,
      allowMultiple: false,
    );

    if (result == null || result.files.isEmpty) {
      return null;
    }

    final picked = result.files.single;
    final sourcePath = picked.path;
    if (sourcePath == null || sourcePath.isEmpty) {
      throw const FormatException(
        'Could not read the selected audio file path on this device.',
      );
    }

    final sourceFile = File(sourcePath);
    if (!await sourceFile.exists()) {
      throw const FormatException('Selected audio file does not exist.');
    }

    // Verify RIFF/WAVE signature before copying so compressed formats (MP3/M4A)
    // produce an actionable message instead of invalid PCM amplitude samples.
    final headerBytes = await sourceFile
        .openRead(0, 12)
        .fold<List<int>>(<int>[], (acc, chunk) => acc..addAll(chunk));
    final isWav =
        headerBytes.length >= 12 &&
        headerBytes[0] == 0x52 && // R
        headerBytes[1] == 0x49 && // I
        headerBytes[2] == 0x46 && // F
        headerBytes[3] == 0x46 && // F
        headerBytes[8] == 0x57 && // W
        headerBytes[9] == 0x41 && // A
        headerBytes[10] == 0x56 && // V
        headerBytes[11] == 0x45; // E

    if (!isWav) {
      throw const FormatException(
        'Please select a WAV (.wav) audio file for local Approach A amplitude analysis.',
      );
    }

    final docsDir = await getApplicationDocumentsDirectory();
    final importsDir = Directory('${docsDir.path}/imports');
    if (!await importsDir.exists()) {
      await importsDir.create(recursive: true);
    }

    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final destPath = '${importsDir.path}/import_$timestamp.wav';
    final copied = await sourceFile.copy(destPath);

    final rawName = picked.name;
    final cleanName = rawName.replaceAll(
      RegExp(r'\.wav$', caseSensitive: false),
      '',
    );

    return ImportedAudioClip(
      localPath: copied.path,
      displayName: cleanName.trim().isEmpty
          ? 'Imported Clip'
          : cleanName.trim(),
    );
  }
}
