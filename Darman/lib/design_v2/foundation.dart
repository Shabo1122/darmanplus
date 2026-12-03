import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Measurements from the approved Darman Figma canvas (page 1688:177).
abstract final class V2Colors {
  static const brand = Color(0xff007efe);
  static const surface = Color(0xffffffff);
  static const neutral = Color(0xfff5f5f5);
  static const field = Color(0xfff3f3f3);
  static const ink = Color(0xff1e1e1e);
  static const searchInk = Color(0xff24262b);
  static const muted = Color(0xffa7a7a7);
  static const detail = Color(0xff666666);
  static const paleBlue = Color(0xffeaf4ff);
  static const selectedLanguage = Color(0xffeef7ff);
  static const available = Color(0xff22c55e);
  static const chatBacking = Color(0xfff0eeea);
  static const portraitShade = Color(0xff262626);
  static const portraitPaintOpacity = 0.4000000059604645;
  static const portraitLayerOpacity = 0.800000011920929;

  static Color get strongInk => ink.withValues(alpha: .9);
  static Color get secondaryInk => ink.withValues(alpha: .68);
  static Color get separator => muted.withValues(alpha: 0.15000000596046448);
  static Color get sheetSeparator => ink.withValues(alpha: .089);
}

abstract final class V2Metrics {
  static const referenceSize = Size(393, 852);
  static const edge = 24.0;
  static const touch = 48.0;
  static const fieldRadius = 15.0;
  static const sheetRadius = 28.0;
  static const pill = 999.0;
}

/// Figma percent tracking is converted to logical pixels before Flutter shapes
/// the text. [line] is the recorded rendered line box in logical pixels.
TextStyle v2Type(
  double size,
  double line, {
  Color? color,
  FontWeight weight = FontWeight.w400,
  double tracking = 0,
  bool percent = false,
  bool arabicScript = false,
}) {
  return TextStyle(
    fontFamily: arabicScript ? 'V2 Vazirmatn' : 'V2 Outfit',
    fontFamilyFallback: arabicScript
        ? const ['V2 Outfit']
        : const ['V2 Vazirmatn'],
    fontSize: size,
    height: line / size,
    letterSpacing: percent ? tracking * size / 100 : tracking,
    fontWeight: weight,
    fontVariations: [FontVariation('wght', weight.value.toDouble())],
    color: color ?? V2Colors.ink,
  );
}

/// Applies the V2 defaults under the participating subtree only.
class V2Surface extends StatelessWidget {
  const V2Surface({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context);
    final scheme = base.colorScheme.copyWith(
      primary: V2Colors.brand,
      onPrimary: V2Colors.surface,
      surface: V2Colors.surface,
      onSurface: V2Colors.ink,
    );
    return Theme(
      data: base.copyWith(
        colorScheme: scheme,
        scaffoldBackgroundColor: V2Colors.surface,
        textTheme: base.textTheme.apply(
          fontFamily: 'V2 Outfit',
          fontFamilyFallback: const ['V2 Vazirmatn'],
          bodyColor: V2Colors.ink,
          displayColor: V2Colors.ink,
        ),
      ),
      child: child,
    );
  }
}

class V2Artwork extends StatelessWidget {
  const V2Artwork(
    this.name, {
    super.key,
    required this.width,
    double? height,
    this.directional = false,
    this.tint,
  }) : height = height ?? width;

  final String name;
  final double width;
  final double height;
  final bool directional;
  final Color? tint;

  @override
  Widget build(BuildContext context) => SvgPicture.asset(
    'assets/v2/icons/$name.svg',
    width: width,
    height: height,
    excludeFromSemantics: true,
    matchTextDirection: directional,
    colorFilter: tint == null ? null : ColorFilter.mode(tint!, BlendMode.srcIn),
  );
}

class V2Wordmark extends StatelessWidget {
  const V2Wordmark({super.key});

  @override
  Widget build(BuildContext context) =>
      const V2Artwork('wordmark', width: 100, height: 19.452241897583008);
}

class V2Tap extends StatelessWidget {
  const V2Tap({
    super.key,
    this.label,
    required this.onTap,
    required this.child,
    this.selected,
    this.radius = V2Metrics.pill,
  });

  final String? label;
  final VoidCallback? onTap;
  final Widget child;
  final bool? selected;
  final double radius;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    label: label,
    excludeSemantics: label != null,
    onTap: onTap,
    child: Material(
      type: MaterialType.transparency,
      child: InkWell(
        excludeFromSemantics: true,
        onTap: onTap,
        borderRadius: BorderRadius.circular(radius),
        splashFactory: NoSplash.splashFactory,
        highlightColor: Colors.transparent,
        child: child,
      ),
    ),
  );
}

class V2IconAction extends StatelessWidget {
  const V2IconAction({
    super.key,
    required this.label,
    required this.art,
    this.onPressed,
    this.fill,
    this.visualSize = 44,
    this.extent = V2Metrics.touch,
  });

