import 'dart:async';

import 'package:flutter/material.dart';

import '../config/viseme_catalog.dart';
import '../theme/design_tokens.dart';
import '../widgets/viseme_avatar.dart';

/// Cute, brief startup splash screen displayed when **Mimic** opens.
///
/// Uses the group's original Preston Blair mouth artwork to silently mouth
/// `"Mi-mic!"` (`M/B/P` -> `E` -> `M/B/P` -> `A/I` -> `Rest / etc.`) with
/// instant frame-accurate switching while lighting up a miniature 5-bar Studio
/// Orange LED meter. Respects `reduceMotion` and can be tapped to skip early.
class MimicSplashScreen extends StatefulWidget {
  final bool reduceMotion;
  final Duration duration;
  final VoidCallback onFinished;

  const MimicSplashScreen({
    super.key,
    required this.reduceMotion,
    required this.onFinished,
    this.duration = DesignTokens.splashDuration,
  });

  @override
  State<MimicSplashScreen> createState() => _MimicSplashScreenState();
}

class _MimicSplashScreenState extends State<MimicSplashScreen> {
  /// Five playful warmup frames spelling out "Mi - mic !" with original art.
  /// CUSTOMIZE: Edit viseme IDs or phonetic captions to change the intro greeting.
  static const List<({String visemeId, String cue})> _warmupFrames = [
    (visemeId: 'closed_mbp', cue: 'M…'),
    (visemeId: 'e', cue: 'Mi-'),
    (visemeId: 'closed_mbp', cue: 'Mi-m…'),
    (visemeId: 'wide_ai', cue: 'Mi-mic!'),
    (visemeId: 'rest', cue: 'Ready!'),
  ];

  Timer? _frameTimer;
  Timer? _finishTimer;
  int _stepIndex = 0;
  bool _completed = false;

  @override
  void initState() {
    super.initState();
    if (widget.reduceMotion) {
      _stepIndex = _warmupFrames.length - 1;
    } else {
      final int stepMs = (widget.duration.inMilliseconds / _warmupFrames.length)
          .floor()
          .clamp(120, 400);
      _frameTimer = Timer.periodic(Duration(milliseconds: stepMs), (timer) {
        if (!mounted) return;
        if (_stepIndex < _warmupFrames.length - 1) {
          setState(() {
            _stepIndex++;
          });
        } else {
          timer.cancel();
        }
      });
    }

    _finishTimer = Timer(widget.duration, _complete);
  }

  void _complete() {
    if (_completed) return;
    _completed = true;
    _frameTimer?.cancel();
    _finishTimer?.cancel();
    if (mounted) {
      widget.onFinished();
    }
  }

  @override
  void dispose() {
    _frameTimer?.cancel();
    _finishTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final isDark = DesignTokens.isDark(context);
    final canvas = DesignTokens.canvasSurface(context);
    final cardBg = DesignTokens.cardSurface(context);
    final insetBg = DesignTokens.insetSurface(context);
    final hairline = DesignTokens.hairlineColor(context);
    final primaryInk = DesignTokens.textPrimary(context);
    final mutedInk = DesignTokens.textSecondary(context);

    final activeFrame = _warmupFrames[_stepIndex];
    final activeShape = VisemeCatalog.getShape(activeFrame.visemeId);

    return Scaffold(
      backgroundColor: canvas,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _complete,
        child: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: DesignTokens.spacingLarge,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Cute Mascot Character Tile featuring expressive studio eyes
                  // + instant-switching original Preston Blair mouth art.
                  Container(
                    width: 168,
                    padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(32),
                      border: Border.all(color: hairline, width: 1.0),
                      boxShadow: DesignTokens.cardShadows(context),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Cute expressive studio eyes + blushing cheek dots.
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            _buildCheekDot(isDark),
                            const SizedBox(width: 12),
                            _buildMascotEye(primaryInk),
                            const SizedBox(width: 26),
                            _buildMascotEye(primaryInk),
                            const SizedBox(width: 12),
                            _buildCheekDot(isDark),
                          ],
                        ),
                        const SizedBox(height: 8),
                        VisemeAvatar(
                          shape: activeShape,
                          size: 88,
                          showBorder: false,
                        ),
                        const SizedBox(height: 8),
                        // Speech cue pill ("Mi-mic!").
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: DesignTokens.softOrangeTint(context),
                            borderRadius: BorderRadius.circular(
                              DesignTokens.borderRadiusPill,
                            ),
                          ),
                          child: Text(
                            activeFrame.cue,
                            style: DesignTokens.monoStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: DesignTokens.iconBadgeForeground(context),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 22),

                  // App Name & Studio Subtitle.
                  Text(
                    'Mimic',
                    style: textTheme.headlineLarge?.copyWith(
                      fontSize: 30,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.6,
                      color: primaryInk,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '2D Lip-Sync & Dope Sheet Studio',
                    style: textTheme.bodyMedium?.copyWith(
                      fontSize: 13.5,
                      color: mutedInk,
                    ),
                  ),

                  const SizedBox(height: 24),

                  // Miniature 5-bar Studio Orange LED warmup indicator.
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: insetBg,
                      borderRadius: BorderRadius.circular(
                        DesignTokens.borderRadiusPill,
                      ),
                      border: Border.all(color: hairline, width: 1.0),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: List.generate(_warmupFrames.length, (i) {
                        final isLit = i <= _stepIndex;
                        return Container(
                          width: 14,
                          height: 5,
                          margin: EdgeInsets.only(
                            right: i == _warmupFrames.length - 1 ? 0 : 5,
                          ),
                          decoration: BoxDecoration(
                            color: isLit
                                ? DesignTokens.orangeVibrant
                                : (isDark
                                      ? Colors.white.withAlpha(24)
                                      : DesignTokens.lightMeterInactiveBar),
                            borderRadius: BorderRadius.circular(3),
                          ),
                        );
                      }),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMascotEye(Color ink) {
    return Container(
      width: 9,
      height: 11,
      decoration: BoxDecoration(
        color: ink,
        borderRadius: BorderRadius.circular(99),
      ),
      alignment: const Alignment(-0.35, -0.4),
      child: Container(
        width: 3,
        height: 3,
        decoration: const BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
        ),
      ),
    );
  }

  Widget _buildCheekDot(bool isDark) {
    return Container(
      width: 9,
      height: 5,
      decoration: BoxDecoration(
        color: DesignTokens.orangeVibrant.withAlpha(isDark ? 95 : 85),
        borderRadius: BorderRadius.circular(99),
      ),
    );
  }
}
