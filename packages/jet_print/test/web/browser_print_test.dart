// The default print dialog on the web (#137): every print puts the PDF behind a
// browser object URL, and each one must be given back.
//
// Runs in the browser, against the browser's real `URL` functions, wrapped here
// only to keep a list of the URLs that are still held. The dialog itself is
// replaced: a test browser shows none.
@TestOn('browser')
library;

import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:jet_print/jet_print.dart';
import 'package:jet_print/src/print/browser_print_web.dart';
import 'package:web/web.dart' as web;

@JS('eval')
external JSAny? _eval(JSString source);

int _held() => (globalContext['__jetHeldUrls']! as JSObject)
    .getProperty<JSNumber>('size'.toJS)
    .toDartInt;

int _frames() => web.document.querySelectorAll('iframe[src^="blob:"]').length;

final Uint8List _pdf = Uint8List.fromList('%PDF-1.4\n%%EOF'.codeUnits);

void main() {
  setUpAll(() => _eval('''
    (function () {
      window.__jetHeldUrls = new Set();
      var create = URL.createObjectURL.bind(URL);
      var revoke = URL.revokeObjectURL.bind(URL);
      URL.createObjectURL = function (blob) {
        var url = create(blob);
        window.__jetHeldUrls.add(url);
        return url;
      };
      URL.revokeObjectURL = function (url) {
        window.__jetHeldUrls.delete(url);
        revoke(url);
      };
    })();'''
      .toJS));

  // Every test starts and ends with nothing held, whatever a suite before it in
  // the same page left behind.
  late int urlsBefore;
  late int framesBefore;
  setUp(() {
    urlsBefore = _held();
    framesBefore = _frames();
  });
  int urls() => _held() - urlsBefore;
  int frames() => _frames() - framesBefore;

  test('printReport needs no presenter and no plugin, and holds one document',
      () async {
    final RenderedReport report = const JetReportEngine().renderDefinition(
      const ReportDefinition(
        name: 'Web print',
        page: PageFormat.a4Portrait,
        body: ReportBody(root: DetailScope(id: 'root')),
      ),
      JetInMemoryDataSource(const <Map<String, Object?>>[]),
    );
    for (int i = 0; i < 3; i++) {
      expect(await const JetReportPrinter().printReport(report), isTrue);
    }
    expect(urls(), lessThanOrEqualTo(1));
  });

  test('the document is in a hidden frame when the dialog opens', () async {
    String? src;
    final BrowserPrint printer =
        BrowserPrint(openDialog: (web.HTMLIFrameElement f) => src = f.src);
    addTearDown(printer.release);
    expect(await printer.print(_pdf), isTrue);
    expect(src, startsWith('blob:'));
    expect(urls(), 1, reason: 'the dialog may still be reading the document');
  });

  test('printing again releases the document before', () async {
    final BrowserPrint printer = BrowserPrint(openDialog: (_) {});
    addTearDown(printer.release);
    for (int i = 0; i < 5; i++) {
      await printer.print(_pdf);
    }
    expect(urls(), 1);
    expect(frames(), 1);
  });

  test('a dialog that blocked until it closed releases at once', () async {
    final BrowserPrint printer = BrowserPrint(openDialog: (_) {
      final Stopwatch open = Stopwatch()..start();
      while (open.elapsedMilliseconds < 1100) {}
    });
    await printer.print(_pdf);
    expect(urls(), 0);
    expect(frames(), 0);
  });

  test('a print that replaces one still loading completes it as not printed',
      () async {
    final BrowserPrint printer = BrowserPrint(openDialog: (_) {});
    addTearDown(printer.release);
    final Future<bool> first = printer.print(_pdf);
    final Future<bool> second = printer.print(_pdf);
    expect(await first, isFalse);
    expect(await second, isTrue);
    expect(urls(), 1);
  });

  test('a frame the browser will not print opens the document instead',
      () async {
    final List<String> opened = <String>[];
    final BrowserPrint printer = BrowserPrint(
      openDialog: (_) => throw StateError('blocked'),
      openDocument: opened.add,
    );
    addTearDown(printer.release);
    expect(await printer.print(_pdf), isTrue);
    expect(opened.single, startsWith('blob:'));
    expect(urls(), 1, reason: 'the new tab is still reading it');
    expect(frames(), 0);
  });

  test('a browser without a PDF frame gets the document in a tab', () async {
    final List<String> opened = <String>[];
    final BrowserPrint printer =
        BrowserPrint(printsFrames: false, openDocument: opened.add);
    addTearDown(printer.release);
    await printer.print(_pdf);
    await printer.print(_pdf);
    expect(opened, hasLength(2));
    expect(urls(), 1);
    expect(frames(), 0);
  });
}
