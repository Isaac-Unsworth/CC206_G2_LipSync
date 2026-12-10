import 'package:flutter/material.dart';

import '../config/viseme_catalog.dart';
import '../theme/design_tokens.dart';

/// Visual variant for studio buttons and circular icon actions:
/// - [orange]: Vibrant studio orange fill (`#F97316`) with crisp **white** text/icon.
/// - [peach]: Refined secondary tonal inset fill (`#F3EFEA` / `#282420`) with dark/light ink.
/// - [outlined]: Elevated card fill (`#FFFFFF` / `#1E1B18`) with `1px` hairline border.
enum RetroStyleVariant { orange, peach, outlined }

/// Elevated tonal card container (`#FFFFFF` in Cream Light, `#1E1B18` in
/// Espresso Dark) with a crisp `1px` hairline border and soft diffused shadow.
class StudioSurfaceCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final VoidCallback? onTap;
  final double borderRadius;
  final Color? backgroundColor;

  const StudioSurfaceCard({
    super.key,
    required this.child,
    this.padding,
    this.margin,
    this.onTap,
    this.borderRadius = DesignTokens.borderRadius,
    this.backgroundColor,
  });

  @override
  Widget build(BuildContext context) {
    final bg = backgroundColor ?? DesignTokens.cardSurface(context);
    final hairline = DesignTokens.hairlineColor(context);
    final radius = BorderRadius.circular(borderRadius);

    Widget content = padding != null
        ? Padding(padding: padding!, child: child)
        : child;

    if (onTap != null) {
      content = InkWell(borderRadius: radius, onTap: onTap, child: content);
    }

    return Container(
      margin: margin,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: radius,
        border: Border.all(color: hairline, width: DesignTokens.borderWidth),
        boxShadow: DesignTokens.cardShadows(context),
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(color: Colors.transparent, child: content),
    );
  }
}

/// Modern `14px`-radius studio CTA button enforcing `>= 48–52 dp` touch height,
/// Title/Sentence case SemiBold typography, and crisp **white** foregrounds on
/// filled orange primary buttons.
class RetroBigPillButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final RetroStyleVariant variant;
  final IconData? icon;
  final bool expand;
  final double minHeight;

  const RetroBigPillButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = RetroStyleVariant.orange,
    this.icon,
    this.expand = true,
    this.minHeight = DesignTokens.primaryButtonHeight,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveHeight = minHeight < DesignTokens.minTouchTarget
        ? DesignTokens.minTouchTarget
        : minHeight;

    final Color bgColor;
    final Color fgColor;
    final BorderSide side;

    switch (variant) {
      case RetroStyleVariant.orange:
        bgColor = DesignTokens.orangeVibrant;
        fgColor = Colors.white;
        side = BorderSide.none;
      case RetroStyleVariant.peach:
        bgColor = DesignTokens.insetSurface(context);
        fgColor = DesignTokens.textPrimary(context);
        side = BorderSide.none;
      case RetroStyleVariant.outlined:
        bgColor = DesignTokens.cardSurface(context);
        fgColor = DesignTokens.textPrimary(context);
        side = BorderSide(
          color: DesignTokens.hairlineColor(context),
          width: DesignTokens.borderWidth,
        );
    }

    final effectiveFg = onPressed == null ? fgColor.withAlpha(120) : fgColor;

    final button = ElevatedButton(
      onPressed: onPressed,
      style: ElevatedButton.styleFrom(
        elevation: 0,
        shadowColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        backgroundColor: bgColor,
        foregroundColor: fgColor,
        overlayColor: fgColor.withAlpha(18),
        disabledBackgroundColor: bgColor.withAlpha(125),
        disabledForegroundColor: fgColor.withAlpha(120),
        minimumSize: Size(DesignTokens.minTouchTarget, effectiveHeight),
        padding: const EdgeInsets.symmetric(
          horizontal: DesignTokens.spacingLarge,
          vertical: 12,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DesignTokens.borderRadiusButton),
          side: side,
        ),
      ),
      child: Row(
        mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 19, color: effectiveFg),
            const SizedBox(width: DesignTokens.spacingSmall),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: DesignTokens.sansFontFamily,
                fontSize: 15,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.1,
                color: effectiveFg,
              ),
            ),
          ),
        ],
      ),
    );

    if (!expand) return button;
    return SizedBox(width: double.infinity, child: button);
  }
}

