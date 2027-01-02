/// Printing a PDF from a web page, through the browser's own print dialog.
///
/// Written here instead of left to `package:printing`, whose web path never
/// gives back the object URL it creates, so that every print kept a whole PDF
/// in memory until the tab closed (#137). That path also downloads pdf.js from
/// a CDN before the first print, which printing does not need.
library;

import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

/// The one printer of a page: what the last print still holds belongs to it.
final BrowserPrint _browser = BrowserPrint();

/// Opens the browser's print dialog for [pdfBytes].
Future<bool> printInBrowser(Uint8List pdfBytes) => _browser.print(pdfBytes);

/// Prints PDFs one at a time from a hidden frame, and gives back the frame and
/// the object URL of each.
///
/// **When a document is released.** The browser does not say when its dialog is
/// done with the frame. When opening the dialog blocks the page until it closes,
/// the document is released right then. When it returns at once, the dialog may
/// still be reading the frame, so the document stays until the next print: at
/// most one is ever held.
class BrowserPrint {
  /// Creates a printer. The parameters replace what a test browser cannot do:
  /// [openDialog] shows the dialog for a loaded frame, [openDocument] opens an
  /// object URL in a new tab, and [printsFrames] says whether this browser
  /// prints a PDF from a frame.
  BrowserPrint({
    void Function(web.HTMLIFrameElement frame)? openDialog,
    void Function(String url)? openDocument,
    bool? printsFrames,
  })  : _openDialog = openDialog ?? _printFrame,
        _openDocument = openDocument ?? _openInNewTab,
        _printsFrames = printsFrames ?? _desktopBrowser();

  final void Function(web.HTMLIFrameElement frame) _openDialog;
  final void Function(String url) _openDocument;
  final bool _printsFrames;

  /// Gives back what the last print holds; null when it holds nothing.
  void Function()? _release;

  /// Releases the document of the last print, if it is still held.
  void release() {
    _release?.call();
    _release = null;
  }

  /// Shows the print dialog for [pdfBytes]. Completes with false only when
  /// another print replaced this one before its dialog opened.
  Future<bool> print(Uint8List pdfBytes) {
    release();
    final String url = web.URL.createObjectURL(web.Blob(
      <JSAny>[pdfBytes.toJS].toJS,
      web.BlobPropertyBag(type: 'application/pdf'),
    ));
    if (!_printsFrames) {
      _release = () => web.URL.revokeObjectURL(url);
      _openDocument(url);
      return Future<bool>.value(true);
    }

    final Completer<bool> result = Completer<bool>();
    final web.HTMLIFrameElement frame = web.HTMLIFrameElement();
    _release = () {
      frame.remove();
      web.URL.revokeObjectURL(url);
      if (!result.isCompleted) result.complete(false);
    };

    void open() {
      if (result.isCompleted) return;
      final Stopwatch dialog = Stopwatch()..start();
      try {
        _openDialog(frame);
      } catch (_) {
        // The browser refuses to print the frame: hand the user the document.
        frame.remove();
        _openDocument(url);
        result.complete(true);
        return;
      }
      result.complete(true);
      // Nobody opens and closes a dialog in under a second: a call that took
      // longer blocked until it was closed.
      if (dialog.elapsedMilliseconds > 1000) release();
    }

    frame
      ..style.cssText = _hidden
      ..src = url
      ..addEventListener(
          'load',
          (web.Event _) {
            // Safari reports the load before its PDF view can print.
            Timer(Duration(milliseconds: _isSafari ? 500 : 0), open);
          }.toJS,
          web.AddEventListenerOptions(once: true));
    web.document.body!.append(frame);
    return result.future;
  }
}

final String _userAgent = web.window.navigator.userAgent;

// Chrome's user agent names Safari too; Safari's does not name Chrome.
final bool _isSafari =
    _userAgent.contains('Safari') && !_userAgent.contains('Chrome');

/// Whether this is a browser that prints a PDF from a frame: Chrome, Safari or
/// Firefox, not on a phone.
bool _desktopBrowser() =>
    !_userAgent.contains('Mobile') &&
    (_userAgent.contains('Chrome') ||
        _userAgent.contains('Firefox') ||
        _isSafari);

/// Firefox prints only a frame that is on the page and tall enough to show more
/// than the PDF view's toolbar, so there it is transparent instead of hidden.
final String _hidden = _userAgent.contains('Firefox')
    ? 'width: 1px; height: 100px; position: fixed; left: 0; top: 0; '
        'opacity: 0; border-width: 0; margin: 0; padding: 0'
    : 'visibility: hidden; height: 0; width: 0; position: absolute;';

void _printFrame(web.HTMLIFrameElement frame) {
  frame.focus();
  frame.contentWindow!.print();
}

void _openInNewTab(String url) {
  final web.HTMLAnchorElement link = web.HTMLAnchorElement()
    ..href = url
    ..target = '_blank';
  web.document.body!.append(link);
  link
    ..click()
    ..remove();
}
