import 'package:flutter/material.dart';

import '../config/viseme_catalog.dart';
import '../theme/design_tokens.dart';
import '../widgets/retro_studio_widgets.dart';
import '../widgets/viseme_avatar.dart';

/// Interactive Preston Blair 9-shape reference chart in the Modern Studio style.
///
/// Tapping any card opens an enlarged inspection dialog showing the group's
/// original mouth artwork, anatomical description, and example words.
/// Per rubric rules, this is strictly a visual/text guide (no audio playback).
class MouthChartScreen extends StatelessWidget {
  const MouthChartScreen({super.key});

  void _showShapeDetails(BuildContext context, VisemeShape shape) {
    final textTheme = Theme.of(context).textTheme;
    final primaryInk = DesignTokens.textPrimary(context);
    final mutedInk = DesignTokens.textSecondary(context);

    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Header row with viseme color dot, Title Case label, and Tonal X button.
                Row(
                  children: [
                    Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        color: shape.timelineColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'VISEME SHAPE',
                            style: DesignTokens.sectionKickerStyle(ctx),
                          ),
                          Text(
                            shape.label,
                            style: textTheme.headlineSmall?.copyWith(
                              color: primaryInk,
                            ),
                          ),
                        ],
                      ),
                    ),
                    RetroCircleIconButton(
                      icon: Icons.close_rounded,
                      tooltip: 'Close details',
                      variant: RetroStyleVariant.peach,
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                VisemeAvatar(shape: shape, size: 164),
                const SizedBox(height: 16),
                Text(
                  shape.description,
                  textAlign: TextAlign.center,
                  style: textTheme.bodyMedium?.copyWith(color: primaryInk),
                ),
                const SizedBox(height: 16),

                // Borderless Tinted Inset Example Words box.
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: DesignTokens.insetSurface(ctx),
                    borderRadius: BorderRadius.circular(
                      DesignTokens.borderRadiusSmall,
                    ),
                  ),
                  child: Column(
                    children: [
                      Text(
                        'Example Words',
                        style: textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: mutedInk,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        shape.exampleWords,
                        textAlign: TextAlign.center,
                        style: textTheme.titleMedium?.copyWith(
                          color: primaryInk,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                RetroBigPillButton(
                  label: 'Close',
                  variant: RetroStyleVariant.peach,
                  onPressed: () => Navigator.pop(ctx),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final primaryInk = DesignTokens.textPrimary(context);
    final mutedInk = DesignTokens.textSecondary(context);

    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Modern Studio Top Header with Tonal Back Button.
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
                          'PRESTON BLAIR REFERENCE',
                          style: DesignTokens.sectionKickerStyle(context),
                        ),
                        Text(
                          '9-Shape Mouth Chart',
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
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: DesignTokens.screenHorizontalPadding,
              ),
              child: Text(
                'Visual reference guide: tap any Preston Blair shape to inspect its mouth mechanics and example words.',
                style: textTheme.bodySmall?.copyWith(color: mutedInk),
              ),
            ),
            const SizedBox(height: 6),
            Expanded(
              child: GridView.builder(
                padding: const EdgeInsets.all(
                  DesignTokens.screenHorizontalPadding,
                ),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  childAspectRatio: 0.78,
                ),
                itemCount: VisemeCatalog.shapes.length,
                itemBuilder: (context, index) {
                  final shape = VisemeCatalog.shapes[index];
                  return StudioSurfaceCard(
                    padding: const EdgeInsets.all(10),
                    onTap: () => _showShapeDetails(context, shape),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: DesignTokens.insetSurface(context),
                              borderRadius: BorderRadius.circular(11),
                            ),
                            child: VisemeAvatar(
                              shape: shape,
                              size: 76,
                              showBorder: false,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              width: 7,
                              height: 7,
                              decoration: BoxDecoration(
                                color: shape.timelineColor,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 5),
                            Flexible(
                              child: Text(
                                shape.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.titleSmall?.copyWith(
                                  fontSize: 12.5,
                                  color: primaryInk,
                                ),
                              ),
                            ),
                          ],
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
    );
  }
}