/// Circular `>= 48x48 dp` studio icon button using tonal surfaces or vibrant
/// orange with crisp white icons and zero heavy outlines.
class RetroCircleIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final RetroStyleVariant variant;
  final double size;
  final Color? iconColorOverride;

  const RetroCircleIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.variant = RetroStyleVariant.peach,
    this.size = DesignTokens.minTouchTarget,
    this.iconColorOverride,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveSize = size < DesignTokens.minTouchTarget
        ? DesignTokens.minTouchTarget
        : size;

    final Color bgColor;
    final Color fgColor;
    final BoxBorder? border;

    switch (variant) {
      case RetroStyleVariant.orange:
        bgColor = DesignTokens.orangeVibrant;
        fgColor = iconColorOverride ?? Colors.white;
        border = null;
      case RetroStyleVariant.peach:
        bgColor = DesignTokens.insetSurface(context);
        fgColor = iconColorOverride ?? DesignTokens.textPrimary(context);
        border = null;
      case RetroStyleVariant.outlined:
        bgColor = DesignTokens.cardSurface(context);
        fgColor = iconColorOverride ?? DesignTokens.textPrimary(context);
        border = Border.all(
          color: DesignTokens.hairlineColor(context),
          width: DesignTokens.borderWidth,
        );
    }

    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onPressed,
          child: Container(
            width: effectiveSize,
            height: effectiveSize,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: onPressed == null ? bgColor.withAlpha(110) : bgColor,
              shape: BoxShape.circle,
              border: border,
            ),
            child: Icon(
              icon,
              size: effectiveSize * 0.44,
              color: onPressed == null ? fgColor.withAlpha(115) : fgColor,
            ),
          ),
        ),
      ),
    );
  }
}

/// Option descriptor for [StudioSegmentedControl].
class StudioSegmentOption<T> {
  final T value;
  final String label;

  const StudioSegmentOption({required this.value, required this.label});
}

/// Modern segmented control with a shared soft-tinted inset track (`#F3EFEA` /
/// `#282420`) and a clean elevated active pill, enforcing `>= 48dp` touch height.
class StudioSegmentedControl<T> extends StatelessWidget {
  final List<StudioSegmentOption<T>> options;
  final T selectedValue;
  final ValueChanged<T>? onChanged;
  final bool expand;
  final bool monospaceLabels;

  const StudioSegmentedControl({
    super.key,
    required this.options,
    required this.selectedValue,
    required this.onChanged,
    this.expand = false,
    this.monospaceLabels = false,
  });

  @override
  Widget build(BuildContext context) {
    final trackColor = DesignTokens.insetSurface(context);
    final thumbColor = DesignTokens.segmentedThumbSurface(context);
    final hairline = DesignTokens.hairlineColor(context);
    final primaryInk = DesignTokens.textPrimary(context);
    final mutedInk = DesignTokens.textSecondary(context);

    Widget buildSegment(StudioSegmentOption<T> option) {
      final isSelected = option.value == selectedValue;
      final fg = onChanged == null
          ? mutedInk.withAlpha(120)
          : (isSelected ? primaryInk : mutedInk);

      final pill = Semantics(
        button: true,
        selected: isSelected,
        label: option.label,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onChanged == null ? null : () => onChanged!(option.value),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minWidth: 58,
              minHeight: DesignTokens.minTouchTarget,
            ),
            child: Padding(
              padding: const EdgeInsets.all(3.5),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                curve: Curves.easeOutCubic,
                padding: EdgeInsets.symmetric(
                  horizontal: expand ? 10 : 13,
                  vertical: 7,
                ),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: isSelected ? thumbColor : Colors.transparent,
                  borderRadius: BorderRadius.circular(9.5),
                  border: isSelected
                      ? Border.all(color: hairline, width: 1.0)
                      : null,
                  boxShadow: isSelected
                      ? DesignTokens.segmentedThumbShadows(context)
                      : null,
                ),
                child: Text(
                  option.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: monospaceLabels
                      ? DesignTokens.monoStyle(
                          fontSize: 12.5,
                          fontWeight: isSelected
                              ? FontWeight.w600
                              : FontWeight.w500,
                          color: fg,
                        )
                      : TextStyle(
                          fontFamily: DesignTokens.sansFontFamily,
                          fontSize: 13,
                          fontWeight: isSelected
                              ? FontWeight.w600
                              : FontWeight.w500,
                          color: fg,
                        ),
                ),
              ),
            ),
          ),
        ),
      );

      return expand ? Expanded(child: pill) : pill;
    }

    return Container(
      decoration: BoxDecoration(
        color: trackColor,
        borderRadius: BorderRadius.circular(DesignTokens.borderRadiusSmall),
        border: Border.all(color: hairline, width: 1.0),
      ),
      child: Row(
        mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
        children: options.map(buildSegment).toList(),
      ),
    );
  }
}

