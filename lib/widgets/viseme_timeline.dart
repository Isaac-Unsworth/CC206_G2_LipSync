import 'dart:math';

import 'package:flutter/material.dart';

import '../config/viseme_catalog.dart';
import '../models/viseme_key.dart';
import '../theme/design_tokens.dart';

/// Curved Arc Viseme Timeline paired with a `< [====] >` Tonal Pill Scrollbar.
///
/// Renders color-coded Preston Blair viseme capsules along a refined studio
/// arc rail, a synchronized moving playhead pointer, optional A–B loop range
/// highlighting, and frame-accurate tap/drag scrubbing driven by `positionStream`.
class VisemeTimeline extends StatelessWidget {
  final List<VisemeKey> mouthTrack;
  final Duration position;
  final Duration duration;
  final int fps;
  final Duration? loopStart;
  final Duration? loopEnd;
  final bool isLoopActive;
  final ValueChanged<Duration> onSeek;

  /// Number of frames visible simultaneously across the arc window for longer
  /// clips so individual viseme capsules remain wide and legible.
  static const int _maxWindowFrames = 54;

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

  int get _totalFrames => max(1, (duration.inMilliseconds * fps) ~/ 1000 + 1);

  int get _currentFrame =>
      ((position.inMilliseconds * fps) ~/ 1000).clamp(0, _totalFrames);

  /// Computes the `[windowStartFrame, windowEndFrame]` slice currently shown
  /// across the arc curve, sliding smoothly as playback progresses.
  (double, double) _visibleFrameWindow() {
    final total = _totalFrames.toDouble();
    final windowSpan = min(total, _maxWindowFrames.toDouble());
    if (total <= windowSpan) {
      return (0.0, total);
    }
    final exactFrame = (position.inMilliseconds * fps) / 1000.0;
    final start = (exactFrame - windowSpan * 0.42).clamp(
      0.0,
      total - windowSpan,
    );
    return (start, start + windowSpan);
  }

  /// Seeks when the user taps or drags directly along the curved timeline rail.
  void _handleSmileArcGesture(double localDx, double width) {
    if (width <= 0 || duration.inMilliseconds <= 0) return;
    const padX = 34.0;
    final usable = max(1.0, width - padX * 2);
    final t = ((localDx - padX) / usable).clamp(0.0, 1.0);

    final (winStart, winEnd) = _visibleFrameWindow();
    final targetFrame = winStart + t * (winEnd - winStart);
    final targetMs = ((targetFrame / fps) * 1000.0).round().clamp(
      0,
      duration.inMilliseconds,
    );
    onSeek(Duration(milliseconds: targetMs));
  }

  /// Seeks across the entire clip `[0..duration]` from the bottom pill scrollbar.
  void _handleScrollbarGesture(double localDx, double trackWidth) {
    if (trackWidth <= 0 || duration.inMilliseconds <= 0) return;
    final fraction = (localDx / trackWidth).clamp(0.0, 1.0);
    final targetMs = (fraction * duration.inMilliseconds).round();
    onSeek(Duration(milliseconds: targetMs));
  }

  /// Steps the playhead backward or forward by ~12 frames via `<` or `>`.
  void _stepWindow(int direction) {
    if (duration.inMilliseconds <= 0) return;
    final deltaMs = ((12 * 1000) / fps).round() * direction;
    final nextMs = (position.inMilliseconds + deltaMs).clamp(
      0,
      duration.inMilliseconds,
    );
    onSeek(Duration(milliseconds: nextMs));
  }

