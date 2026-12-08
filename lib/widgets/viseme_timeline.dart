import 'dart:math';

import 'package:flutter/material.dart';

import '../config/viseme_catalog.dart';
import '../models/viseme_key.dart';
import '../theme/design_tokens.dart';

/// Horizontally scrollable exposure-sheet timeline displaying color-coded
/// Preston Blair viseme blocks, frame ruler ticks, optional A–B loop markers,
/// and a synchronized playhead driven by actual audio position.
class VisemeTimeline extends StatefulWidget {
  final List<VisemeKey> mouthTrack;
  final Duration position;
  final Duration duration;
  final int fps;
  final Duration? loopStart;
  final Duration? loopEnd;
  final bool isLoopActive;
  final ValueChanged<Duration> onSeek;

  const VisemeTimeline({
    super.key,
    required this.mouthTrack,
    required this.position,
    required this.duration,
    required this.fps,
    required this.onSeek,
    this.loopStart,
    this.loopEnd,
    this.isLoopActive = false,
  });

  @override
  State<VisemeTimeline> createState() => _VisemeTimelineState();
}

class _VisemeTimelineState extends State<VisemeTimeline> {
  final ScrollController _scrollController = ScrollController();
  double _lastViewportWidth = 0;

  @override
  void didUpdateWidget(covariant VisemeTimeline oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.position != widget.position && _scrollController.hasClients) {
      _keepPlayheadVisible();
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  /// Gently scrolls the timeline when the playhead nears the right/left edge.
  void _keepPlayheadVisible() {
    if (_lastViewportWidth <= 0) return;
    final totalWidth = _computeTrackWidth(_lastViewportWidth);
    final durationMs = max(1, widget.duration.inMilliseconds);
    final playheadX =
        (widget.position.inMilliseconds / durationMs).clamp(0.0, 1.0) *
        totalWidth;

    final currentScroll = _scrollController.offset;
    final rightThreshold = currentScroll + _lastViewportWidth * 0.82;
    final leftThreshold = currentScroll + _lastViewportWidth * 0.12;

    if (playheadX > rightThreshold || playheadX < leftThreshold) {
      final target = (playheadX - _lastViewportWidth * 0.25).clamp(
        0.0,
        _scrollController.position.maxScrollExtent,
      );
      _scrollController.jumpTo(target);
    }
  }

  int get _totalFrames =>
      max(1, (widget.duration.inMilliseconds * widget.fps) ~/ 1000 + 1);

  double _computeTrackWidth(double viewportWidth) {
    return max(viewportWidth, _totalFrames * DesignTokens.pixelsPerFrame);
  }

  /// Converts a horizontal tap/drag offset on the track into an audio timestamp.
  void _seekAtDx(double dx, double trackWidth) {
    if (trackWidth <= 0 || widget.duration.inMilliseconds <= 0) return;
    final fraction = (dx / trackWidth).clamp(0.0, 1.0);
    final targetMs = (fraction * widget.duration.inMilliseconds).round();
    widget.onSeek(Duration(milliseconds: targetMs));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final totalFrames = _totalFrames;
    final durationMs = max(1, widget.duration.inMilliseconds);

    return LayoutBuilder(
      builder: (context, constraints) {
        _lastViewportWidth = constraints.maxWidth;
        final trackWidth = _computeTrackWidth(constraints.maxWidth);
        final playheadX =
            (widget.position.inMilliseconds / durationMs).clamp(0.0, 1.0) *
            trackWidth;

        return Container(
          height: DesignTokens.timelineHeight + 26,
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(DesignTokens.borderRadius),
            border: Border.all(color: scheme.outlineVariant),
          ),
          clipBehavior: Clip.antiAlias,
          child: Scrollbar(
            controller: _scrollController,
            thumbVisibility: trackWidth > constraints.maxWidth,
            child: SingleChildScrollView(
              controller: _scrollController,
              scrollDirection: Axis.horizontal,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (details) =>
                    _seekAtDx(details.localPosition.dx, trackWidth),
                onHorizontalDragUpdate: (details) =>
                    _seekAtDx(details.localPosition.dx, trackWidth),
                child: SizedBox(
                  width: trackWidth,
                  height: DesignTokens.timelineHeight + 26,
                  child: Stack(
                    children: [
                      // Top frame ruler (ticks every 5 frames).
                      Positioned(
                        left: 0,
                        right: 0,
                        top: 0,
                        height: 22,
                        child: CustomPaint(
                          painter: _FrameRulerPainter(
                            totalFrames: totalFrames,
                            textColor: scheme.onSurfaceVariant,
                            tickColor: scheme.outlineVariant,
                          ),
                        ),
                      ),

                      // Color-coded viseme keyframe blocks.
                      ...List.generate(widget.mouthTrack.length, (index) {
                        final key = widget.mouthTrack[index];
                        final nextFrame = index < widget.mouthTrack.length - 1
                            ? widget.mouthTrack[index + 1].frame
                            : totalFrames;
                        final spanFrames = max(1, nextFrame - key.frame);
                        final left = (key.frame / totalFrames) * trackWidth;
                        final width = max(
                          4.0,
                          (spanFrames / totalFrames) * trackWidth,
                        );
                        final shape = VisemeCatalog.getShape(key.visemeId);
                        final fgColor =
                            ThemeData.estimateBrightnessForColor(
                                  shape.timelineColor,
                                ) ==
                                Brightness.dark
                            ? Colors.white
                            : Colors.black87;

                        return Positioned(
                          left: left,
                          width: width,
                          top: 22,
                          bottom: 4,
                          child: Container(
                            margin: const EdgeInsets.symmetric(horizontal: 0.5),
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            decoration: BoxDecoration(
                              color: shape.timelineColor,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            alignment: Alignment.centerLeft,
                            child: width >= 28
                                ? Text(
                                    shape.label,
                                    maxLines: 1,
                                    overflow: TextOverflow.clip,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: fgColor,
                                    ),
                                  )
                                : null,
                          ),
                        );
                      }),

                      // Optional A-B loop selection overlay.
                      if (widget.loopStart != null &&
                          widget.loopEnd != null &&
                          widget.loopEnd! > widget.loopStart!)
                        Positioned(
                          left:
                              (widget.loopStart!.inMilliseconds / durationMs)
                                  .clamp(0.0, 1.0) *
                              trackWidth,
                          width:
                              ((widget.loopEnd! - widget.loopStart!)
                                          .inMilliseconds /
                                      durationMs)
                                  .clamp(0.0, 1.0) *
                              trackWidth,
                          top: 0,
                          bottom: 0,
                          child: IgnorePointer(
                            child: Container(
                              decoration: BoxDecoration(
                                color: widget.isLoopActive
                                    ? scheme.primary.withAlpha(45)
                                    : scheme.outline.withAlpha(25),
                                border: Border.symmetric(
                                  vertical: BorderSide(
                                    color: widget.isLoopActive
                                        ? scheme.primary
                                        : scheme.outline,
                                    width: 2.5,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),

                      // Synchronized moving playhead needle.
                      Positioned(
                        left: (playheadX - 1.5).clamp(0.0, trackWidth - 3.0),
                        top: 0,
                        bottom: 0,
                        child: IgnorePointer(
                          child: Column(
                            children: [
                              Container(
                                width: 9,
                                height: 9,
                                decoration: const BoxDecoration(
                                  color: Colors.redAccent,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              Expanded(
                                child: Container(
                                  width: 2.5,
                                  color: Colors.redAccent,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Draws frame numbers and tick marks across the top edge of the timeline.
class _FrameRulerPainter extends CustomPainter {
  final int totalFrames;
  final Color textColor;
  final Color tickColor;

  const _FrameRulerPainter({
    required this.totalFrames,
    required this.textColor,
    required this.tickColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (totalFrames <= 0 || size.width <= 0) return;

    final tickPaint = Paint()
      ..color = tickColor
      ..strokeWidth = 1;

    final double pxPerFrame = size.width / totalFrames;
    final int labelStep = pxPerFrame >= 14 ? 5 : (pxPerFrame >= 6 ? 10 : 25);

    for (int f = 0; f <= totalFrames; f++) {
      final double x = f * pxPerFrame;
      final bool isMajor = f % labelStep == 0;
      canvas.drawLine(
        Offset(x, isMajor ? 12 : 17),
        Offset(x, size.height),
        tickPaint,
      );

      if (isMajor && x < size.width - 18) {
        final tp = TextPainter(
          text: TextSpan(
            text: 'f$f',
            style: TextStyle(fontSize: 9.5, color: textColor),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, Offset(x + 2, 1));
      }
    }
  }

  @override
  bool shouldRepaint(covariant _FrameRulerPainter oldDelegate) {
    return oldDelegate.totalFrames != totalFrames ||
        oldDelegate.textColor != textColor;
  }
}