/// Compact `24 fps` / `30 fps` segmented control using tabular monospace labels.
class RetroFpsPillSelector extends StatelessWidget {
  final int selectedFps;
  final ValueChanged<int>? onChanged;
  final bool expand;

  const RetroFpsPillSelector({
    super.key,
    required this.selectedFps,
    required this.onChanged,
    this.expand = false,
  });

  @override
  Widget build(BuildContext context) {
    return StudioSegmentedControl<int>(
      expand: expand,
      monospaceLabels: true,
      selectedValue: selectedFps,
      onChanged: onChanged,
      options: VisemeCatalog.supportedFps
          .map((fps) => StudioSegmentOption<int>(value: fps, label: '$fps fps'))
          .toList(),
    );
  }
}

/// Soft-filled pill search input (`#F3EFEA` / `#282420`) without a vertical
/// divider bar and with a clean subtle orange focus ring when active.
class RetroSearchPillBar extends StatefulWidget {
  final TextEditingController controller;
  final String hintText;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  const RetroSearchPillBar({
    super.key,
    required this.controller,
    required this.hintText,
    required this.onChanged,
    required this.onClear,
  });

  @override
  State<RetroSearchPillBar> createState() => _RetroSearchPillBarState();
}

class _RetroSearchPillBarState extends State<RetroSearchPillBar> {
  final FocusNode _focusNode = FocusNode();
  bool _isFocused = false;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_handleFocusChange);
    widget.controller.addListener(_handleTextChange);
  }

  @override
  void didUpdateWidget(covariant RetroSearchPillBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_handleTextChange);
      widget.controller.addListener(_handleTextChange);
    }
  }

  void _handleFocusChange() {
    if (!mounted) return;
    setState(() {
      _isFocused = _focusNode.hasFocus;
    });
  }

  void _handleTextChange() {
    if (!mounted) return;
    setState(() {});
  }

  @override
  void dispose() {
    _focusNode.removeListener(_handleFocusChange);
    widget.controller.removeListener(_handleTextChange);
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final insetBg = DesignTokens.insetSurface(context);
    final hairline = DesignTokens.hairlineColor(context);
    final primaryInk = DesignTokens.textPrimary(context);
    final placeholderInk = DesignTokens.textPlaceholder(context);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      constraints: const BoxConstraints(minHeight: DesignTokens.minTouchTarget),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: _isFocused ? DesignTokens.cardSurface(context) : insetBg,
        borderRadius: BorderRadius.circular(DesignTokens.borderRadiusPill),
        border: Border.all(
          color: _isFocused ? DesignTokens.orangeVibrant : hairline,
          width: _isFocused ? 1.5 : 1.0,
        ),
        boxShadow: _isFocused
            ? [
                BoxShadow(
                  color: DesignTokens.orangeVibrant.withAlpha(32),
                  blurRadius: 8,
                  spreadRadius: 1,
                ),
              ]
            : null,
      ),
      child: Row(
        children: [
          Icon(
            Icons.search_rounded,
            color: _isFocused ? DesignTokens.orangeVibrant : placeholderInk,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: widget.controller,
              focusNode: _focusNode,
              onChanged: widget.onChanged,
              style: TextStyle(
                fontFamily: DesignTokens.sansFontFamily,
                fontSize: 14,
                color: primaryInk,
                fontWeight: FontWeight.w500,
              ),
              decoration: InputDecoration(
                hintText: widget.hintText,
                hintStyle: TextStyle(
                  fontFamily: DesignTokens.sansFontFamily,
                  fontSize: 14,
                  color: placeholderInk,
                  fontWeight: FontWeight.w400,
                ),
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ),
          if (widget.controller.text.isNotEmpty)
            IconButton(
              tooltip: 'Clear search',
              onPressed: widget.onClear,
              icon: Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  color: placeholderInk.withAlpha(38),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.close_rounded, size: 14, color: primaryInk),
              ),
            ),
        ],
      ),
    );
  }
}

