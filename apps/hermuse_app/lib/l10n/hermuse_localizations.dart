import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'zh.dart';

/// Interface strings of the Hermuse app.
///
/// English source strings are the keys: [tr] looks the text up in the active
/// catalogue and falls back to the source, so a missed translation stays
/// readable instead of breaking a screen. Interpolated strings use `{name}`
/// placeholders filled from [tr]'s arguments.
final class HermuseLocalizations {
  const HermuseLocalizations(this.locale);

  /// English is the source language: no catalogue is needed.
  static const english = HermuseLocalizations(Locale('en'));
  static const chineseSimplified = HermuseLocalizations(
    Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans'),
  );

  /// The interface languages the app carries.
  static const supportedLocales = [
    Locale('en'),
    Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans'),
  ];

  static const delegate = _HermuseLocalizationsDelegate();

  final Locale locale;

  bool get isChinese => locale.languageCode == 'zh';

  static HermuseLocalizations of(BuildContext context) =>
      Localizations.of<HermuseLocalizations>(context, HermuseLocalizations) ??
      english;

  /// [source] in the active language, with `{name}` placeholders replaced.
  String tr(String source, [Map<String, Object?> args = const {}]) {
    var text = isChinese ? (zhStrings[source] ?? source) : source;
    for (final MapEntry(:key, :value) in args.entries) {
      text = text.replaceAll('{$key}', '$value');
    }
    return text;
  }
}

final class _HermuseLocalizationsDelegate
    extends LocalizationsDelegate<HermuseLocalizations> {
  const _HermuseLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) =>
      locale.languageCode == 'en' || locale.languageCode == 'zh';

  @override
  Future<HermuseLocalizations> load(Locale locale) => SynchronousFuture(
    locale.languageCode == 'zh'
        ? HermuseLocalizations.chineseSimplified
        : HermuseLocalizations.english,
  );

  @override
  bool shouldReload(_HermuseLocalizationsDelegate old) => false;
}

/// The interface locale for the device's ordered [locales]: the first one
/// whose language is supported (any Chinese variant, Traditional included,
/// maps to Simplified), else English. The order matters — a device set to
/// ["English", "中文"] reads in English.
Locale resolveHermuseLocale(List<Locale>? locales) {
  for (final locale in locales ?? const <Locale>[]) {
    for (final supported in HermuseLocalizations.supportedLocales) {
      if (supported.languageCode == locale.languageCode) return supported;
    }
  }
  return HermuseLocalizations.english.locale;
}

extension HermuseLocalize on BuildContext {
  /// [source] in the active interface language.
  String tr(String source, [Map<String, Object?> args = const {}]) =>
      HermuseLocalizations.of(this).tr(source, args);
}
