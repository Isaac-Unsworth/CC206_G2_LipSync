import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../models/lip_sync_session.dart';

/// Persists [LipSyncSession] metadata and viseme tracks as local JSON inside
/// `getApplicationDocumentsDirectory()/sessions.json`.
///
/// Accepts an optional custom [directoryProvider] so unit tests can verify JSON
/// round-trips in a temporary folder without platform channels.
class SessionStorageService {
  final Future<Directory> Function() _directoryProvider;

  SessionStorageService({Future<Directory> Function()? directoryProvider})
    : _directoryProvider =
          directoryProvider ?? getApplicationDocumentsDirectory;

  Future<File> _getFile() async {
    final dir = await _directoryProvider();
    return File('${dir.path}/sessions.json');
  }

  /// Loads all saved sessions sorted newest-first.
  Future<List<LipSyncSession>> loadSessions() async {
    try {
      final file = await _getFile();
      if (!await file.exists()) return [];

      final content = await file.readAsString();
      if (content.trim().isEmpty) return [];

      final List<dynamic> jsonList = jsonDecode(content) as List<dynamic>;
      final sessions = jsonList
          .map((j) => LipSyncSession.fromJson(j as Map<String, dynamic>))
          .toList();
      sessions.sort((a, b) => b.date.compareTo(a.date));
      return sessions;
    } catch (_) {
      return [];
    }
  }

  /// Overwrites `sessions.json` atomically via a temporary sibling file.
  Future<void> saveSessions(List<LipSyncSession> sessions) async {
    final file = await _getFile();
    final tempFile = File('${file.path}.tmp');
    final jsonList = sessions.map((s) => s.toJson()).toList();
    await tempFile.writeAsString(jsonEncode(jsonList));
    await tempFile.rename(file.path);
  }

  /// Prepends a newly analyzed session to local storage.
  Future<void> addSession(LipSyncSession session) async {
    final sessions = await loadSessions();
    sessions.insert(0, session);
    await saveSessions(sessions);
  }

  /// Updates an existing session in place (e.g. after renaming).
  Future<void> updateSession(LipSyncSession updated) async {
    final sessions = await loadSessions();
    final idx = sessions.indexWhere((s) => s.id == updated.id);
    if (idx >= 0) {
      sessions[idx] = updated;
      await saveSessions(sessions);
    }
  }

  /// Removes a session from `sessions.json` and optionally deletes its local WAV file.
  Future<void> deleteSession(
    LipSyncSession session, {
    bool deleteAudioFile = true,
  }) async {
    final sessions = await loadSessions();
    sessions.removeWhere((s) => s.id == session.id);
    await saveSessions(sessions);

    if (deleteAudioFile && session.audioPath.isNotEmpty) {
      try {
        final audioFile = File(session.audioPath);
        if (await audioFile.exists()) {
          await audioFile.delete();
        }
      } catch (_) {
        // Ignore file deletion errors so metadata cleanup still succeeds.
      }
    }
  }
}
