// The test binding's handling of a font that finishes loading after a test's
// body has ended (see `support/late_font_test_binding.dart` for why that happens).
//
// These drive `runTest` and `postTest` by hand, the way `testWidgets` does, so
// the font can be made to land exactly between the two.
import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/test_fonts.dart';

void main() {
  final TestWidgetsFlutterBinding binding =
      TestWidgetsFlutterBinding.ensureInitialized();

  /// Runs [body] as `testWidgets` would, then [betweenBodyAndTeardown] in real
  /// time, then the teardown. Returns the failures the framework reported.
  Future<List<FlutterErrorDetails>> runWidgetTest({
    required Future<void> Function() betweenBodyAndTeardown,
  }) async {
    final List<FlutterErrorDetails> reported = <FlutterErrorDetails>[];
    final TestExceptionReporter previous = reportTestException;
    reportTestException =
        (FlutterErrorDetails details, String _) => reported.add(details);
    try {
      await binding.runTest(() async {}, () {});
      await betweenBodyAndTeardown();
      binding.postTest();
    } finally {
      reportTestException = previous;
    }
    return reported;
  }

  /// Loads a font and waits until the framework has been notified of it.
  Future<void> loadFont() async {
    final Completer<void> notified = Completer<void>();
    void listener() {
      if (!notified.isCompleted) notified.complete();
    }

    binding.systemFonts.addListener(listener);
    await ui.loadFontFromList(validRegularFontBytes(), fontFamily: 'LateFont');
    await notified.future;
    binding.systemFonts.removeListener(listener);
    // Let the handler of that notification run to its end.
    await Future<void>.delayed(Duration.zero);
  }

  test('a font landing after the body gets its frame, and the test passes',
      () async {
    int? pending;
    final List<FlutterErrorDetails> reported =
        await runWidgetTest(betweenBodyAndTeardown: () async {
      await loadFont();
      pending = binding.transientCallbackCount;
    });

    expect(pending, 1, reason: 'the font must land with a text on screen');
    expect(binding.transientCallbackCount, 0);
    expect(reported, isEmpty);
  });

  test('a callback that is not a font\'s is left for the framework to judge',
      () async {
    bool ran = false;
    late int leak;
    await runWidgetTest(betweenBodyAndTeardown: () async {
      leak = binding.scheduleFrameCallback((Duration _) => ran = true);
      await loadFont();
    });

    expect(ran, isFalse, reason: 'running it would hide a real leak');
    expect(binding.transientCallbackCount, 2);
    binding.cancelFrameCallbackWithId(leak);
  });

  test('so is one scheduled after the font landed', () async {
    bool ran = false;
    late int leak;
    await runWidgetTest(betweenBodyAndTeardown: () async {
      await loadFont();
      leak = binding.scheduleFrameCallback((Duration _) => ran = true);
    });

    expect(ran, isFalse, reason: 'running it would hide a real leak');
    binding.cancelFrameCallbackWithId(leak);
  });
}
