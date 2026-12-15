// The widget-test binding this workspace runs under: the framework's own, plus
// the one frame a late font notification is owed.
//
// Mounting the designer loads its fonts with `dart:ui`'s `loadFontFromList`,
// unawaited. The engine's answer needs the real event loop or a microtask
// flush, and a widget test's fake-async body often ends before it gets either,
// so the answer arrives once the widgets are gone. The framework then asks
// every text on screen — by then only `flutter_test`'s own "Test finished." —
// to lay out again on the next frame. An app draws that frame. A finished test
// never does.
//
// Up to Flutter 3.47 nobody looked: the check for leftover frame callbacks ran
// at the end of the body, before the answer arrived. Flutter 3.50 runs it in
// `postTest`, after it (flutter/flutter#193476), and fails the test for "an
// animation still running".
//
// So this draws the frame. It does not relax the check, which still runs, right
// after: the frame is drawn only when every pending callback is one a font
// notification added. Anything else pending is a possible leak, so then nothing
// is drawn and the framework judges what it finds.
// `test/tool/late_font_frame_test.dart` covers both cases.
import 'package:flutter_test/flutter_test.dart';

/// An [AutomatedTestWidgetsFlutterBinding] that, before a test's teardown
/// checks run, draws the frame a late font notification asked for.
class LateFontTestBinding extends AutomatedTestWidgetsFlutterBinding {
  /// Installs this binding. Call it before anything else initializes one.
  static void install() => LateFontTestBinding();

  /// Pending frame callbacks as the current font notification began.
  int _pendingBefore = 0;

  /// Pending frame callbacks that font notifications added since the last
  /// frame.
  int _pendingForFonts = 0;

  @override
  void initInstances() {
    super.initInstances();
    // Listeners are called in the order they were added, so this one, added
    // before any text exists, sees the count before any text adds to it.
    systemFonts.addListener(() => _pendingBefore = transientCallbackCount);
  }

  @override
  Future<void> handleSystemMessage(Object systemMessage) async {
    _pendingBefore = transientCallbackCount;
    await super.handleSystemMessage(systemMessage);
    _pendingForFonts += transientCallbackCount - _pendingBefore;
  }

  @override
  void handleBeginFrame(Duration? rawTimeStamp) {
    _pendingForFonts = 0;
    super.handleBeginFrame(rawTimeStamp);
  }

  @override
  void postTest() {
    if (_pendingForFonts > 0 && _pendingForFonts == transientCallbackCount) {
      handleBeginFrame(null);
      handleDrawFrame();
    }
    super.postTest();
  }
}
