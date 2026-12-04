import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:darmaan/core/constants/specializations.dart';
import 'package:darmaan/core/models/doctor_spoken_language.dart';
import 'package:flutter/material.dart';

import 'foundation.dart';
import 'localization.dart';

class V2DiscoveryHeader extends StatelessWidget {
  const V2DiscoveryHeader({
    super.key,
    required this.searchLabel,
    required this.profileLabel,
    required this.onSearch,
    required this.onProfile,
    this.profileImage,
    this.showBackground = true,
  });

  final String searchLabel;
  final String profileLabel;
  final VoidCallback onSearch;
  final VoidCallback onProfile;
  final ImageProvider? profileImage;
  final bool showBackground;

  static const _actionExtent = 44.0;
  static const _profileDiameter = 38.0;
  static const _profileFallback = V2Artwork('profile', width: 22);
  static const _actionEndInset = 2.0;
  static const controlsWidth = 2 * _actionExtent + _actionEndInset;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 48,
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        const V2Wordmark(),
        DecoratedBox(
          decoration: BoxDecoration(
            color: showBackground ? V2Colors.field : Colors.transparent,
            borderRadius: BorderRadius.circular(V2Metrics.pill),
          ),
          child: Padding(
            padding: const EdgeInsetsDirectional.only(end: _actionEndInset),
            child: SizedBox(
              height: 48,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  V2IconAction(
                    label: searchLabel,
                    onPressed: onSearch,
                    art: const V2Artwork(
                      'discovery_search',
                      width: 20,
                      // The source artwork already carries 90% opacity.
                      tint: V2Colors.ink,
                    ),
                    extent: _actionExtent,
                  ),
                  V2IconAction(
                    label: profileLabel,
                    onPressed: onProfile,
                    fill: V2Colors.surface,
                    art: profileImage == null
                        ? _profileFallback
                        : V2Avatar(
                            diameter: _profileDiameter,
                            background: V2Colors.surface,
                            image: profileImage,
                            fallback: _profileFallback,
                          ),
                    extent: _actionExtent,
                    visualSize: _profileDiameter,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class V2ExpandingSearchHeader extends StatelessWidget {
  const V2ExpandingSearchHeader({
    super.key,
    required this.expanded,
    required this.progress,
    required this.header,
    required this.searchField,
  });

  final bool expanded;
  final Animation<double> progress;
  final Widget header;
  final Widget searchField;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, bounds) => AnimatedBuilder(
      animation: progress,
      builder: (context, _) {
        const inset = 24.0;
        final t = progress.value;
        final travel = math.max(
          0.0,
          bounds.maxWidth - 2 * inset - V2DiscoveryHeader.controlsWidth,
        );
        final offset = travel * (1 - t);
        final headerOpacity = 1 - const Interval(0, .55).transform(t);
        final searchOpacity = const Interval(.24, .84).transform(t);
        final canEditSearch = expanded && t == 1;
        return SizedBox(
          height: lerpDouble(63, 67, t),
          child: Stack(
            fit: StackFit.expand,
            children: [
              // The same surface grows out of the trailing controls and
              // settles back under them when the animation reverses.
              PositionedDirectional(
                start: inset + offset,
                end: inset,
                top: lerpDouble(15, 16, t),
                height: 48,
                child: const DecoratedBox(
                  key: ValueKey('v2-search-surface'),
                  decoration: BoxDecoration(
                    color: V2Colors.field,
                    borderRadius: BorderRadius.all(
                      Radius.circular(V2Metrics.pill),
                    ),
                  ),
                ),
              ),
              if (t < 1)
                ExcludeFocus(
                  excluding: expanded || t > 0,
                  child: IgnorePointer(
                    ignoring: expanded || t > 0,
                    child: ExcludeSemantics(
                      excluding: expanded || t > 0,
                      child: Opacity(
                        opacity: headerOpacity,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(
                            inset,
                            15,
                            inset,
                            0,
                          ),
                          child: header,
                        ),
                      ),
                    ),
                  ),
                ),
              if (expanded || t > 0)
                PositionedDirectional(
                  start: offset,
                  end: 0,
                  top: 13,
                  height: 54,
                  child: ExcludeFocus(
                    excluding: !canEditSearch,
                    child: IgnorePointer(
                      ignoring: !canEditSearch,
                      child: ExcludeSemantics(
                        excluding: !canEditSearch,
                        child: Opacity(
                          opacity: searchOpacity,
                          child: ClipRect(
                            child: OverflowBox(
                              alignment: AlignmentDirectional.centerStart,
                              minWidth: bounds.maxWidth,
                              maxWidth: bounds.maxWidth,
                              child: searchField,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    ),
  );
}

class V2SearchField extends StatelessWidget {
  const V2SearchField({
    super.key,
    required this.controller,
    required this.hint,
    required this.backLabel,
    required this.onBack,
    this.onChanged,
    this.filtered = false,
    this.showBackground = true,
  });

  final TextEditingController controller;
  final String hint;
  final String backLabel;
  final VoidCallback onBack;
  final ValueChanged<String>? onChanged;
  final bool filtered;
  final bool showBackground;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(24, 3, 24, 3),
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          decoration: BoxDecoration(
            color: showBackground ? V2Colors.field : Colors.transparent,
            borderRadius: BorderRadius.circular(V2Metrics.pill),
          ),
          alignment: AlignmentDirectional.centerStart,
          padding: EdgeInsetsDirectional.only(start: filtered ? 37 : 36),
          child: V2Field(
            controller: controller,
            onChanged: onChanged,
            hint: hint,
            semanticLabel: hint,
            action: TextInputAction.search,
            padding: const EdgeInsetsDirectional.only(
              end: 12,
              top: 10,
              bottom: 10,
            ),
            style: v2Type(
              14,
              18,
              tracking: -3,
              percent: true,
              color: V2Colors.searchInk,
            ),
            placeholderStyle: v2Type(
              14,
              18,
              tracking: -3,
              percent: true,
              color: V2Colors.muted.withValues(alpha: .9),
            ),
          ),
        ),
      ),
      PositionedDirectional(
        start: 12,
        top: 0,
        bottom: 0,
        width: 48,
        child: V2IconAction(
          label: backLabel,
          onPressed: onBack,
          visualSize: 48,
          art: Padding(
            padding: EdgeInsetsDirectional.only(start: filtered ? 12 : 18),
            child: const V2Artwork('search_back', width: 18, directional: true),
          ),
        ),
      ),
    ],
  );
}

class V2FilterChip extends StatelessWidget {
  const V2FilterChip({
    super.key,
    required this.label,
    required this.minimumWidth,
    required this.onPressed,
    this.leading,
    this.arabicScript = false,
    this.selected = false,
    this.neutralSelection = false,
  });

  final String label;
  final double minimumWidth;
  final VoidCallback onPressed;
  final Widget? leading;
  final bool arabicScript;
  final bool selected;
  final bool neutralSelection;

  @override
  Widget build(BuildContext context) {
    final color = selected && !neutralSelection
        ? V2Colors.brand
        : V2Colors.strongInk;
    final fill = !selected
        ? V2Colors.neutral
        : neutralSelection
        ? V2Colors.ink.withValues(alpha: .10)
        : V2Colors.selectedLanguage;
    return V2Tap(
      label: label,
      onTap: onPressed,
      selected: selected,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Container(
          constraints: BoxConstraints(minHeight: 36, minWidth: minimumWidth),
          padding: EdgeInsets.symmetric(
            horizontal: leading == null ? 12 : 10,
            vertical: 5,
          ),
          decoration: BoxDecoration(
            color: fill,
            borderRadius: BorderRadius.circular(V2Metrics.pill),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (leading != null) ...[leading!, const SizedBox(width: 6)],
              Text(
                label,
                style: v2Type(
                  13,
                  arabicScript ? 21 : 17,
                  weight: arabicScript || (selected && neutralSelection)
                      ? FontWeight.w500
                      : FontWeight.w400,
                  tracking: arabicScript ? 0 : -3,
                  percent: !arabicScript,
                  arabicScript: arabicScript,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class V2FilterGroup extends StatelessWidget {
  const V2FilterGroup({
    super.key,
    required this.title,
    required this.children,
    this.trailingSpace = 24,
  });

  final String title;
  final List<Widget> children;
  final double trailingSpace;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        title,
        style: v2Type(
          14,
          18,
          weight: FontWeight.w500,
          color: V2Colors.searchInk,
        ),
      ),
      const SizedBox(height: 3),
      SizedBox(
        height: math.max(48, MediaQuery.textScalerOf(context).scale(21) + 22),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: EdgeInsetsDirectional.only(end: trailingSpace),
          child: Row(spacing: 8, children: children),
        ),
      ),
    ],
  );
}

class V2DoctorFilterControls extends StatelessWidget {
  const V2DoctorFilterControls({
    super.key,
    required this.specialty,
    required this.language,
    required this.onSpecialtyChanged,
    required this.onLanguageChanged,
    this.specialties,
  });

  final String? specialty;
  final String? language;
  final ValueChanged<String?> onSpecialtyChanged;
  final ValueChanged<String?> onLanguageChanged;
  final List<({String code, String? label})>? specialties;

  static const _specialtyWidths = {
    'general': 87.0,
    'cardio': 80.0,
    'skin': 65.0,
    'child': 70.0,
    'women': 85.0,
    'dental': 79.0,
    'mental': 81.0,
    'eye': 63.0,
  };

  Widget _specialtyIcon(String code, String? label, bool selected) {
    final tint = selected ? V2Colors.brand : null;
    if (label != null) {
      final icon = findSpecialization(label)?.icon;
      if (icon != null) {
        return Icon(icon, size: 16, color: tint ?? V2Colors.strongInk);
      }
      return V2Artwork('specialty_general', width: 16, tint: tint);
    }
    return V2Artwork(
      code == 'cardio' && selected
          ? 'specialty_cardio_selected'
          : 'specialty_$code',
      width: 16,
      tint: tint,
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = V2Strings.of(context);
    final availableSpecialties =
        specialties ??
        [for (final code in _specialtyWidths.keys) (code: code, label: null)];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (availableSpecialties.isNotEmpty) ...[
          V2FilterGroup(
            title: strings['specialties'],
            children: [
              for (final option in availableSpecialties)
                V2FilterChip(
                  key: ValueKey(option.code),
                  label: option.label ?? strings[option.code],
                  minimumWidth: _specialtyWidths[option.code] ?? 63,
                  leading: _specialtyIcon(
                    option.code,
                    option.label,
                    specialty == option.code,
                  ),
                  selected: specialty == option.code,
                  onPressed: () => onSpecialtyChanged(
                    specialty == option.code ? null : option.code,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 17),
        ],
        V2FilterGroup(
          title: strings['languages'],
          children: [
            V2FilterChip(
              key: const ValueKey('all'),
              label: strings['all'],
              minimumWidth: 49,
              selected: language == null,
              onPressed: () => onLanguageChanged(null),
            ),
            for (final (option, width) in const [
              (DoctorSpokenLanguage.persian, 65.0),
              (DoctorSpokenLanguage.urdu, 58.0),
              (DoctorSpokenLanguage.balochi, 67.0),
              (DoctorSpokenLanguage.english, 73.0),
            ])
              V2FilterChip(
                key: ValueKey(option.code),
                label: option.label,
                minimumWidth: width,
                arabicScript: option != DoctorSpokenLanguage.english,
                selected: language == option.code,
                onPressed: () => onLanguageChanged(
                  language == option.code ? null : option.code,
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class V2DoctorTile extends StatelessWidget {
  const V2DoctorTile({
    super.key,
    required this.name,
    required this.specialty,
    required this.photoLabel,
    required this.verifiedLabel,
    required this.available,
    required this.verified,
    required this.onOpen,
    required this.onPhoto,
    this.image,
    this.showDivider = true,
    this.dividerTrailing = 12,
    this.consultationStatus,
  });

  final String name;
  final String specialty;
  final String photoLabel;
  final String verifiedLabel;
  final bool available;
  final bool verified;
  final VoidCallback onOpen;
  final VoidCallback onPhoto;
  final ImageProvider? image;
  final bool showDivider;
  final double dividerTrailing;
  final String? consultationStatus;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          V2Tap(
            label: photoLabel,
            onTap: onPhoto,
            child: V2Avatar(diameter: 50, image: image, available: available),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: V2Tap(
              radius: 8,
              onTap: onOpen,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 50),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth: MediaQuery.textScalerOf(
                                context,
                              ).scale(168),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              spacing: 4,
                              children: [
                                Flexible(
                                  child: Text(
                                    name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: v2Type(
                                      16,
                                      20,
                                      weight: FontWeight.w500,
                                      tracking: -3,
                                      percent: true,
                                      color: V2Colors.strongInk,
                                    ),
                                  ),
                                ),
                                if (verified)
                                  V2VerificationBadge(label: verifiedLabel),
                              ],
                            ),
                          ),
                          Text(
                            specialty,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: v2Type(
                              13,
                              16.899999618530273,
                              tracking: .25,
                              color: V2Colors.ink.withValues(alpha: .6),
                            ),
                          ),
                          if (consultationStatus case final status?)
                            Text(
                              status,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: v2Type(
                                12,
                                16,
                                weight: FontWeight.w500,
                                color: V2Colors.brand,
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    const V2Artwork(
                      'discovery_next',
                      width: 16,
                      directional: true,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      const SizedBox(height: 11.5),
      if (showDivider)
        Padding(
          padding: EdgeInsetsDirectional.only(start: 63, end: dividerTrailing),
          child: SizedBox(
            width: double.infinity,
            height: 1,
            child: ColoredBox(color: V2Colors.separator),
          ),
        )
      else
        const SizedBox(height: 1),
      const SizedBox(height: 11.5),
    ],
  );
}

class V2NavDestination {
  const V2NavDestination(this.label, this.icon) : materialIcon = null;
  const V2NavDestination.material(this.label, this.materialIcon) : icon = null;
  final String label;
  final String? icon;
  final IconData? materialIcon;
}

class V2PendingDiscoveryCard extends StatelessWidget {
  const V2PendingDiscoveryCard({
    super.key,
    required this.label,
    required this.doctorName,
    required this.onTap,
  });

  final String label;
  final String doctorName;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => V2Tap(
    onTap: onTap,
    radius: 14,
    child: Container(
      constraints: const BoxConstraints(minHeight: 55),
      padding: const EdgeInsetsDirectional.fromSTEB(12, 8, 11, 8),
      decoration: BoxDecoration(
        color: V2Colors.paleBlue,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        spacing: 8,
        children: [
          const V2Artwork('pending_schedule', width: 19),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: v2Type(
                    14,
                    18,
                    weight: FontWeight.w500,
                    tracking: -3,
                    percent: true,
                    color: V2Colors.strongInk,
                  ),
                ),
                Text(
                  doctorName,
                  style: v2Type(
                    12,
                    16,
                    tracking: .10000000149011612,
                    color: V2Colors.secondaryInk,
                  ),
                ),
              ],
            ),
          ),
          const V2Artwork('pending_next', width: 18, directional: true),
        ],
      ),
    ),
  );
}

class V2NavigationBar extends StatelessWidget {
  const V2NavigationBar({
    super.key,
    required this.destinations,
    required this.selected,
    required this.onSelected,
    this.preserveSourceColors = true,
  });

  final List<V2NavDestination> destinations;
  final int selected;
  final ValueChanged<int> onSelected;
  final bool preserveSourceColors;

  @override
  Widget build(BuildContext context) => Material(
    color: V2Colors.surface,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: SizedBox(
            width: double.infinity,
            height: 1,
            child: ColoredBox(color: V2Colors.separator),
          ),
        ),
        const SizedBox(height: 26.5),
        Padding(
          padding: const EdgeInsets.only(bottom: 2),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final mirror = Directionality.of(context) == TextDirection.rtl
                  ? -1
                  : 1;
              final authoredStep = constraints.maxWidth * 135 / 393;
              final slotStep = constraints.maxWidth / destinations.length;
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var i = 0; i < destinations.length; i++)
                    Expanded(
                      child: V2Tap(
                        label: destinations[i].label,
                        onTap: () => onSelected(i),
                        selected: i == selected,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 48),
                          child: Transform.translate(
                            offset: Offset(
                              destinations.length == 3
                                  ? mirror * (i - 1) * (authoredStep - slotStep)
                                  : 0,
                              0,
                            ),
                            child: Column(
                              children: [
                                if (destinations[i].materialIcon
                                    case final icon?)
                                  Icon(
                                    icon,
                                    size: 24,
                                    color: i == selected
                                        ? V2Colors.strongInk
                                        : V2Colors.muted,
                                  )
                                else
                                  V2Artwork(
                                    destinations[i].icon!,
                                    width: 24,
                                    tint: selected == 0 && preserveSourceColors
                                        ? null
                                        : i == selected
                                        ? V2Colors.strongInk
                                        : V2Colors.muted,
                                  ),
                                Text(
                                  destinations[i].label,
                                  textAlign: TextAlign.center,
                                  style: v2Type(
                                    12,
                                    15,
                                    tracking: -3,
                                    percent: true,
                                    weight: i == selected && selected == 0
                                        ? FontWeight.w500
                                        : FontWeight.w400,
                                    color: i == selected
                                        ? V2Colors.strongInk
                                        : V2Colors.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ],
    ),
  );
}

class V2PortraitPreview extends StatelessWidget {
  const V2PortraitPreview({
    super.key,
    this.image,
    required this.fee,
    required this.experience,
    required this.consultLabel,
    required this.onConsult,
  });

  final ImageProvider? image;
  final String fee;
  final String experience;
  final String consultLabel;
  final VoidCallback onConsult;

  static Widget position(Widget panel) => LayoutBuilder(
    builder: (context, constraints) {
      final viewport = MediaQuery.paddingOf(context);
      // The source positions the 322 dp panel at y200 within an 852 dp frame.
      final top = math.max(
        viewport.top,
        math.min(
          (constraints.maxHeight - 322) * 200 / (852 - 322),
          constraints.maxHeight - viewport.bottom,
        ),
      );
      return Padding(
        padding: EdgeInsets.only(top: top, bottom: viewport.bottom),
        child: Align(alignment: Alignment.topCenter, child: panel),
      );
    },
  );

  static Future<T?> show<T>(
    BuildContext context, {
    required String dismissLabel,
    required WidgetBuilder panelBuilder,
  }) => showGeneralDialog<T>(
    context: context,
    barrierDismissible: true,
    barrierLabel: dismissLabel,
    barrierColor: V2Colors.portraitShade.withValues(
      alpha: V2Colors.portraitPaintOpacity * V2Colors.portraitLayerOpacity,
    ),
    pageBuilder: (_, _, _) =>
        V2Localized(child: position(Builder(builder: panelBuilder))),
  );

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = math.min(258.0, math.max(0.0, constraints.maxWidth - 32));
        return Material(
          color: V2Colors.surface,
          borderRadius: BorderRadius.circular(28),
          clipBehavior: Clip.antiAlias,
          child: SizedBox(
            width: width,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: width,
                  height: math.min(
                    256.0,
                    math.max(0.0, constraints.maxHeight - 82),
                  ),
                  child: ColoredBox(
                    color: V2Colors.neutral,
                    child: image == null
                        ? null
                        : Image(
                            image: image!,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => const SizedBox.expand(),
                          ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: Row(
                    spacing: 8,
                    children: [
                      Expanded(
                        child: Container(
                          constraints: const BoxConstraints(minHeight: 44),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 13.5,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: V2Colors.neutral,
                            borderRadius: BorderRadius.circular(V2Metrics.pill),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Flexible(
                                flex: 77,
                                fit: FlexFit.tight,
                                child: _Metric(art: 'portrait_fee', label: fee),
                              ),
                              const Padding(
                                padding: EdgeInsets.symmetric(horizontal: 8),
                                child: SizedBox(
                                  width: 1,
                                  height: 15,
                                  child: ColoredBox(color: Color(0xffdbdbdb)),
                                ),
                              ),
                              Flexible(
                                flex: 65,
                                fit: FlexFit.tight,
                                child: _Metric(
                                  art: 'portrait_experience',
                                  label: experience,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      V2Tap(
                        label: consultLabel,
                        onTap: onConsult,
                        child: Container(
                          width: 48,
                          height: 50,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: V2Colors.brand,
                            borderRadius: BorderRadius.circular(V2Metrics.pill),
                          ),
                          child: const V2Artwork('portrait_chat', width: 23),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.art, required this.label});
  final String art;
  final String label;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      V2Artwork(art, width: 15),
      const SizedBox(width: 5),
      Flexible(
        child: FittedBox(
          alignment: AlignmentDirectional.centerStart,
          fit: BoxFit.scaleDown,
          child: Text(
            label,
            maxLines: 1,
            softWrap: false,
            style: v2Type(
              14,
              17,
              weight: FontWeight.w500,
              color: V2Colors.strongInk,
            ),
          ),
        ),
      ),
    ],
  );
}
