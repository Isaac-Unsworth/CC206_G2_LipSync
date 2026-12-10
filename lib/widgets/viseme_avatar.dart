import 'package:flutter/material.dart';

import '../config/viseme_catalog.dart';
import '../theme/design_tokens.dart';

/// Renders a Preston Blair mouth shape image with instant frame switching
/// (zero cross-fade lag) and a labeled fallback box if an asset is missing.
class VisemeAvatar extends StatelessWidget {
  final VisemeShape shape;
  final double size;
  final bool showBorder;

  const VisemeAvatar({
    super.key,
    required this.shape,
    this.size = DesignTokens.playerMouthSize,
    this.showBorder = true,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    // Instant switching: gaplessPlayback keeps the previous frame painted
    // until the new frame bytes are ready without introducing any fade delay.
    final image = Image.asset(
      shape.assetPath,
      width: size,
      height: size,
      fit: BoxFit.contain,
      gaplessPlayback: true,
      semanticLabel: 'Mouth shape ${shape.label}',
      errorBuilder: (context, error, stackTrace) {
        // Explicit fallback required by DESIGN_CUSTOMIZATION.md if an alternate
        // character pack is missing an image file.
        return Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          padding: const EdgeInsets.all(DesignTokens.spacingSmall),
          decoration: BoxDecoration(
            color: shape.timelineColor.withAlpha(32),
            borderRadius: BorderRadius.circular(DesignTokens.borderRadius),
            border: Border.all(
              color: shape.timelineColor.withAlpha(110),
              width: 1.0,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.face_retouching_natural,
                color: scheme.onSurface,
                size: size * 0.28,
              ),
              const SizedBox(height: DesignTokens.spacingXs),
              Text(
                shape.label,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              Text(
                '(${shape.id})',
                textAlign: TextAlign.center,
                style: DesignTokens.monoStyle(
                  fontSize: 11,
                  color: DesignTokens.textSecondary(context),
                ),
              ),
            ],
          ),
        );
      },
    );

    if (!showBorder) return image;

    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(DesignTokens.spacingMedium),
      decoration: BoxDecoration(
        color: DesignTokens.insetSurface(context),
        borderRadius: BorderRadius.circular(DesignTokens.borderRadiusLarge),
        border: Border.all(
          color: DesignTokens.hairlineColor(context),
          width: DesignTokens.borderWidth,
        ),
      ),
      child: image,
    );
  }
}