  final String label;
  final Widget art;
  final VoidCallback? onPressed;
  final Color? fill;
  final double visualSize;
  final double extent;

  @override
  Widget build(BuildContext context) => V2Tap(
    label: label,
    onTap: onPressed,
    child: SizedBox.square(
      dimension: extent,
      child: Center(
        child: Container(
          width: visualSize,
          height: visualSize,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: fill, shape: BoxShape.circle),
          child: art,
        ),
      ),
    ),
  );
}

class V2PrimaryButton extends StatelessWidget {
  const V2PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.fill = V2Colors.brand,
    this.foreground = V2Colors.surface,
    this.tracking = -3,
    this.leading,
    this.labelStyle,
  });

  final String label;
  final VoidCallback? onPressed;
  final Color fill;
  final Color foreground;
  final double tracking;
  final Widget? leading;
  final TextStyle? labelStyle;

  @override
  Widget build(BuildContext context) {
    final caption = Text(
      label,
      textAlign: TextAlign.center,
      style:
          (labelStyle ??
                  v2Type(
                    16,
                    22,
                    weight: FontWeight.w500,
                    tracking: tracking,
                    percent: true,
                  ))
              .copyWith(
                color: onPressed == null ? V2Colors.detail : foreground,
              ),
    );
    return V2Tap(
      label: label,
      onTap: onPressed,
      radius: 25,
      child: Container(
        constraints: const BoxConstraints(
          minHeight: 50,
          minWidth: double.infinity,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: onPressed == null ? V2Colors.neutral : fill,
          borderRadius: BorderRadius.circular(25),
        ),
        child: Align(
          heightFactor: 1,
          child: leading == null
              ? caption
              : Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  spacing: 7,
                  children: [
                    leading!,
                    Flexible(child: caption),
                  ],
                ),
        ),
      ),
    );
  }
}

class V2Avatar extends StatelessWidget {
  const V2Avatar({
    super.key,
    required this.diameter,
    this.image,
    this.available = false,
    this.background = V2Colors.neutral,
    this.fallback,
  });

  final double diameter;
  final ImageProvider? image;
  final bool available;
  final Color background;
  final Widget? fallback;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: diameter,
    child: Stack(
      children: [
        Positioned.fill(
          child: ClipOval(
            child: ColoredBox(
              color: background,
              child: image == null
                  ? (fallback == null ? null : Center(child: fallback))
                  : Image(
                      image: image!,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => Center(child: fallback),
                    ),
            ),
          ),
        ),
        if (available)
          const PositionedDirectional(
            end: 3.5,
            bottom: .5,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: V2Colors.surface,
                shape: BoxShape.circle,
              ),
              child: Padding(
                padding: EdgeInsets.all(1.5),
                child: SizedBox.square(
                  dimension: 8,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: V2Colors.available,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

class V2VerificationBadge extends StatelessWidget {
  const V2VerificationBadge({super.key, required this.label});
  final String label;
  @override
  Widget build(BuildContext context) => Semantics(
    image: true,
    label: label,
    child: const V2Artwork('verified', width: 16),
  );
}

class V2Field extends StatelessWidget {
  const V2Field({
    super.key,
    this.controller,
    this.focusNode,
    this.inputFormatters,
    this.onTap,
    this.onSubmitted,
    this.maxLines = 1,
    this.capitalization = TextCapitalization.none,
    this.enabled = true,
    this.onChanged,
    this.keyboardType,
    this.direction,
    this.hint,
    this.semanticLabel,
    required this.style,
    this.placeholderStyle,
    this.action,
    this.padding = EdgeInsets.zero,
  });

  final TextEditingController? controller;
  final FocusNode? focusNode;
  final List<TextInputFormatter>? inputFormatters;
  final VoidCallback? onTap;
  final ValueChanged<String>? onSubmitted;
  final int maxLines;
  final TextCapitalization capitalization;
  final bool enabled;
  final ValueChanged<String>? onChanged;
  final TextInputType? keyboardType;
  final TextDirection? direction;
  final String? hint;
  final String? semanticLabel;
  final TextStyle style;
  final TextStyle? placeholderStyle;
  final TextInputAction? action;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Semantics(
    label: semanticLabel,
    child: TextField(
      controller: controller,
      focusNode: focusNode,
      inputFormatters: inputFormatters,
      onTap: onTap,
      onSubmitted: onSubmitted,
      onChanged: onChanged,
      keyboardType: keyboardType,
      textDirection: direction,
      textInputAction: action,
      maxLines: maxLines,
      minLines: 1,
      textCapitalization: capitalization,
      enabled: enabled,
      style: style,
      decoration: InputDecoration(
        isCollapsed: true,
        filled: false,
        hintText: hint,
        hintStyle: placeholderStyle,
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: InputBorder.none,
        contentPadding: padding,
      ),
    ),
  );
}
