import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lipsync_assistant/models/lip_sync_session.dart';
import 'package:lipsync_assistant/models/viseme_key.dart';
import 'package:lipsync_assistant/services/session_storage_service.dart';

void main() {
  group('SessionStorageService JSON Persistence Tests', () {
    late Directory tempDir;
    late SessionStorageService storage;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('lipsync_session_test_');
      storage = SessionStorageService(directoryProvider: () async => tempDir);
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test(
      'Round-trips LipSyncSession metadata and mouthTrack via local JSON',
      () async {
        final audioFile = File('${tempDir.path}/sample.wav');
        await audioFile.writeAsBytes([1, 2, 3, 4]);

        final session = LipSyncSession(
          id: 'session-1',
          name: 'Hero Dialogue Take 1',
          date: DateTime.utc(2026, 12, 8, 10, 30),
          fps: 30,
          method: 'Approach A (Amplitude-based)',
          audioPath: audioFile.path,
          durationMs: 2400,
          mouthTrack: const [
            VisemeKey(frame: 0, visemeId: 'rest'),
            VisemeKey(frame: 4, visemeId: 'e'),
            VisemeKey(frame: 9, visemeId: 'wide_ai'),
          ],
        );

        await storage.addSession(session);
        final loaded = await storage.loadSessions();

        expect(loaded.length, 1);
        expect(loaded.first.id, 'session-1');
        expect(loaded.first.name, 'Hero Dialogue Take 1');
        expect(loaded.first.fps, 30);
        expect(loaded.first.durationMs, 2400);
        expect(loaded.first.mouthTrack, session.mouthTrack);

        // Verify rename update and delete (including local audio file cleanup).
        await storage.updateSession(session.copyWith(name: 'Renamed Take'));
        final afterRename = await storage.loadSessions();
        expect(afterRename.first.name, 'Renamed Take');

        await storage.deleteSession(afterRename.first);
        expect(await storage.loadSessions(), isEmpty);
        expect(await audioFile.exists(), isFalse);
      },
    );
  });
}
