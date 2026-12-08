import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:lipsync_assistant/models/lip_sync_session.dart';
import 'package:lipsync_assistant/models/viseme_key.dart';
import 'package:lipsync_assistant/services/export_service.dart';

void main() {
  final sampleSession = LipSyncSession(
    id: 'exp-1',
    name: 'Record 2026-12-08 18:30:12',
    date: DateTime.utc(2026, 12, 8, 10, 30),
    fps: 24,
    method: 'Approach A (Amplitude-based)',
    audioPath: '/tmp/sample.wav',
    durationMs: 1000,
    mouthTrack: const [
      VisemeKey(frame: 0, visemeId: 'rest'),
      VisemeKey(frame: 6, visemeId: 'o'),
      VisemeKey(frame: 12, visemeId: 'wide_ai'),
    ],
  );

  group('ExportService Formatting & Filename Safety Tests', () {
    test(
      'sanitizeFileName removes illegal Windows/Android path characters',
      () {
        final safe = ExportService.sanitizeFileName(sampleSession.name);
        expect(safe.contains(':'), isFalse);
        expect(safe, 'Record_2026-12-08_18_30_12');
      },
    );

    test('buildCsv outputs header and calculated frame holds', () {
      final csv = ExportService.buildCsv(sampleSession);
      expect(csv, contains('Frame,Time (s),Hold (frames),Viseme ID'));
      expect(csv, contains('0,0.000,6,rest,Rest / etc.'));
      expect(csv, contains('6,0.250,6,o,O'));
      expect(csv, contains('12,0.500,12,wide_ai,A/I'));
    });

    test('buildJson outputs valid session metadata and dopeSheet array', () {
      final jsonStr = ExportService.buildJson(sampleSession);
      final decoded = jsonDecode(jsonStr) as Map<String, dynamic>;

      expect(decoded['fps'], 24);
      expect(decoded['name'], sampleSession.name);
      final dopeSheet = decoded['dopeSheet'] as List<dynamic>;
      expect(dopeSheet.length, 3);
      expect((dopeSheet[1] as Map<String, dynamic>)['shapeLabel'], 'O');
    });

    test('buildPdfBytes generates valid %PDF document bytes', () async {
      final bytes = await ExportService.buildPdfBytes(sampleSession);
      expect(bytes.length, greaterThan(200));
      final magic = String.fromCharCodes(bytes.sublist(0, 4));
      expect(magic, '%PDF');
    });
  });
}
