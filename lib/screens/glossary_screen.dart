import 'package:flutter/material.dart';

import '../models/glossary_term.dart';
import '../theme/design_tokens.dart';
import '../widgets/retro_studio_widgets.dart';

/// Reference glossary defining the 7 core lip-sync animation terms required
/// by the CC 206 rubric, complete with a clean soft-filled pill search bar.
class GlossaryScreen extends StatefulWidget {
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
      definition: 'Keeping the same mouth shape active across multiple consecutive frames (≥ 2 frames) so the pose reads clearly without flapping.',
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
  State<GlossaryScreen> createState() => _GlossaryScreenState();
}

class _GlossaryScreenState extends State<GlossaryScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final primaryInk = DesignTokens.textPrimary(context);
    final mutedInk = DesignTokens.textSecondary(context);

    final filtered = GlossaryScreen.terms.where((item) {
      if (_query.isEmpty) return true;
      final q = _query.toLowerCase();
      return item.term.toLowerCase().contains(q) ||
          item.definition.toLowerCase().contains(q) ||
          item.example.toLowerCase().contains(q);
    }).toList();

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
                10,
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
                          'TERMINOLOGY',
                          style: DesignTokens.sectionKickerStyle(context),
                        ),
                        Text(
                          'Lip-Sync Glossary',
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

            // Soft-filled Pill Search Bar without divider line.
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: DesignTokens.screenHorizontalPadding,
              ),
              child: RetroSearchPillBar(
                controller: _searchController,
                hintText: 'Filter 7 animation terms…',
                onChanged: (val) => setState(() => _query = val.trim()),
                onClear: () {
                  _searchController.clear();
                  setState(() => _query = '');
                },
              ),
            ),

            const SizedBox(height: 10),

            Expanded(
              child: filtered.isEmpty
                  ? Center(
                      child: Text(
                        'No glossary terms match "$_query".',
                        style: textTheme.bodyMedium?.copyWith(color: mutedInk),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(
                        DesignTokens.screenHorizontalPadding,
                        6,
                        DesignTokens.screenHorizontalPadding,
                        DesignTokens.spacingLarge,
                      ),
                      itemCount: filtered.length,
                      itemBuilder: (context, index) {
                        final item = filtered[index];

                        return StudioSurfaceCard(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    width: 8,
                                    height: 8,
                                    decoration: const BoxDecoration(
                                      color: DesignTokens.orangeVibrant,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      item.term,
                                      style: textTheme.titleMedium?.copyWith(
                                        fontSize: 16,
                                        color: primaryInk,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                item.definition,
                                style: textTheme.bodyMedium?.copyWith(
                                  color: primaryInk,
                                ),
                              ),
                              if (item.example.isNotEmpty) ...[
                                const SizedBox(height: 10),
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 9,
                                  ),
                                  decoration: BoxDecoration(
                                    color: DesignTokens.insetSurface(context),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    'Example: ${item.example}',
                                    style: textTheme.bodySmall?.copyWith(
                                      color: mutedInk,
                                    ),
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
