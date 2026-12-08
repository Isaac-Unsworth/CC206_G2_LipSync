import 'package:flutter/material.dart';

import '../models/glossary_term.dart';
import '../theme/design_tokens.dart';

/// Reference glossary defining the 7 core lip-sync animation terms required
/// by the CC 206 rubric.
class GlossaryScreen extends StatelessWidget {
  const GlossaryScreen({super.key});

  static const List<GlossaryTerm> terms = [
    GlossaryTerm(
      term: 'Viseme',
      definition: 'The distinct visual mouth shape seen on a character\'s face while pronouncing a group of related speech sounds.',
      example: 'The single "M/B/P" viseme covers /m/, /b/, and /p/.',
    ),
    GlossaryTerm(
      term: 'Phoneme',
      definition: 'The smallest unit of spoken sound in a language that distinguishes one word from another.',
      example: 'The /b/ in "bat" vs. the /k/ in "cat".',
    ),
    GlossaryTerm(
      term: 'Key',
      definition: 'A primary storytelling drawing or mouth pose placed at a specific timeline frame to mark a change in expression or sound.',
      example: 'Setting an "A/I" key at frame 12 where the vowel peaks.',
    ),
    GlossaryTerm(
      term: 'Hold',
      definition: 'Keeping the same mouth shape active across multiple consecutive frames (>= 2 frames) so the pose reads clearly without flapping.',
      example: 'Holding the "O" viseme from frame 18 through frame 22.',
    ),
    GlossaryTerm(
      term: 'Anticipation',
      definition: 'Placing a mouth shape 1–2 frames earlier than the acoustic sound peak to match real-world jaw preparation and viewer perception.',
      example:
          'Triggering a wide vowel at frame 9 for an audio peak on frame 10.',
    ),
    GlossaryTerm(
      term: 'Exposure Sheet (Dope Sheet)',
      definition: 'A frame-by-frame production chart listing dialogue timing, mouth shape assignments, and hold durations for animators.',
      example: 'Exported from this app as CSV, JSON, or printable PDF tables.',
    ),
    GlossaryTerm(
      term: 'Frame Rate',
      definition: 'The number of individual animation frames displayed per second of playback—commonly 24 fps for film/2D animation and 30 fps for broadcast/video.',
      example:
          'At 24 fps, 1.5 seconds corresponds to floor(1.5 * 24) = frame 36.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Lip-Sync Glossary')),
      body: ListView.builder(
        padding: const EdgeInsets.all(DesignTokens.spacingMedium),
        itemCount: terms.length,
        itemBuilder: (context, index) {
          final item = terms[index];
          return Card(
            margin: const EdgeInsets.only(bottom: DesignTokens.spacingSmall),
            child: Padding(
              padding: const EdgeInsets.all(DesignTokens.spacingMedium),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.term,
                    style: textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: scheme.primary,
                    ),
                  ),
                  const SizedBox(height: DesignTokens.spacingXs),
                  Text(item.definition, style: textTheme.bodyMedium),
                  if (item.example.isNotEmpty) ...[
                    const SizedBox(height: DesignTokens.spacingSmall),
                    Text(
                      'Example: ${item.example}',
                      style: textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontStyle: FontStyle.italic,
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
