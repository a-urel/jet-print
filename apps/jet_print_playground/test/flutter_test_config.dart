// Test bootstrap for the playground: its designer screens load fonts, so their
// widget tests need the same binding the library's do.
// English as the host's language, for the same reason as there: Chrome would
// otherwise report the machine's own.
import 'dart:async';
import 'dart:ui' show Locale;

import 'package:flutter_test/flutter_test.dart';

import '../../../packages/jet_print/test/support/late_font_test_binding.dart'
    if (dart.library.js_interop) 'support/late_font_test_binding_web.dart';

Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  LateFontTestBinding.install();
  TestWidgetsFlutterBinding.ensureInitialized()
      .platformDispatcher
      .localesTestValue = const <Locale>[Locale('en', 'US')];
  await testMain();
}
