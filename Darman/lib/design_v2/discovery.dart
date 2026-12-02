import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'foundation.dart';

class V2DiscoveryHeader extends StatelessWidget {
  const V2DiscoveryHeader({
    super.key,
    required this.searchLabel,
    required this.profileLabel,
    required this.onSearch,
    required this.onProfile,
  });

  final String searchLabel;
  final String profileLabel;
  final VoidCallback onSearch;
  final VoidCallback onProfile;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 45,
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        const V2Artwork('wordmark', width: 100, height: 19.452241897583008),
        DecoratedBox(
          decoration: BoxDecoration(
            color: V2Colors.field,
            borderRadius: BorderRadius.circular(V2Metrics.pill),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              V2IconAction(
                label: searchLabel,
                onPressed: onSearch,
                art: const V2Artwork('discovery_search', width: 18),
                extent: 42,
                visualSize: 36,
              ),
              V2IconAction(
                label: profileLabel,
                onPressed: onProfile,
                fill: V2Colors.surface,
                art: const V2Artwork('profile', width: 20),
                extent: 40,
                visualSize: 36,
              ),
            ],
          ),
        ),
      ],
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
  });

  final TextEditingController controller;
  final String hint;
  final String backLabel;
  final VoidCallback onBack;
  final ValueChanged<String>? onChanged;
  final bool filtered;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 42),
    decoration: BoxDecoration(
      color: V2Colors.field,
      borderRadius: BorderRadius.circular(V2Metrics.pill),
    ),
    child: Row(
      children: [
        V2IconAction(
          label: backLabel,
          onPressed: onBack,
          extent: 36,
          visualSize: 24,
          art: Padding(
            padding: EdgeInsetsDirectional.only(start: filtered ? 0 : 6),
            child: const V2Artwork('search_back', width: 18, directional: true),
          ),
        ),
        if (filtered) const SizedBox(width: 1),
        Expanded(
          child: V2Field(
            controller: controller,
            onChanged: onChanged,
            hint: hint,
            semanticLabel: hint,
            action: TextInputAction.search,
            padding: const EdgeInsetsDirectional.only(
              end: 12,
              top: 8,
              bottom: 8,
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
      ],
    ),
  );
}

class V2FilterChip extends StatelessWidget {
  const V2FilterChip({
    super.key,
    required this.label,
    required this.minimumWidth,
    required this.onPressed,
    this.icon,
    this.arabicScript = false,
    this.selected = false,
  });

  final String label;
  final double minimumWidth;
  final VoidCallback onPressed;
  final String? icon;
  final bool arabicScript;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final color = selected ? V2Colors.brand : V2Colors.strongInk;
    return V2Tap(
      label: label,
      onTap: onPressed,
      selected: selected,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Container(
          constraints: BoxConstraints(minHeight: 36, minWidth: minimumWidth),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          decoration: BoxDecoration(
            color: selected ? V2Colors.selectedLanguage : V2Colors.neutral,
            borderRadius: BorderRadius.circular(V2Metrics.pill),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                V2Artwork(
                  icon!,
                  width: 16,
                  tint: selected ? V2Colors.brand : null,
                ),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: v2Type(
                  13,
                  arabicScript ? 21 : 17,
                  weight: arabicScript ? FontWeight.w500 : FontWeight.w400,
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
                          Row(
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
                              if (verified) ...[
                                const SizedBox(width: 4),
                                V2VerificationBadge(label: verifiedLabel),
                              ],
                            ],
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
          padding: const EdgeInsetsDirectional.only(start: 62, end: 13),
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
  const V2NavDestination(this.label, this.icon);
  final String label;
  final String icon;
}

class V2NavigationBar extends StatelessWidget {
  const V2NavigationBar({
    super.key,
    required this.destinations,
    required this.selected,
    required this.onSelected,
  });

  final List<V2NavDestination> destinations;
  final int selected;
  final ValueChanged<int> onSelected;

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
          child: Row(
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
                      child: Column(
                        children: [
                          V2Artwork(
                            destinations[i].icon,
                            width: 24,
                            tint: selected == 0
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
                              weight: i == selected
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
            ],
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

  static const alignment = Alignment(0, -0.24528301886792453);

  static Future<T?> show<T>(
    BuildContext context, {
    required String dismissLabel,
    required V2PortraitPreview panel,
  }) => showGeneralDialog<T>(
    context: context,
    barrierDismissible: true,
    barrierLabel: dismissLabel,
    barrierColor: V2Colors.portraitShade.withValues(
      alpha: V2Colors.portraitPaintOpacity * V2Colors.portraitLayerOpacity,
    ),
    pageBuilder: (_, _, _) => SafeArea(
      child: Align(alignment: alignment, child: panel),
    ),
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
        child: Text(
          label,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: v2Type(
            14,
            17,
            weight: FontWeight.w500,
            color: V2Colors.strongInk,
          ),
        ),
      ),
    ],
  );
}
