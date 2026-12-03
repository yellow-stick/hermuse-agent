import 'package:riverpod/riverpod.dart';

import 'providers.dart';

/// Which language the interface uses. [system] follows the device language.
///
/// Stored device-locally, like the theme, so every surface (native settings,
/// web settings) reads the same preference.
enum AppLanguage { system, english, chineseSimplified }

/// Device-local interface language, shared by the native and web settings
/// surfaces.
final appLanguageProvider =
    AsyncNotifierProvider<AppLanguageNotifier, AppLanguage>(
      AppLanguageNotifier.new,
    );

final class AppLanguageNotifier extends AsyncNotifier<AppLanguage> {
  static const _key = 'app_language';

  @override
  Future<AppLanguage> build() async {
    final saved = await ref.watch(hermuseDatabaseProvider).readSetting(_key);
    return switch (saved) {
      'en' => AppLanguage.english,
      'zh-Hans' => AppLanguage.chineseSimplified,
      _ => AppLanguage.system,
    };
  }

  /// Publishes the choice only once it is saved; a failed write keeps the
  /// current language and is reported by the settings surface.
  Future<void> setLanguage(AppLanguage language) async {
    await future;
    final value = switch (language) {
      AppLanguage.english => 'en',
      AppLanguage.chineseSimplified => 'zh-Hans',
      AppLanguage.system => 'system',
    };
    await ref.read(hermuseDatabaseProvider).writeSetting(_key, value);
    if (ref.mounted) state = AsyncData(language);
  }
}