  /// Short uppercase badge printed inside each rounded viseme capsule.
  static String compactBadgeForViseme(String visemeId) {
    switch (visemeId) {
      case 'rest':
        return 'R';
      case 'wide_ai':
        return 'A/I';
      case 'e':
        return 'E';
      case 'o':
        return 'O';
      case 'u':
        return 'U';
      case 'closed_mbp':
        return 'M';
      case 'fv':
        return 'F/V';
      case 'l':
        return 'L';
      case 'wq':
        return 'W/Q';
      default:
        return visemeId.toUpperCase();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = DesignTokens.isDark(context);
    final insetBg = DesignTokens.insetSurface(context);
    final hairline = DesignTokens.hairlineColor(context);
    final mutedInk = DesignTokens.textSecondary(context);
    final railColor = isDark
        ? Colors.white.withAlpha(45)
        : DesignTokens.espressoInk.withAlpha(40);

    final durationMs = max(1, duration.inMilliseconds);
    final progress = (position.inMilliseconds / durationMs).clamp(0.0, 1.0);
    final (winStart, winEnd) = _visibleFrameWindow();

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // 1. Curved Viseme Capsule Timeline Canvas.
        SizedBox(
          height: DesignTokens.timelineHeight,
          width: double.infinity,
          child: LayoutBuilder(
            builder: (context, constraints) {
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (d) => _handleSmileArcGesture(
                  d.localPosition.dx,
                  constraints.maxWidth,
                ),
                onHorizontalDragUpdate: (d) => _handleSmileArcGesture(
                  d.localPosition.dx,
                  constraints.maxWidth,
                ),
                child: CustomPaint(
                  size: Size(constraints.maxWidth, DesignTokens.timelineHeight),
                  painter: _SmileTimelinePainter(
                    mouthTrack: mouthTrack,
                    totalFrames: _totalFrames,
                    currentFrame: _currentFrame,
                    exactFrame: (position.inMilliseconds * fps) / 1000.0,
                    windowStartFrame: winStart,
                    windowEndFrame: winEnd,
                    fps: fps,
                    loopStart: loopStart,
                    loopEnd: loopEnd,
                    isLoopActive: isLoopActive,
                    railColor: railColor,
                    labelColor: mutedInk,
                    activeRingColor: isDark
                        ? Colors.white
                        : DesignTokens.espressoInk,
                  ),
                ),
              );
            },
          ),
        ),

        const SizedBox(height: DesignTokens.spacingXs),

        // 2. `< [====] >` Sleek Tonal Horizontal Pill Scrollbar (48dp touch height).
        SizedBox(
          height: DesignTokens.minTouchTarget,
          child: Container(
            margin: const EdgeInsets.symmetric(vertical: 6),
            decoration: BoxDecoration(
              color: insetBg,
              borderRadius: BorderRadius.circular(
                DesignTokens.borderRadiusPill,
              ),
              border: Border.all(color: hairline, width: 1.0),
            ),
            child: Row(
              children: [
                Semantics(
                  button: true,
                  label: 'Scroll timeline backward',
                  child: InkWell(
                    borderRadius: BorderRadius.circular(
                      DesignTokens.borderRadiusPill,
                    ),
                    onTap: () => _stepWindow(-1),
                    child: SizedBox(
                      width: DesignTokens.minTouchTarget,
                      height: DesignTokens.minTouchTarget,
                      child: Icon(
                        Icons.chevron_left_rounded,
                        color: mutedInk,
                        size: 22,
                      ),
                    ),
                  ),
                ),

                // Draggable Studio Orange Pill Thumb inside the inset track.
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, barConstraints) {
                      final barWidth = max(1.0, barConstraints.maxWidth);
                      final windowRatio =
                          ((winEnd - winStart) / max(1, _totalFrames)).clamp(
                            0.22,
                            0.45,
                          );
                      final thumbWidth = (barWidth * windowRatio)
                          .clamp(48.0, max(48.0, barWidth * 0.5))
                          .toDouble();
                      final maxTravel = max(0.0, barWidth - thumbWidth);
                      final thumbLeft = progress * maxTravel;

                      return GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTapDown: (d) => _handleScrollbarGesture(
                          d.localPosition.dx,
                          barWidth,
                        ),
                        onHorizontalDragUpdate: (d) => _handleScrollbarGesture(
                          d.localPosition.dx,
                          barWidth,
                        ),
                        child: Stack(
                          alignment: Alignment.centerLeft,
                          children: [
                            Positioned(
                              left: thumbLeft,
                              width: thumbWidth,
                              top: 5,
                              bottom: 5,
                              child: Container(
                                decoration: BoxDecoration(
                                  color: DesignTokens.orangeVibrant,
                                  borderRadius: BorderRadius.circular(
                                    DesignTokens.borderRadiusPill,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),

                Semantics(
                  button: true,
                  label: 'Scroll timeline forward',
                  child: InkWell(
                    borderRadius: BorderRadius.circular(
                      DesignTokens.borderRadiusPill,
                    ),
                    onTap: () => _stepWindow(1),
                    child: SizedBox(
                      width: DesignTokens.minTouchTarget,
                      height: DesignTokens.minTouchTarget,
                      child: Icon(
                        Icons.chevron_right_rounded,
                        color: mutedInk,
                        size: 22,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// CustomPainter rendering the subtle `TIMELINE` eyebrow kicker, precision
/// curved rail, color-coded tangentially rotated Preston Blair viseme capsules,
/// A–B loop highlight arc, and synchronized playhead needle.
class _SmileTimelinePainter extends CustomPainter {
  final List<VisemeKey> mouthTrack;
  final int totalFrames;
  final int currentFrame;
  final double exactFrame;
  final double windowStartFrame;
  final double windowEndFrame;
  final int fps;
  final Duration? loopStart;
  final Duration? loopEnd;
  final bool isLoopActive;
  final Color railColor;
  final Color labelColor;
  final Color activeRingColor;

  const _SmileTimelinePainter({
    required this.mouthTrack,
    required this.totalFrames,
    required this.currentFrame,
    required this.exactFrame,
    required this.windowStartFrame,
    required this.windowEndFrame,
    required this.fps,
    required this.loopStart,
    required this.loopEnd,
    required this.isLoopActive,
    required this.railColor,
    required this.labelColor,
    required this.activeRingColor,
  });

  Offset _bezierPoint(Offset p0, Offset p1, Offset p2, double t) {
    final u = 1.0 - t;
    return Offset(
      u * u * p0.dx + 2 * u * t * p1.dx + t * t * p2.dx,
      u * u * p0.dy + 2 * u * t * p1.dy + t * t * p2.dy,
    );
  }

  double _bezierAngle(Offset p0, Offset p1, Offset p2, double t) {
    final dx = 2 * (1 - t) * (p1.dx - p0.dx) + 2 * t * (p2.dx - p1.dx);
    final dy = 2 * (1 - t) * (p1.dy - p0.dy) + 2 * t * (p2.dy - p1.dy);
    return atan2(dy, dx);
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;

    // 1. Subtle 11px tracked `TIMELINE` section eyebrow centered above the arc.
    final titlePainter = TextPainter(
      text: TextSpan(
        text: 'TIMELINE',
        style: TextStyle(
          fontFamily: DesignTokens.sansFontFamily,
          fontSize: 11,
          fontWeight: FontWeight.w600,
          letterSpacing: 1.4,
          color: labelColor,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    titlePainter.paint(
      canvas,
      Offset((size.width - titlePainter.width) / 2, 6),
    );

    const padX = 30.0;
    final p0 = Offset(padX, 50);
    final p1 = Offset(size.width / 2, 140);
    final p2 = Offset(size.width - padX, 50);

    // 2. Optional A–B Loop Range highlight along the arc rail.
    final winSpan = max(1.0, windowEndFrame - windowStartFrame);
    if (loopStart != null && loopEnd != null && loopEnd! > loopStart!) {
      final loopStartFrame = (loopStart!.inMilliseconds * fps) / 1000.0;
      final loopEndFrame = (loopEnd!.inMilliseconds * fps) / 1000.0;
      final tA = ((loopStartFrame - windowStartFrame) / winSpan).clamp(
        0.0,
        1.0,
      );
      final tB = ((loopEndFrame - windowStartFrame) / winSpan).clamp(0.0, 1.0);
      if (tB > tA) {
        final loopPath = Path();
        const steps = 24;
        for (int s = 0; s <= steps; s++) {
          final t = tA + (tB - tA) * (s / steps);
          final pt = _bezierPoint(p0, p1, p2, t);
          if (s == 0) {
            loopPath.moveTo(pt.dx, pt.dy);
          } else {
            loopPath.lineTo(pt.dx, pt.dy);
          }
        }
        final loopPaint = Paint()
          ..color = isLoopActive
              ? DesignTokens.orangeVibrant.withAlpha(75)
              : DesignTokens.orangeVibrant.withAlpha(35)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 14
          ..strokeCap = StrokeCap.round;
        canvas.drawPath(loopPath, loopPaint);
      }
    }

    // 3. Precision Hairline Arc Rail + End Tick Stoppers.
    final railPaint = Paint()
      ..color = railColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;

    final smilePath = Path()
      ..moveTo(p0.dx, p0.dy)
      ..quadraticBezierTo(p1.dx, p1.dy, p2.dx, p2.dy);
    canvas.drawPath(smilePath, railPaint);

    _paintEndStopper(canvas, p0, _bezierAngle(p0, p1, p2, 0.0), railPaint);
    _paintEndStopper(canvas, p2, _bezierAngle(p0, p1, p2, 1.0), railPaint);

    // 4. Color-coded Viseme Keyframe Capsules along the arc.
    final tracks = mouthTrack.isEmpty
        ? const [VisemeKey(frame: 0, visemeId: 'rest')]
        : mouthTrack;

    int activeIndex = 0;
    for (int i = 0; i < tracks.length; i++) {
      if (tracks[i].frame <= currentFrame) {
        activeIndex = i;
      } else {
        break;
      }
    }

    final drawOrder = <int>[
      for (int i = 0; i < tracks.length; i++)
        if (i != activeIndex) i,
      if (tracks.isNotEmpty) activeIndex,
    ];

    for (final i in drawOrder) {
      final key = tracks[i];
      final nextFrame = i < tracks.length - 1
          ? tracks[i + 1].frame
          : totalFrames;
      final segStart = key.frame.toDouble();
      final segEnd = max(segStart + 1.0, nextFrame.toDouble());

      if (segEnd < windowStartFrame || segStart > windowEndFrame) continue;

      final clippedStart = segStart.clamp(windowStartFrame, windowEndFrame);
      final clippedEnd = segEnd.clamp(windowStartFrame, windowEndFrame);
      final midFrame = (clippedStart + clippedEnd) / 2.0;
      final t = ((midFrame - windowStartFrame) / winSpan).clamp(0.05, 0.95);

      final center = _bezierPoint(p0, p1, p2, t);
      final angle = _bezierAngle(p0, p1, p2, t);
      final isActive = i == activeIndex;

      final visibleSpanRatio = (clippedEnd - clippedStart) / winSpan;
      final beadWidth = (visibleSpanRatio * (size.width - padX * 2) * 0.88)
          .clamp(34.0, 68.0);
      final beadHeight = isActive ? 52.0 : 44.0;

      final shape = VisemeCatalog.getShape(key.visemeId);
      final badge = VisemeTimeline.compactBadgeForViseme(key.visemeId);
      final isDarkFill =
          ThemeData.estimateBrightnessForColor(shape.timelineColor) ==
          Brightness.dark;
      final textColor = key.visemeId == 'wide_ai' || isDarkFill
          ? Colors.white
          : DesignTokens.espressoInk;

      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(angle);

      final beadRect = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset.zero,
          width: beadWidth,
          height: beadHeight,
        ),
        const Radius.circular(13),
      );

      // Subtle shadow beneath capsule
      canvas.drawRRect(
        beadRect.shift(const Offset(0, 2)),
        Paint()
          ..color = Colors.black.withAlpha(isActive ? 36 : 16)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
      );

      canvas.drawRRect(
        beadRect,
        Paint()
          ..color = shape.timelineColor
          ..style = PaintingStyle.fill,
      );

      if (isActive) {
        canvas.drawRRect(
          beadRect,
          Paint()
            ..color = activeRingColor
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.0,
        );
      }

      final badgePainter = TextPainter(
        text: TextSpan(
          text: badge,
          style: TextStyle(
            fontFamily: DesignTokens.sansFontFamily,
            fontSize: badge.length > 2 ? 12.5 : 15.0,
            fontWeight: FontWeight.w700,
            color: textColor,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      badgePainter.paint(
        canvas,
        Offset(
          -badgePainter.width / 2,
          -badgePainter.height / 2 - (isActive ? 5 : 0),
        ),
      );

      if (isActive) {
        final framePainter = TextPainter(
          text: TextSpan(
            text: 'f${key.frame}',
            style: DesignTokens.monoStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w600,
              color: textColor.withAlpha(230),
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        framePainter.paint(
          canvas,
          Offset(-framePainter.width / 2, beadHeight / 2 - 14),
        );
      }

      canvas.restore();
    }

    // 5. Synchronized Moving Playhead Marker along the arc curve.
    final playheadT = ((exactFrame - windowStartFrame) / winSpan).clamp(
      0.03,
      0.97,
    );
    final playheadPt = _bezierPoint(p0, p1, p2, playheadT);
    final playheadAngle = _bezierAngle(p0, p1, p2, playheadT);

    canvas.save();
    canvas.translate(playheadPt.dx, playheadPt.dy);
    canvas.rotate(playheadAngle);
    final pointerPath = Path()
      ..moveTo(0, -28)
      ..lineTo(-6.5, -39)
      ..lineTo(6.5, -39)
      ..close();
    canvas.drawPath(pointerPath, Paint()..color = DesignTokens.orangeVibrant);
    canvas.restore();
  }

  void _paintEndStopper(
    Canvas canvas,
    Offset endpoint,
    double tangentAngle,
    Paint railPaint,
  ) {
    final normalAngle = tangentAngle + pi / 2;
    const halfLen = 9.0;
    final dx = cos(normalAngle) * halfLen;
    final dy = sin(normalAngle) * halfLen;
    canvas.drawLine(
      Offset(endpoint.dx - dx, endpoint.dy - dy),
      Offset(endpoint.dx + dx, endpoint.dy + dy),
      railPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _SmileTimelinePainter oldDelegate) {
    return oldDelegate.exactFrame != exactFrame ||
        oldDelegate.currentFrame != currentFrame ||
        oldDelegate.mouthTrack != mouthTrack ||
        oldDelegate.totalFrames != totalFrames ||
        oldDelegate.isLoopActive != isLoopActive ||
        oldDelegate.loopStart != loopStart ||
        oldDelegate.loopEnd != loopEnd ||
        oldDelegate.railColor != railColor;
  }
}