/// Non-interactive Teenage Engineering–inspired segmented LED audio level meter.
///
/// Clearly communicates live input signal strength without looking like a
/// draggable slider with a thumb.
class StudioAudioLevelMeter extends StatelessWidget {
  final double normalizedLevel;
  final bool isRecording;
  static const int _segmentCount = 28;

  const StudioAudioLevelMeter({
    super.key,
    required this.normalizedLevel,
    required this.isRecording,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = DesignTokens.isDark(context);
    final trackBg = DesignTokens.insetSurface(context);
    final trackBorder = isDark
        ? DesignTokens.darkHairline
        : DesignTokens.lightMeterBorder;
    final unlitColor = isDark
        ? Colors.white.withAlpha(24)
        : DesignTokens.lightMeterInactiveBar;

    final activeLevel = isRecording ? normalizedLevel.clamp(0.03, 1.0) : 0.0;
    final litCount = (activeLevel * _segmentCount).round();

    return Semantics(
      label: 'Microphone audio level meter',
      value: isRecording ? '${(normalizedLevel * 100).round()} percent' : '0%',
      child: IgnorePointer(
        child: Container(
          height: 32,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: trackBg,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: trackBorder, width: 1.0),
          ),
          child: Row(
            children: List.generate(_segmentCount, (index) {
              final isLit = isRecording && index < litCount;
              final ratio = index / (_segmentCount - 1);
              final Color activeColor;
              if (isDark) {
                if (ratio >= 0.82) {
                  activeColor = DesignTokens.orangeDeep;
                } else if (ratio >= 0.55) {
                  activeColor = DesignTokens.orangeVibrant;
                } else {
                  activeColor = const Color(0xFFFB923C);
                }
              } else {
                // Warm amber/orange gradient centered on #F97316 in Light Mode.
                if (ratio >= 0.82) {
                  activeColor = DesignTokens.orangeDeep;
                } else if (ratio >= 0.42) {
                  activeColor = DesignTokens.orangeVibrant;
                } else {
                  activeColor = const Color(0xFFF59E0B);
                }
              }

              return Expanded(
                child: Padding(
                  padding: EdgeInsets.only(
                    right: index == _segmentCount - 1 ? 0 : 2.5,
                  ),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 70),
                    decoration: BoxDecoration(
                      color: isLit ? activeColor : unlitColor,
                      borderRadius: BorderRadius.circular(2.5),
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}

/// Frame-step transport control (`-1 fr` / `+1 fr`) with a `>= 48x48 dp`
/// accessible touch target and tabular monospace sub-label.
class RetroDoubleChevronButton extends StatelessWidget {
  final bool isForward;
  final String tooltip;
  final String subLabel;
  final VoidCallback? onPressed;

  const RetroDoubleChevronButton({
    super.key,
    required this.isForward,
    required this.tooltip,
    required this.subLabel,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final insetBg = DesignTokens.insetSurface(context);
    final hairline = DesignTokens.hairlineColor(context);
    final primaryInk = DesignTokens.textPrimary(context);
    final mutedInk = DesignTokens.textSecondary(context);

    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(DesignTokens.borderRadiusSmall),
          onTap: onPressed,
          child: Container(
            constraints: const BoxConstraints(
              minWidth: 56,
              minHeight: DesignTokens.minTouchTarget,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: insetBg,
              borderRadius: BorderRadius.circular(
                DesignTokens.borderRadiusSmall,
              ),
              border: Border.all(color: hairline, width: 1.0),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  isForward
                      ? Icons.fast_forward_rounded
                      : Icons.fast_rewind_rounded,
                  size: 20,
                  color: onPressed == null
                      ? mutedInk.withAlpha(110)
                      : primaryInk,
                ),
                const SizedBox(height: 1),
                Text(
                  subLabel,
                  style: DesignTokens.monoStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: mutedInk,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
