import 'package:flutter/material.dart';

import '../models/lesson_card.dart';
import '../theme/design_tokens.dart';
import '../widgets/retro_studio_widgets.dart';

/// Learn Mode screen presenting 5 concise animation lessons on lip-sync
/// fundamentals, timing, anti-flapping holds, and consonant closures.
class LearnScreen extends StatelessWidget {
  const LearnScreen({super.key});

  /// Core 5 lessons required by the CC 206 rubric.
  static const List<LessonCard> lessons = [
    LessonCard(
      title: '1. Mouth Shapes (Visemes)',
      summary: 'Simplify speech into readable visual poses',
      content: 'Animators do not draw a unique mouth for every letter of the alphabet. Instead, the classic Preston Blair 9-shape chart groups speech into clear silhouettes—wide open (A/I), stretched (E), rounded (O, U, W/Q), closed consonants (M/B/P, F/V, L), and a relaxed Rest pose.',
      animatorTip: 'Focus on strong jaw openings and clear lip silhouettes before worrying about subtle tongue details.',
    ),
    LessonCard(
      title: '2. Phonemes vs. Visemes',
      summary: 'Sounds you hear vs. shapes the audience sees',
      content: 'A phoneme is a unit of spoken sound, while a viseme is how that sound looks on a character\'s face. Different phonemes often share one viseme—for example, /m/, /b/, and /p/ sound distinct on an audio track, yet all three use the exact same pressed-lips M/B/P mouth drawing.',
      animatorTip: 'Animate to what the dialogue sounds like phonetically, not how the script word is spelled!',
    ),
    LessonCard(
      title: '3. Timing & Anticipation (1–2 Frames Early)',
      summary: 'The mouth forms the shape slightly before the sound peaks',
      content: 'In real life, our jaw and lips move into position right before air and sound come out. Because the human eye also processes visuals slightly slower than audio, placing key mouth shapes 1 to 2 frames before the waveform peak makes dialogue feel snappy and believable.',
      animatorTip: 'If a character\'s lip sync feels sluggish or "late", shift the whole mouth track 1–2 frames earlier.',
    ),
    LessonCard(
      title: '4. Holds & Avoiding "Mouth Flapping"',
      summary: 'Keep each viseme on screen for at least 2 frames',
      content: 'Switching to a new mouth drawing on every single frame creates distracting "chatter" or mouth flapping that viewers cannot read. Holding each key pose for at least 2 frames (and bridging fast syllables smoothly) keeps the performance natural and legible.',
      animatorTip: 'When two syllables happen back-to-back, pick the stronger accented vowel and let it hold across the weaker beat.',
    ),
    LessonCard(
      title: '5. Consonant Emphasis (M/B/P Closures)',
      summary: 'Never skip full lip closures even in fast dialogue',
      content: 'Bilabial consonants—M, B, and P—physically require both lips to press completely shut to build air pressure. Because Approach A only measures loudness, an amplitude pass cannot detect silent closures automatically, so animators must always key M/B/P (and F/V) closures intentionally.',
      animatorTip: 'Hold an M/B/P closure for 2 frames right before the vowel pops open for crisp, punchy speech.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final primaryInk = DesignTokens.textPrimary(context);
    final mutedInk = DesignTokens.textSecondary(context);

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            // Modern Studio Header with Tonal Back Button.
            Padding(
              padding: const EdgeInsets.fromLTRB(
                DesignTokens.screenHorizontalPadding,
                10,
                DesignTokens.screenHorizontalPadding,
                6,
              ),
              child: Row(
                children: [
                  RetroCircleIconButton(
                    icon: Icons.arrow_back_rounded,
                    tooltip: 'Back',
                    variant: RetroStyleVariant.peach,
                    onPressed: () => Navigator.maybePop(context),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'ANIMATOR GUIDES',
                          style: DesignTokens.sectionKickerStyle(context),
                        ),
                        Text(
                          'Learn Mode',
                          style: textTheme.headlineMedium?.copyWith(
                            color: primaryInk,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.fromLTRB(
                  DesignTokens.screenHorizontalPadding,
                  10,
                  DesignTokens.screenHorizontalPadding,
                  DesignTokens.spacingLarge,
                ),
                itemCount: lessons.length,
                itemBuilder: (context, index) {
                  final lesson = lessons[index];

                  return StudioSurfaceCard(
                    margin: const EdgeInsets.only(bottom: 14),
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: DesignTokens.softOrangeTint(context),
                                borderRadius: BorderRadius.circular(
                                  DesignTokens.borderRadiusPill,
                                ),
                              ),
                              child: Text(
                                'LESSON 0${index + 1}',
                                style: DesignTokens.monoStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                  color: DesignTokens.iconBadgeForeground(
                                    context,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          lesson.title,
                          style: textTheme.titleLarge?.copyWith(
                            fontSize: 17,
                            color: primaryInk,
                          ),
                        ),
                        if (lesson.summary.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            lesson.summary,
                            style: textTheme.bodySmall?.copyWith(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: mutedInk,
                            ),
                          ),
                        ],
                        const SizedBox(height: 10),
                        Text(
                          lesson.content,
                          style: textTheme.bodyMedium?.copyWith(
                            color: primaryInk,
                          ),
                        ),
                        if (lesson.animatorTip.isNotEmpty) ...[
                          const SizedBox(height: 14),
                          Container(
                            padding: const EdgeInsets.all(13),
                            decoration: BoxDecoration(
                              color: DesignTokens.insetSurface(context),
                              borderRadius: BorderRadius.circular(
                                DesignTokens.borderRadiusSmall,
                              ),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Padding(
                                  padding: EdgeInsets.only(top: 1),
                                  child: Icon(
                                    Icons.lightbulb_outline_rounded,
                                    size: 18,
                                    color: DesignTokens.orangeVibrant,
                                  ),
                                ),
                                const SizedBox(width: 9),
                                Expanded(
                                  child: RichText(
                                    text: TextSpan(
                                      style: textTheme.bodySmall?.copyWith(
                                        color: mutedInk,
                                        height: 1.45,
                                      ),
                                      children: [
                                        TextSpan(
                                          text: 'Animator Tip: ',
                                          style: TextStyle(
                                            fontWeight: FontWeight.w600,
                                            color: primaryInk,
                                          ),
                                        ),
                                        TextSpan(text: lesson.animatorTip),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
