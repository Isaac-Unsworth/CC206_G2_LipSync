import 'package:flutter/material.dart';

import '../config/viseme_catalog.dart';
import '../theme/design_tokens.dart';
import 'retro_studio_widgets.dart';

/// Displays an honest summary of Approach A (Amplitude-based) lip sync,
/// its smoothing/anticipation rules, its known limitations, and the local-only
/// privacy guarantee in a clean elevated studio card.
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
    final textTheme = Theme.of(context).textTheme;
    final primaryInk = DesignTokens.textPrimary(context);
    final mutedInk = DesignTokens.textSecondary(context);
    final chevronInk = DesignTokens.textPlaceholder(context);
    final hairline = DesignTokens.hairlineColor(context);
    final limitationAccent = DesignTokens.limitationLabelColor(context);
    final badgeIconColor = DesignTokens.iconBadgeForeground(context);

    return StudioSurfaceCard(
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: initiallyExpanded,
          tilePadding: const EdgeInsets.symmetric(
            horizontal: DesignTokens.spacingMedium,
            vertical: 6,
          ),
          textColor: primaryInk,
          collapsedTextColor: primaryInk,
          iconColor: chevronInk,
          collapsedIconColor: chevronInk,
          leading: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: DesignTokens.softOrangeTint(context),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(
              Icons.graphic_eq_rounded,
              color: badgeIconColor,
              size: 20,
            ),
          ),
          title: Text(
            VisemeCatalog.approachLabel,
            style: textTheme.titleMedium?.copyWith(color: primaryInk),
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              'Loudness (dBFS) → mouth openness (≥2-fr hold, 1-fr anticipation)',
              style: textTheme.bodySmall?.copyWith(color: mutedInk),
            ),
          ),
          childrenPadding: const EdgeInsets.fromLTRB(
            DesignTokens.spacingMedium,
            0,
            DesignTokens.spacingMedium,
            DesignTokens.spacingMedium,
          ),
          children: [
            Divider(color: hairline, height: 18),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'KNOWN METHOD LIMITATIONS',
                style: DesignTokens.sectionKickerStyle(
                  context,
                  color: limitationAccent,
                ),
              ),
            ),
            const SizedBox(height: DesignTokens.spacingSmall),
            ...VisemeCatalog.approachLimitations.map(
              (limit) => Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 6, right: 8),
                      child: Container(
                        width: 5,
                        height: 5,
                        decoration: BoxDecoration(
                          color: limitationAccent,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        limit,
                        style: textTheme.bodyMedium?.copyWith(
                          fontSize: 13,
                          color: primaryInk,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                VisemeCatalog.approachClassificationNote,
                style: textTheme.bodySmall?.copyWith(
                  fontSize: 11.5,
                  color: mutedInk,
                ),
              ),
            ),
            if (showPrivacyNote) ...[
              const SizedBox(height: 10),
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
                        Icons.lock_outline_rounded,
                        size: 17,
                        color: DesignTokens.orangeVibrant,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: RichText(
                        text: TextSpan(
                          style: textTheme.bodySmall?.copyWith(
                            color: mutedInk,
                            height: 1.45,
                          ),
                          children: [
                            TextSpan(
                              text: 'Local-Only Privacy: ',
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: primaryInk,
                              ),
                            ),
                            const TextSpan(
                              text: 'All recordings, imported WAV clips, and dope sheets stay in local app storage on this device. No cloud APIs, uploads, or accounts are used.',
                            ),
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
      ),
    );
  }
}
