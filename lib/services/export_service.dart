import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:csv/csv.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

import '../config/viseme_catalog.dart';
import '../models/lip_sync_session.dart';

/// Computed exposure-sheet row pairing each keyframe with its timestamp,
/// hold duration in frames, and Preston Blair shape label.
class DopeSheetRow {
  final int frame;
  final double timeSeconds;
  final int holdFrames;
  final String visemeId;
  final String label;

  const DopeSheetRow({
    required this.frame,
    required this.timeSeconds,
    required this.holdFrames,
    required this.visemeId,
    required this.label,
  });
}

/// Formats and exports a [LipSyncSession] exposure sheet (dope sheet) into
/// **CSV**, **JSON**, and multi-page **PDF** formats for sharing or printing.
class ExportService {
  /// Sanitizes a session title so characters like `:` or `/` never fail file I/O.
  static String sanitizeFileName(String rawName) {
    final cleaned = rawName
        .replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1F]'), '_')
        .replaceAll(RegExp(r'\s+'), '_')
        .replaceAll(RegExp(r'_+'), '_')
        .replaceAll(RegExp(r'^_|_$'), '');
    return cleaned.isEmpty ? 'lipsync_dope_sheet' : cleaned;
  }

  /// Expands sparse [VisemeKey] transitions into enriched exposure-sheet rows.
  static List<DopeSheetRow> buildRows(LipSyncSession session) {
    final track = session.mouthTrack;
    if (track.isEmpty) return const [];

    final int fps = max(1, session.fps);
    final int totalFrames = session.durationMs > 0
        ? max(track.last.frame + 2, (session.durationMs * fps) ~/ 1000)
        : track.last.frame + 2;

    final List<DopeSheetRow> rows = [];
    for (int i = 0; i < track.length; i++) {
      final key = track[i];
      final int nextFrame = i < track.length - 1
          ? track[i + 1].frame
          : max(key.frame + 1, totalFrames);
      final int hold = max(1, nextFrame - key.frame);
      final shape = VisemeCatalog.getShape(key.visemeId);

      rows.add(
        DopeSheetRow(
          frame: key.frame,
          timeSeconds: key.frame / fps,
          holdFrames: hold,
          visemeId: key.visemeId,
          label: shape.label,
        ),
      );
    }
    return rows;
  }

  /// Generates a standard CSV exposure sheet string.
  static String buildCsv(LipSyncSession session) {
    final rows = <List<dynamic>>[
      [
        'Frame',
        'Time (s)',
        'Hold (frames)',
        'Viseme ID',
        'Preston Blair Shape',
      ],
      ...buildRows(session).map(
        (r) => [
          r.frame,
          r.timeSeconds.toStringAsFixed(3),
          r.holdFrames,
          r.visemeId,
          r.label,
        ],
      ),
    ];
    return const ListToCsvConverter().convert(rows);
  }

  /// Generates a pretty-printed JSON dope sheet string including session metadata.
  static String buildJson(LipSyncSession session) {
    final payload = {
      ...session.toJson(),
      'dopeSheet': buildRows(session)
          .map(
            (r) => {
              'frame': r.frame,
              'timeSeconds': double.parse(r.timeSeconds.toStringAsFixed(3)),
              'holdFrames': r.holdFrames,
              'visemeId': r.visemeId,
              'shapeLabel': r.label,
            },
          )
          .toList(),
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  /// Generates multi-page PDF bytes so long dialogue clips paginate cleanly.
  static Future<Uint8List> buildPdfBytes(LipSyncSession session) async {
    final pdf = pw.Document();
    final rows = buildRows(session);

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (pw.Context context) => [
          pw.Text(
            'Mimic - Lip Sync Exposure Sheet (Dope Sheet)',
            style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 6),
          pw.Text('Session: ${session.name}'),
          pw.Text(
            'Frame Rate: ${session.fps} FPS   |   Keyframes: ${rows.length}',
          ),
          pw.Text('Analysis Method: ${session.method}'),
          pw.Text('Created: ${session.date.toLocal().toIso8601String()}'),
          pw.SizedBox(height: 8),
          pw.Text(
            'Note: Generated locally using Acoustic Envelope Analysis (Approach A: loudness-based openness + >=2-frame hold + anticipation). Manually add consonant closures such as M/B/P, F/V, and L during animation polish.',
            style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
          ),
          pw.SizedBox(height: 16),
          pw.TableHelper.fromTextArray(
            headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold),
            headerDecoration: const pw.BoxDecoration(color: PdfColors.grey300),
            cellAlignment: pw.Alignment.centerLeft,
            headers: const ['Frame', 'Time (s)', 'Hold', 'Shape', 'Viseme ID'],
            data: rows
                .map(
                  (r) => [
                    r.frame.toString(),
                    '${r.timeSeconds.toStringAsFixed(2)}s',
                    '${r.holdFrames}f',
                    r.label,
                    r.visemeId,
                  ],
                )
                .toList(),
          ),
        ],
      ),
    );

    return pdf.save();
  }

  /// Writes and shares a `.csv` exposure sheet via the Android share sheet.
  Future<void> exportCsv(LipSyncSession session) async {
    final csv = buildCsv(session);
    final base = sanitizeFileName('${session.name}_${session.fps}fps');
    await _shareTextFile(
      csv,
      '$base.csv',
      'Dope Sheet CSV (${session.fps} FPS)',
    );
  }

  /// Writes and shares a `.json` exposure sheet via the Android share sheet.
  Future<void> exportJson(LipSyncSession session) async {
    final jsonString = buildJson(session);
    final base = sanitizeFileName('${session.name}_${session.fps}fps');
    await _shareTextFile(
      jsonString,
      '$base.json',
      'Dope Sheet JSON (${session.fps} FPS)',
    );
  }

  /// Writes and shares a multi-page `.pdf` exposure sheet via `share_plus`.
  Future<void> exportPdf(LipSyncSession session) async {
    final bytes = await buildPdfBytes(session);
    final dir = await getTemporaryDirectory();
    final base = sanitizeFileName('${session.name}_${session.fps}fps');
    final file = File('${dir.path}/$base.pdf');
    await file.writeAsBytes(bytes);

    await Share.shareXFiles([
      XFile(file.path, mimeType: 'application/pdf'),
    ], text: 'Dope Sheet PDF (${session.fps} FPS)');
  }

  /// Opens the native Android Print / Save-as-PDF preview using `printing`.
  Future<void> printOrSavePdf(LipSyncSession session) async {
    final base = sanitizeFileName('${session.name}_${session.fps}fps');
    await Printing.layoutPdf(
      name: '$base.pdf',
      onLayout: (_) => buildPdfBytes(session),
    );
  }

  Future<void> _shareTextFile(
    String content,
    String fileName,
    String label,
  ) async {
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/$fileName');
    await file.writeAsString(content);
    await Share.shareXFiles([XFile(file.path)], text: label);
  }
}
