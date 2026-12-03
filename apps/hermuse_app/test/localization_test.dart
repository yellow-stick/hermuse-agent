import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermuse_app/l10n/hermuse_localizations.dart';

void main() {
  test('the device language order decides the interface language', () {
    expect(
      resolveHermuseLocale(const [Locale('en', 'US'), Locale('zh', 'CN')]),
      const Locale('en'),
    );
    expect(
      resolveHermuseLocale(const [Locale('zh', 'CN'), Locale('en', 'US')]),
      HermuseLocalizations.chineseSimplified.locale,
    );
    // An unsupported first entry is skipped, not treated as English.
    expect(
      resolveHermuseLocale(const [Locale('fr', 'FR'), Locale('zh', 'CN')]),
      HermuseLocalizations.chineseSimplified.locale,
    );
  });

  test('any Chinese variant maps to Simplified; the rest falls back to '
      'English', () {
    expect(
      resolveHermuseLocale(const [
        Locale.fromSubtags(
          languageCode: 'zh',
          scriptCode: 'Hant',
          countryCode: 'TW',
        ),
      ]),
      HermuseLocalizations.chineseSimplified.locale,
    );
    expect(
      resolveHermuseLocale(const [Locale('fr', 'FR')]),
      const Locale('en'),
    );
    expect(resolveHermuseLocale(null), const Locale('en'));
    expect(resolveHermuseLocale(const []), const Locale('en'));
  });

  test('tr fills placeholders and keeps the source when no translation '
      'exists', () {
    expect(
      HermuseLocalizations.english.tr('Run {command}, then retry.', {
        'command': 'brew install git',
      }),
      'Run brew install git, then retry.',
    );
    expect(HermuseLocalizations.chineseSimplified.tr('Feed'), '动态');
    expect(
      HermuseLocalizations.chineseSimplified.tr('Not translated at all'),
      'Not translated at all',
    );
  });
}
