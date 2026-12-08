import 'package:flutter/material.dart';

import '../config/viseme_catalog.dart';
import '../models/lip_sync_session.dart';
import '../models/viseme_key.dart';
import '../services/amplitude_analyzer_service.dart';
import '../services/export_service.dart';
import '../theme/design_tokens.dart';
import '../widgets/viseme_avatar.dart';

/// Displays an interactive exposure-sheet (dope sheet) preview at selectable
/// `24` or `30` FPS and exports/shares the track as **CSV**, **JSON**, or **PDF**.
class ExportScreen extends StatefulWidget {
  final LipSyncSession session;

  const ExportScreen({super.key, required this.session});

  @override
  State<ExportScreen> createState() => _ExportScreenState();
}

class _ExportScreenState extends State<ExportScreen> {
  final ExportService _exportService = ExportService();
  late LipSyncSession _previewSession;
  bool _isBusy = false;

  @override
  void initState() {
    super.initState();
    _previewSession = widget.session;
  }

  /// Switches the dope-sheet preview between 24 and 30 FPS.
  ///
  /// Re-extracts WAV amplitudes when the local WAV file is available; otherwise
  /// rescales existing keyframe numbers proportionally.
  Future<void> _switchPreviewFps(int targetFps) async {
    if (targetFps == _previewSession.fps || _isBusy) return;
    setState(() => _isBusy = true);

    try {
      List<VisemeKey> newTrack;
      final wavData = await AmplitudeAnalyzerService.extractWavData(
        widget.session.audioPath,
      );
      if (wavData.amplitudesDb.isNotEmpty) {
        newTrack = AmplitudeAnalyzerService.analyzeAmplitudes(
          amplitudesDb: wavData.amplitudesDb,
          fps: targetFps,
        );
      } else {
        final ratio = targetFps / widget.session.fps;
        newTrack = widget.session.mouthTrack
            .map(
              (k) => VisemeKey(
                frame: (k.frame * ratio).floor(),
                visemeId: k.visemeId,
              ),
            )
            .toList();
      }

      if (!mounted) return;
      setState(() {
        _previewSession = widget.session.copyWith(
          fps: targetFps,
          mouthTrack: newTrack,
        );
      });
    } catch (e) {
      if (mounted) {
        _showError('Could not rebuild preview at $targetFps FPS: $e');
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  /// Runs an export/share callback with busy indicator and clean error feedback.
  Future<void> _runExport(Future<void> Function() action) async {
    if (_isBusy) return;
    setState(() => _isBusy = true);
    try {
      await action();
    } catch (e) {
      if (mounted) _showError('Export failed: $e');
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final rows = ExportService.buildRows(_previewSession);
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Dope Sheet Preview & Export')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(DesignTokens.spacingMedium),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_isBusy) const LinearProgressIndicator(),

              // Session summary + 24/30 FPS dope-sheet selector.
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _previewSession.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          '${rows.length} keyframes • ${_previewSession.method}',
                          style: textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  SegmentedButton<int>(
                    segments: VisemeCatalog.supportedFps
                        .map(
                          (fps) => ButtonSegment<int>(
                            value: fps,
                            label: Text('$fps FPS'),
                          ),
                        )
                        .toList(),
                    selected: {_previewSession.fps},
                    onSelectionChanged: _isBusy
                        ? null
                        : (sel) => _switchPreviewFps(sel.first),
                  ),
                ],
              ),
              const SizedBox(height: DesignTokens.spacingMedium),

              // Table column headers.
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: DesignTokens.spacingMedium,
                  vertical: DesignTokens.spacingSmall,
                ),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(
                    DesignTokens.borderRadiusSmall,
                  ),
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: 64,
                      child: Text(
                        'Frame',
                        style: textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 68,
                      child: Text(
                        'Time',
                        style: textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 56,
                      child: Text(
                        'Hold',
                        style: textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        'Preston Blair Shape',
                        style: textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: DesignTokens.spacingXs),

              // Scrollable exposure-sheet rows.
              Expanded(
                child: rows.isEmpty
                    ? const Center(
                        child: Text('No keyframes available to export.'),
                      )
                    : ListView.separated(
                        itemCount: rows.length,
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final row = rows[index];
                          final shape = VisemeCatalog.getShape(row.visemeId);

                          return Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: DesignTokens.spacingMedium,
                              vertical: DesignTokens.spacingSmall,
                            ),
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 64,
                                  child: Text(
                                    'f${row.frame}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontFeatures: [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ),
                                SizedBox(
                                  width: 68,
                                  child: Text(
                                    '${row.timeSeconds.toStringAsFixed(2)}s',
                                    style: const TextStyle(
                                      fontFeatures: [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ),
                                SizedBox(
                                  width: 56,
                                  child: Text('${row.holdFrames}f'),
                                ),
                                Container(
                                  width: 10,
                                  height: 28,
                                  decoration: BoxDecoration(
                                    color: shape.timelineColor,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                ),
                                const SizedBox(
                                  width: DesignTokens.spacingSmall,
                                ),
                                VisemeAvatar(
                                  shape: shape,
                                  size: 36,
                                  showBorder: false,
                                ),
                                const SizedBox(
                                  width: DesignTokens.spacingSmall,
                                ),
                                Expanded(
                                  child: Text(
                                    '${shape.label} (${row.visemeId})',
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),

              const SizedBox(height: DesignTokens.spacingMedium),

              // Export / Share / Print action buttons (all >= 48x48 dp).
              Wrap(
                spacing: DesignTokens.spacingSmall,
                runSpacing: DesignTokens.spacingSmall,
                children: [
                  FilledButton.tonalIcon(
                    onPressed: _isBusy
                        ? null
                        : () => _runExport(
                            () => _exportService.exportCsv(_previewSession),
                          ),
                    icon: const Icon(Icons.table_chart_outlined),
                    label: const Text('Share CSV'),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: _isBusy
                        ? null
                        : () => _runExport(
                            () => _exportService.exportJson(_previewSession),
                          ),
                    icon: const Icon(Icons.data_object),
                    label: const Text('Share JSON'),
                  ),
                  FilledButton.icon(
                    onPressed: _isBusy
                        ? null
                        : () => _runExport(
                            () => _exportService.exportPdf(_previewSession),
                          ),
                    icon: const Icon(Icons.picture_as_pdf_outlined),
                    label: const Text('Share PDF'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _isBusy
                        ? null
                        : () => _runExport(
                            () =>
                                _exportService.printOrSavePdf(_previewSession),
                          ),
                    icon: const Icon(Icons.print_outlined),
                    label: const Text('Print / Save PDF'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
