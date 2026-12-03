import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Pins the test platform to English.
///
/// The app follows the device language, so a test machine set to Chinese
/// would render the Chinese catalogue and break every expectation written
/// against the English source strings. Tests that exercise another language
/// override the locale themselves.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  const english = Locale('en', 'US');
  TestWidgetsFlutterBinding.ensureInitialized().platformDispatcher
    ..localeTestValue = english
    ..localesTestValue = const [english];
  await testMain();
}
