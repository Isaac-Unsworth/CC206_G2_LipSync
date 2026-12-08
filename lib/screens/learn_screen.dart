import 'package:flutter/material.dart';

import '../models/lesson_card.dart';
import '../theme/design_tokens.dart';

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
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Learn Mode')),
      body: ListView.builder(
        padding: const EdgeInsets.all(DesignTokens.spacingMedium),
        itemCount: lessons.length,
        itemBuilder: (context, index) {
          final lesson = lessons[index];
          return Card(
            margin: const EdgeInsets.only(bottom: DesignTokens.spacingMedium),
            child: Padding(
              padding: const EdgeInsets.all(DesignTokens.spacingMedium),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    lesson.title,
                    style: textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: scheme.primary,
                    ),
                  ),
                  if (lesson.summary.isNotEmpty) ...[
                    const SizedBox(height: DesignTokens.spacingXs),
                    Text(
                      lesson.summary,
                      style: textTheme.labelLarge?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                  const SizedBox(height: DesignTokens.spacingSmall),
                  Text(lesson.content, style: textTheme.bodyMedium),
                  if (lesson.animatorTip.isNotEmpty) ...[
                    const SizedBox(height: DesignTokens.spacingMedium),
                    Container(
                      padding: const EdgeInsets.all(DesignTokens.spacingSmall),
                      decoration: BoxDecoration(
                        color: scheme.secondaryContainer.withAlpha(130),
                        borderRadius: BorderRadius.circular(
                          DesignTokens.borderRadiusSmall,
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.lightbulb_outline,
                            size: 18,
                            color: scheme.onSecondaryContainer,
                          ),
                          const SizedBox(width: DesignTokens.spacingSmall),
                          Expanded(
                            child: Text(
                              'Animator Tip: ${lesson.animatorTip}',
                              style: textTheme.bodySmall?.copyWith(
                                color: scheme.onSecondaryContainer,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
