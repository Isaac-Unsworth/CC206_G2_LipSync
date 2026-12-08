import 'viseme_key.dart';

/// Complete locally persisted lip-sync project containing audio metadata and
/// the generated Preston Blair viseme track.
class LipSyncSession {
  final String id;
  final String name;
  final DateTime date;
  final int fps;
  final String method;
  final String audioPath;
  final int durationMs;
  final List<VisemeKey> mouthTrack;

  const LipSyncSession({
    required this.id,
    required this.name,
    required this.date,
    required this.fps,
    required this.method,
    required this.audioPath,
    required this.mouthTrack,
    this.durationMs = 0,
  });

  /// Returns a copy of this session with updated fields (e.g. renamed title or
  /// re-analyzed FPS track).
  LipSyncSession copyWith({
    String? name,
    int? fps,
    int? durationMs,
    List<VisemeKey>? mouthTrack,
  }) {
    return LipSyncSession(
      id: id,
      name: name ?? this.name,
      date: date,
      fps: fps ?? this.fps,
      method: method,
      audioPath: audioPath,
      durationMs: durationMs ?? this.durationMs,
      mouthTrack: mouthTrack ?? this.mouthTrack,
    );
  }

  /// Serializes session metadata and keyframes to a JSON-compatible map.
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'date': date.toIso8601String(),
      'fps': fps,
      'method': method,
      'audioPath': audioPath,
      'durationMs': durationMs,
      'mouthTrack': mouthTrack.map((k) => k.toJson()).toList(),
    };
  }

  /// Reconstructs a [LipSyncSession] from local JSON storage.
  factory LipSyncSession.fromJson(Map<String, dynamic> json) {
    return LipSyncSession(
      id: json['id'] as String,
      name: json['name'] as String,
      date: DateTime.parse(json['date'] as String),
      fps: (json['fps'] as num).toInt(),
      method: json['method'] as String,
      audioPath: json['audioPath'] as String,
      durationMs: (json['durationMs'] as num?)?.toInt() ?? 0,
      mouthTrack: (json['mouthTrack'] as List<dynamic>)
          .map((k) => VisemeKey.fromJson(k as Map<String, dynamic>))
          .toList(),
    );
  }
}
