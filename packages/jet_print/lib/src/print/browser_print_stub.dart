/// The part of `browser_print_web.dart` that `jet_report_printer.dart` calls,
/// for every platform that is not the web.
library;

import 'dart:typed_data';

/// Never called off the web: the caller asks `kIsWeb` first.
Future<bool> printInBrowser(Uint8List pdfBytes) =>
    throw UnsupportedError('printInBrowser runs in a browser only');
