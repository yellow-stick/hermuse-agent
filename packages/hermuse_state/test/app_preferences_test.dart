import 'package:hermuse_data/hermuse_data.dart';
import 'package:hermuse_data/native.dart';
import 'package:hermuse_state/hermuse_state.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:test/test.dart';
import 'package:yellow_stick_ui_core/yellow_stick_ui_core.dart';

void main() {
  late HermuseDatabase db;
  late ProviderContainer container;

  ProviderContainer openScope() => ProviderContainer(
    overrides: [hermuseDatabaseProvider.overrideWithValue(db)],
  );

  setUp(() {
    db = openMemoryDatabase();
    container = openScope();
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  test('the interface language defaults to system and persists', () async {
    expect(
      await container.read(appLanguageProvider.future),
      AppLanguage.system,
    );
    await container
        .read(appLanguageProvider.notifier)
        .setLanguage(AppLanguage.chineseSimplified);
    container.dispose();
    container = openScope();
    expect(
      await container.read(appLanguageProvider.future),
      AppLanguage.chineseSimplified,
    );

    await container
        .read(appLanguageProvider.notifier)
        .setLanguage(AppLanguage.english);
    container.dispose();
    container = openScope();
    expect(
      await container.read(appLanguageProvider.future),
      AppLanguage.english,
    );
  });

  test('the colour scheme defaults to yellow and persists', () async {
    expect(
      await container.read(appThemeSchemeProvider.future),
      YsThemeScheme.yellow,
    );
    await container
        .read(appThemeSchemeProvider.notifier)
        .setScheme(YsThemeScheme.ocean);
    container.dispose();
    container = openScope();
    expect(
      await container.read(appThemeSchemeProvider.future),
      YsThemeScheme.ocean,
    );
  });

  test('an unknown stored value falls back to the default', () async {
    await db.writeSetting('app_language', 'fr');
    await db.writeSetting('app_theme_scheme', 'neon');
    expect(
      await container.read(appLanguageProvider.future),
      AppLanguage.system,
    );
    expect(
      await container.read(appThemeSchemeProvider.future),
      YsThemeScheme.yellow,
    );
  });
}
