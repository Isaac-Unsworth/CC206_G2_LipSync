import 'package:flutter/material.dart';

import '../config/viseme_catalog.dart';
import '../models/lip_sync_session.dart';
import '../models/viseme_key.dart';
import '../services/amplitude_analyzer_service.dart';
import '../services/export_service.dart';
import '../theme/design_tokens.dart';
import '../widgets/retro_studio_widgets.dart';
import '../widgets/viseme_avatar.dart';

/// Displays an interactive exposure-sheet (dope sheet) preview at selectable
/// `24` or `30` fps and exports/shares the track as **PDF**, **CSV**, or **JSON**
/// using clean modern studio surfaces and tabular monospace numerals.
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
        _showError('Could not rebuild preview at $targetFps fps: $e');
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
    final primaryInk = DesignTokens.textPrimary(context);
    final mutedInk = DesignTokens.textSecondary(context);
    final hairline = DesignTokens.hairlineColor(context);

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            DesignTokens.screenHorizontalPadding,
            10,
            DesignTokens.screenHorizontalPadding,
            16,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Modern Studio Header: Tonal Back + Dope Sheet title + Segmented 24/30 fps.
              Row(
                children: [
                  RetroCircleIconButton(
                    icon: Icons.arrow_back_rounded,
                    tooltip: 'Back',
                    variant: RetroStyleVariant.peach,
                    onPressed: () => Navigator.maybePop(context),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Dope Sheet',
                          style: textTheme.headlineSmall?.copyWith(
                            fontSize: 22,
                            color: primaryInk,
                          ),
                        ),
                        Text(
                          '${_previewSession.name} • ${rows.length} keys',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: DesignTokens.monoStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                            color: mutedInk,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  RetroFpsPillSelector(
                    selectedFps: _previewSession.fps,
                    onChanged: _isBusy ? null : _switchPreviewFps,
                  ),
                ],
              ),

              if (_isBusy) ...[
                const SizedBox(height: DesignTokens.spacingSmall),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: const LinearProgressIndicator(minHeight: 3),
                ),
              ],

              const SizedBox(height: 14),

              // Elevated Exposure Sheet Preview Table.
              Expanded(
                child: StudioSurfaceCard(
                  child: Column(
                    children: [
                      // Tinted Inset Table Column Header Bar.
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: DesignTokens.spacingMedium,
                          vertical: 11,
                        ),
                        decoration: BoxDecoration(
                          color: DesignTokens.insetSurface(context),
                          border: Border(
                            bottom: BorderSide(color: hairline, width: 1.0),
                          ),
                        ),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 58,
                              child: Text(
                                'FRAME',
                                style: DesignTokens.sectionKickerStyle(context),
                              ),
                            ),
                            SizedBox(
                              width: 68,
                              child: Text(
                                'TIME',
                                style: DesignTokens.sectionKickerStyle(context),
                              ),
                            ),
                            Expanded(
                              child: Text(
                                'MOUTH SHAPE',
                                style: DesignTokens.sectionKickerStyle(context),
                              ),
                            ),
                            SizedBox(
                              width: 54,
                              child: Text(
                                'HOLD',
                                textAlign: TextAlign.end,
                                style: DesignTokens.sectionKickerStyle(context),
                              ),
                            ),
                          ],
                        ),
                      ),

                      // Scrollable Keyframe Rows.
                      Expanded(
                        child: rows.isEmpty
                            ? Center(
                                child: Text(
                                  'No keyframes available to export.',
                                  style: textTheme.bodyMedium?.copyWith(
                                    color: mutedInk,
                                  ),
                                ),
                              )
                            : ListView.separated(
                                itemCount: rows.length,
                                separatorBuilder: (_, _) =>
                                    Divider(height: 1, color: hairline),
                                itemBuilder: (context, index) {
                                  final row = rows[index];
                                  final shape = VisemeCatalog.getShape(
                                    row.visemeId,
                                  );

                                  return Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: DesignTokens.spacingMedium,
                                      vertical: 9,
                                    ),
                                    child: Row(
                                      children: [
                                        SizedBox(
                                          width: 58,
                                          child: Text(
                                            row.frame.toString().padLeft(
                                              3,
                                              '0',
                                            ),
                                            style: DesignTokens.monoStyle(
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w600,
                                              color: primaryInk,
                                            ),
                                          ),
                                        ),
                                        SizedBox(
                                          width: 68,
                                          child: Text(
                                            '${row.timeSeconds.toStringAsFixed(2)}s',
                                            style: DesignTokens.monoStyle(
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w500,
                                              color: mutedInk,
                                            ),
                                          ),
                                        ),
                                        Expanded(
                                          child: Row(
                                            children: [
                                              VisemeAvatar(
                                                shape: shape,
                                                size: 28,
                                                showBorder: false,
                                              ),
                                              const SizedBox(width: 8),
                                              Flexible(
                                                child: Container(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 9,
                                                        vertical: 4,
                                                      ),
                                                  decoration: BoxDecoration(
                                                    color:
                                                        DesignTokens.insetSurface(
                                                          context,
                                                        ),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          DesignTokens
                                                              .borderRadiusPill,
                                                        ),
                                                  ),
                                                  child: Row(
                                                    mainAxisSize:
                                                        MainAxisSize.min,
                                                    children: [
                                                      Container(
                                                        width: 7,
                                                        height: 7,
                                                        decoration:
                                                            BoxDecoration(
                                                              color: shape
                                                                  .timelineColor,
                                                              shape: BoxShape
                                                                  .circle,
                                                            ),
                                                      ),
                                                      const SizedBox(width: 6),
                                                      Flexible(
                                                        child: Text(
                                                          shape.label,
                                                          maxLines: 1,
                                                          overflow: TextOverflow
                                                              .ellipsis,
                                                          style: textTheme
                                                              .labelMedium
                                                              ?.copyWith(
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w600,
                                                                color:
                                                                    primaryInk,
                                                              ),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        SizedBox(
                                          width: 54,
                                          child: Text(
                                            '${row.holdFrames} fr',
                                            textAlign: TextAlign.end,
                                            style: DesignTokens.monoStyle(
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w500,
                                              color: mutedInk,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 14),

              // Export Actions: Primary Orange PDF, Print Action, Tonal CSV, Hairline Outlined JSON.
              Row(
                children: [
                  Expanded(
                    child: RetroBigPillButton(
                      label: 'Share PDF Dope Sheet',
                      icon: Icons.picture_as_pdf_rounded,
                      variant: RetroStyleVariant.orange,
                      onPressed: _isBusy
                          ? null
                          : () => _runExport(
                              () => _exportService.exportPdf(_previewSession),
                            ),
                    ),
                  ),
                  const SizedBox(width: DesignTokens.spacingSmall),
                  RetroCircleIconButton(
                    icon: Icons.print_rounded,
                    tooltip: 'Print / Save PDF',
                    variant: RetroStyleVariant.peach,
                    size: DesignTokens.primaryButtonHeight,
                    onPressed: _isBusy
                        ? null
                        : () => _runExport(
                            () =>
                                _exportService.printOrSavePdf(_previewSession),
                          ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              RetroBigPillButton(
                label: 'Export CSV Table',
                icon: Icons.table_chart_outlined,
                variant: RetroStyleVariant.peach,
                onPressed: _isBusy
                    ? null
                    : () => _runExport(
                        () => _exportService.exportCsv(_previewSession),
                      ),
              ),
              const SizedBox(height: 10),
              RetroBigPillButton(
                label: 'Export JSON Track',
                icon: Icons.data_object_rounded,
                variant: RetroStyleVariant.outlined,
                onPressed: _isBusy
                    ? null
                    : () => _runExport(
                        () => _exportService.exportJson(_previewSession),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
