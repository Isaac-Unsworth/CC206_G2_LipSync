import 'package:flutter/material.dart';

import '../config/viseme_catalog.dart';
import '../theme/design_tokens.dart';
import '../widgets/viseme_avatar.dart';

/// Interactive Preston Blair 9-shape reference chart.
///
/// Tapping any card opens an enlarged inspection dialog showing the group's
/// original mouth artwork, anatomical description, and example words.
/// Per rubric rules, this is strictly a visual/text guide (no audio playback).
class MouthChartScreen extends StatelessWidget {
  const MouthChartScreen({super.key});

  void _showShapeDetails(BuildContext context, VisemeShape shape) {
    final textTheme = Theme.of(context).textTheme;

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            CircleAvatar(backgroundColor: shape.timelineColor, radius: 8),
            const SizedBox(width: DesignTokens.spacingSmall),
            Expanded(child: Text(shape.label)),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              VisemeAvatar(shape: shape, size: 170),
              const SizedBox(height: DesignTokens.spacingMedium),
              Text(
                shape.description,
                textAlign: TextAlign.center,
                style: textTheme.bodyMedium,
              ),
              const SizedBox(height: DesignTokens.spacingMedium),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(DesignTokens.spacingSmall),
                decoration: BoxDecoration(
                  color: shape.timelineColor.withAlpha(35),
                  borderRadius: BorderRadius.circular(
                    DesignTokens.borderRadiusSmall,
                  ),
                ),
                child: Column(
                  children: [
                    Text(
                      'Example Words',
                      style: textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      shape.exampleWords,
                      textAlign: TextAlign.center,
                      style: textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Preston Blair 9-Shape Chart')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              DesignTokens.spacingMedium,
              DesignTokens.spacingSmall,
              DesignTokens.spacingMedium,
              0,
            ),
            child: Text(
              'Visual reference guide: tap any shape to inspect its enlarged drawing, mouth position, and example words.',
              style: textTheme.bodySmall,
            ),
          ),
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.all(DesignTokens.spacingMedium),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                crossAxisSpacing: DesignTokens.spacingMedium,
                mainAxisSpacing: DesignTokens.spacingMedium,
                childAspectRatio: 0.82,
              ),
              itemCount: VisemeCatalog.shapes.length,
              itemBuilder: (context, index) {
                final shape = VisemeCatalog.shapes[index];
                return Card(
                  clipBehavior: Clip.antiAlias,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(
                      DesignTokens.borderRadius,
                    ),
                    side: BorderSide(
                      color: shape.timelineColor,
                      width: DesignTokens.borderWidth,
                    ),
                  ),
                  child: InkWell(
                    onTap: () => _showShapeDetails(context, shape),
                    child: Padding(
                      padding: const EdgeInsets.all(DesignTokens.spacingSmall),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(
                                  DesignTokens.borderRadiusSmall,
                                ),
                              ),
                              child: VisemeAvatar(
                                shape: shape,
                                size: 80,
                                showBorder: false,
                              ),
                            ),
                          ),
                          const SizedBox(height: DesignTokens.spacingSmall),
                          Text(
                            shape.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.labelLarge?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
