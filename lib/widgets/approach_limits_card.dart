import 'package:flutter/material.dart';

import '../config/viseme_catalog.dart';
import '../theme/design_tokens.dart';

/// Displays an honest summary of Approach A (Amplitude-based) lip sync,
/// its smoothing/anticipation rules, its known limitations, and the local-only
/// privacy guarantee.
class ApproachLimitsCard extends StatelessWidget {
  final bool showPrivacyNote;
  final bool initiallyExpanded;

  const ApproachLimitsCard({
    super.key,
    this.showPrivacyNote = false,
    this.initiallyExpanded = false,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Card(
      margin: EdgeInsets.zero,
      child: ExpansionTile(
        initiallyExpanded: initiallyExpanded,
        leading: Icon(Icons.graphic_eq, color: scheme.primary),
        title: Text(
          VisemeCatalog.approachLabel,
          style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
        ),
        subtitle: const Text(
          'Maps WAV loudness (dBFS) to mouth openness with >=2-frame holds & 1-frame anticipation',
        ),
        childrenPadding: const EdgeInsets.fromLTRB(
          DesignTokens.spacingMedium,
          0,
          DesignTokens.spacingMedium,
          DesignTokens.spacingMedium,
        ),
        children: [
          const Divider(),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'Known Method Limitations:',
              style: textTheme.labelLarge?.copyWith(
                color: scheme.error,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(height: DesignTokens.spacingXs),
          ...VisemeCatalog.approachLimitations.map(
            (limit) => Padding(
              padding: const EdgeInsets.only(bottom: DesignTokens.spacingXs),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('• ', style: TextStyle(color: scheme.error)),
                  Expanded(child: Text(limit, style: textTheme.bodySmall)),
                ],
              ),
            ),
          ),
          if (showPrivacyNote) ...[
            const SizedBox(height: DesignTokens.spacingSmall),
            Container(
              padding: const EdgeInsets.all(DesignTokens.spacingSmall),
              decoration: BoxDecoration(
                color: scheme.secondaryContainer.withAlpha(120),
                borderRadius: BorderRadius.circular(
                  DesignTokens.borderRadiusSmall,
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.lock_outline,
                    size: 18,
                    color: scheme.onSecondaryContainer,
                  ),
                  const SizedBox(width: DesignTokens.spacingSmall),
                  Expanded(
                    child: Text(
                      'Local-Only Privacy: All recordings, imported WAV clips, and dope sheets stay in local app storage on this device. No cloud APIs, uploads, or accounts are used.',
                      style: textTheme.bodySmall?.copyWith(
                        color: scheme.onSecondaryContainer,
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
  }
}
