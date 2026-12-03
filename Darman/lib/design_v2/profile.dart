import 'package:flutter/material.dart';

import 'auth.dart';
import 'foundation.dart';
import 'localization.dart';

class V2ProfileDestination extends StatelessWidget {
  const V2ProfileDestination({
    super.key,
    required this.title,
    required this.description,
    required this.icon,
    required this.onTap,
    this.divider = true,
    this.destructive = false,
    this.trailing = const V2Artwork(
      'profile_next',
      width: 19,
      directional: true,
    ),
  });

  final String title;
  final String description;
  final Widget icon;
  final VoidCallback? onTap;
  final bool divider;
  final bool destructive;
  final Widget trailing;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      V2Tap(
        onTap: onTap,
        radius: 14,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 73),
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(0, 8, 6, 8),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: destructive
                        ? const Color(0xffa03027).withValues(alpha: .08)
                        : V2Colors.neutral,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: icon,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        style: v2Type(
                          16,
                          21,
                          weight: FontWeight.w500,
                          tracking: -2.5999999046325684,
                          percent: true,
                        ),
                      ),
                      if (description.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          description,
                          style: v2Type(
                            13,
                            17,
                            tracking: -.6499999761581421,
                            percent: true,
                            color: V2Colors.ink.withValues(alpha: .69),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                trailing,
              ],
            ),
          ),
        ),
      ),
      if (divider)
        Padding(
          padding: const EdgeInsetsDirectional.only(start: 56),
          child: SizedBox(
            height: 1,
            width: double.infinity,
            child: ColoredBox(color: V2Colors.sheetSeparator),
          ),
        ),
    ],
  );
}

const v2DisplayLanguageNames = {'en': 'English', 'fa': 'فارسی', 'ur': 'اردو'};

Future<void> showV2AppLanguagePicker(BuildContext context) async {
  final preference = V2LocaleHost.of(context);
  if (preference == null) return;
  await showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: V2AuthSheet.scrim,
    builder: (_) => V2Localized(
      child: V2Surface(child: _V2AppLanguageSheet(preference: preference)),
    ),
  );
}

class _V2AppLanguageSheet extends StatefulWidget {
  const _V2AppLanguageSheet({required this.preference});
  final V2LocalePreference preference;
  @override
  State<_V2AppLanguageSheet> createState() => _V2AppLanguageSheetState();
}

class _V2AppLanguageSheetState extends State<_V2AppLanguageSheet> {
  late Locale _selected = widget.preference.value;
  bool _saving = false;
  bool _failed = false;

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _failed = false;
    });
    var saved = false;
    try {
      saved = await widget.preference.select(_selected);
    } catch (_) {}
    if (!mounted) return;
    if (saved) {
      Navigator.of(context).pop();
    } else {
      setState(() {
        _saving = false;
        _failed = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = V2Strings.of(context);
    return SafeArea(
      top: false,
      child: V2SheetSurface(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              V2AuthSheetHeading(
                title: strings['appLanguage'],
                closeLabel: strings['dismiss'],
                onClose: () => Navigator.of(context).pop(),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                child: Column(
                  spacing: 8,
                  children: [
                    for (final locale in v2Locales)
                      V2Tap(
                        label: v2DisplayLanguageNames[locale.languageCode],
                        selected: locale == _selected,
                        onTap: _saving
                            ? null
                            : () => setState(() => _selected = locale),
                        radius: 15,
                        child: Container(
                          alignment: Alignment.center,
                          constraints: const BoxConstraints(minHeight: 54),
                          decoration: BoxDecoration(
                            color: locale == _selected
                                ? V2Colors.paleBlue
                                : V2Colors.neutral,
                            borderRadius: BorderRadius.circular(15),
                          ),
                          child: Text(
                            v2DisplayLanguageNames[locale.languageCode]!,
                            style: v2Type(
                              16,
                              22,
                              weight: FontWeight.w500,
                              arabicScript: locale.languageCode != 'en',
                              color: locale == _selected
                                  ? V2Colors.brand
                                  : V2Colors.ink,
                            ),
                          ),
                        ),
                      ),
                    if (_failed) Text(strings['saveLanguageError']),
                    const SizedBox(height: 12),
                    V2PrimaryButton(
                      label: strings['useLanguage'],
                      onPressed: _saving ? null : _save,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
