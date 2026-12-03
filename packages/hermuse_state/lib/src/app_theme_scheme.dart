import 'package:riverpod/riverpod.dart';
import 'package:yellow_stick_ui_core/yellow_stick_ui_core.dart';

import 'providers.dart';

/// Device-local colour scheme, shared by the native and web settings
/// surfaces. The light/dark choice stays [appThemeProvider].
final appThemeSchemeProvider =
    AsyncNotifierProvider<AppThemeSchemeNotifier, YsThemeScheme>(
      AppThemeSchemeNotifier.new,
    );

final class AppThemeSchemeNotifier extends AsyncNotifier<YsThemeScheme> {
  static const _key = 'app_theme_scheme';

  @override
  Future<YsThemeScheme> build() async {
    final saved = await ref.watch(hermuseDatabaseProvider).readSetting(_key);
    for (final scheme in YsThemeScheme.values) {
      if (scheme.name == saved) return scheme;
    }
    return YsThemeScheme.yellow;
  }

  /// Publishes the choice only once it is saved.
  Future<void> setScheme(YsThemeScheme scheme) async {
    await future;
    await ref.read(hermuseDatabaseProvider).writeSetting(_key, scheme.name);
    if (ref.mounted) state = AsyncData(scheme);
  }
}
