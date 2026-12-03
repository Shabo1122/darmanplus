import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'package:shared_preferences/shared_preferences.dart';

import 'strings.g.dart';

const v2Locales = [Locale('en'), Locale('fa'), Locale('ur')];

String v2LanguageCode(BuildContext context) =>
    V2LocaleHost.of(context)?.value.languageCode ??
    Localizations.localeOf(context).languageCode;

/// The device preference is independent of the languages a doctor speaks.
class V2LocalePreference extends ValueNotifier<Locale> {
  V2LocalePreference(this._store)
    : super(resolve(_store.getString(preferenceKey)));

  static const preferenceKey = 'darman.v2.display_locale';
  final SharedPreferences _store;

  static Locale resolve(String? language) => v2Locales.firstWhere(
    (locale) => locale.languageCode == language,
    orElse: () => v2Locales.first,
  );

  Future<bool> select(Locale requested) async {
    final locale = resolve(requested.languageCode);
    if (!await _store.setString(preferenceKey, locale.languageCode))
      return false;
    value = locale;
    return true;
  }
}

class V2Strings {
  const V2Strings._(this._values);
  final Map<String, String> _values;

  static const delegate = _V2StringsDelegate();
  static V2Strings of(BuildContext context) =>
      Localizations.of<V2Strings>(context, V2Strings)!;

  static V2Strings forLocale(Locale? locale) => V2Strings._(
    v2Translations[V2LocalePreference.resolve(
      locale?.languageCode,
    ).languageCode]!,
  );

  String operator [](String key) => _values[key]!;
}

/// Places the design locale above an adopted route subtree. Legacy route
/// siblings continue to inherit the original MaterialApp configuration.
class V2Localized extends StatelessWidget {
  const V2Localized({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final preference = V2LocaleHost.of(context);
    return Localizations.override(
      context: context,
      locale: preference?.value ?? const Locale('en'),
      delegates: const [
        V2Strings.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      child: child,
    );
  }
}

class V2LocaleHost extends StatefulWidget {
  const V2LocaleHost({super.key, required this.child});
  final Widget child;

  static V2LocalePreference? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_V2LocaleScope>()?.notifier;

  @override
  State<V2LocaleHost> createState() => _V2LocaleHostState();
}

class _V2LocaleHostState extends State<V2LocaleHost> {
  V2LocalePreference? _preference;

  @override
  void initState() {
    super.initState();
    _restore();
  }

  Future<void> _restore() async {
    final store = await SharedPreferences.getInstance();
    if (mounted) {
      setState(() => _preference = V2LocalePreference(store));
    }
  }

  @override
  void dispose() {
    _preference?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _V2LocaleScope(notifier: _preference, child: widget.child);
}

class _V2LocaleScope extends InheritedNotifier<V2LocalePreference> {
  const _V2LocaleScope({super.notifier, required super.child});
}

class _V2StringsDelegate extends LocalizationsDelegate<V2Strings> {
  const _V2StringsDelegate();
  @override
  bool isSupported(Locale locale) =>
      v2Locales.contains(Locale(locale.languageCode));

  @override
  Future<V2Strings> load(Locale locale) =>
      SynchronousFuture(V2Strings.forLocale(locale));

  @override
  bool shouldReload(_V2StringsDelegate old) => false;
}
