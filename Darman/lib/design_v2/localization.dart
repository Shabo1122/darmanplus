import 'package:flutter/cupertino.dart'
    show CupertinoLocalizations, DefaultCupertinoLocalizations;
import 'package:flutter/material.dart'
    show MaterialLocalizations, DefaultMaterialLocalizations;
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'package:shared_preferences/shared_preferences.dart';

import 'strings.g.dart';

const v2Locales = [Locale('en'), Locale('fa'), Locale('ur')];

/// The device preference is deliberately separate from doctor capabilities
/// and from the locale inherited by the legacy Wallet subtree.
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

  String operator [](String key) => _values[key]!;
}

class _V2StringsDelegate extends LocalizationsDelegate<V2Strings> {
  const _V2StringsDelegate();
  @override
  bool isSupported(Locale locale) =>
      v2Locales.contains(Locale(locale.languageCode));

  @override
  Future<V2Strings> load(Locale locale) => SynchronousFuture(
    V2Strings._(
      v2Translations[V2LocalePreference.resolve(
        locale.languageCode,
      ).languageCode]!,
    ),
  );

  @override
  bool shouldReload(_V2StringsDelegate old) => false;
}

/// Flutter's Directionality is derived from WidgetsLocalizations. This
/// delegate supports the scoped locale without changing legacy app delegates.
class V2WidgetsLocalizations extends DefaultWidgetsLocalizations {
  V2WidgetsLocalizations(this.locale);
  final Locale locale;
  static const delegate = _V2WidgetsDelegate();
  @override
  TextDirection get textDirection =>
      locale.languageCode == 'en' ? TextDirection.ltr : TextDirection.rtl;
}

class _V2WidgetsDelegate extends LocalizationsDelegate<WidgetsLocalizations> {
  const _V2WidgetsDelegate();
  @override
  bool isSupported(Locale locale) => V2Strings.delegate.isSupported(locale);
  @override
  Future<WidgetsLocalizations> load(Locale locale) =>
      SynchronousFuture(V2WidgetsLocalizations(locale));
  @override
  bool shouldReload(_V2WidgetsDelegate old) => false;
}

/// Framework controls retain their default labels until the app adopts its
/// full localization delegate set. Preview labels and layout are scoped here.
const v2MaterialDelegate = _V2FrameworkDelegate<MaterialLocalizations>(
  _material,
);
const v2CupertinoDelegate = _V2FrameworkDelegate<CupertinoLocalizations>(
  _cupertino,
);

MaterialLocalizations _material(Locale _) =>
    const DefaultMaterialLocalizations();
CupertinoLocalizations _cupertino(Locale _) =>
    const DefaultCupertinoLocalizations();

class _V2FrameworkDelegate<T> extends LocalizationsDelegate<T> {
  const _V2FrameworkDelegate(this.localization);
  final T Function(Locale) localization;
  @override
  bool isSupported(Locale locale) => V2Strings.delegate.isSupported(locale);
  @override
  Future<T> load(Locale locale) => SynchronousFuture(localization(locale));
  @override
  bool shouldReload(_V2FrameworkDelegate<T> old) => false;
}
