/// Represents a single keyframe transition on the lip-sync exposure sheet.
///
/// The active viseme holds from [frame] until the next [VisemeKey.frame] in the
/// session's sorted `mouthTrack`.
class VisemeKey {
  final int frame;
  final String visemeId;

  const VisemeKey({required this.frame, required this.visemeId});

  /// Serializes this keyframe to JSON for local session persistence and export.
  Map<String, dynamic> toJson() {
    return {'frame': frame, 'visemeId': visemeId};
  }

  /// Restores a [VisemeKey] from decoded JSON data.
  factory VisemeKey.fromJson(Map<String, dynamic> json) {
    return VisemeKey(
      frame: (json['frame'] as num).toInt(),
      visemeId: json['visemeId'] as String,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is VisemeKey && other.frame == frame && other.visemeId == visemeId;

  @override
  int get hashCode => Object.hash(frame, visemeId);
}
