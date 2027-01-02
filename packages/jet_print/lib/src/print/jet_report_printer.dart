// lib/src/print/jet_report_printer.dart
/// The print seam: the ONLY library code touching a platform
/// channel, isolated here behind the swappable [PrintDialogPresenter]
/// abstraction so the rendering core stays platform-agnostic and printing is
/// testable without channels. Nothing in the library may import this seam —
/// it is outermost; the architecture test pins both rules.
library;

import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';

import '../domain/page_format.dart';
import '../rendering/engine/rendered_report.dart';
import '../rendering/export/jet_report_exporter.dart';
import '../rendering/export/print_adjustment.dart';
import 'browser_print_stub.dart'
    if (dart.library.js_interop) 'browser_print_web.dart';

/// Presents the system print dialog for [pdfBytes] — the swappable print
/// seam.
///
/// [jobName] is the title the OS shows for the job; [pageWidthPt] and
/// [pageHeightPt] are the document's true page size in PostScript points.
/// Returns `true` when the job was handed to the OS and `false` when the
/// user cancelled the dialog. Implementations should throw
/// [PrintUnavailableException] where printing is unsupported.
typedef PrintDialogPresenter = Future<bool> Function(
  Uint8List pdfBytes, {
  required String jobName,
  required double pageWidthPt,
  required double pageHeightPt,
});

/// Printing is not available on this platform.
///
/// Specific and identifiable — never a crash, never a silent no-op. User
/// cancellation is NOT this exception; it is a `false` return from
/// [JetReportPrinter.printReport].
class PrintUnavailableException implements Exception {
  /// Creates the exception with a [message] naming the platform/cause.
  const PrintUnavailableException(this.message);

  /// What is unavailable and why/where.
  final String message;

  @override
  String toString() => 'PrintUnavailableException: $message';
}

/// Prints a rendered report via the operating system's print dialog — the
/// one sanctioned exception to the library's headlessness.
///
/// The job content is exactly the deterministic PDF [JetReportExporter.toPdf]
/// exports: the document is the artifact, so what prints matches the preview
/// page-for-page, whatever paper the user picks in the dialog.
class JetReportPrinter {
  /// Creates a printer. [presenter] substitutes the system print dialog —
  /// inject a fake in tests (no platform channels) or a host implementation;
  /// null means the system's own print dialog.
  const JetReportPrinter({PrintDialogPresenter? presenter})
      : _presenter = presenter;

  final PrintDialogPresenter? _presenter;

  /// Exports [report] to PDF and presents the system print dialog at the
  /// template's true page size.
  ///
  /// [jobName] defaults to the non-empty [RenderedReport.title], then
  /// `'Report'`. [adjustment] corrects for how the chosen printer feeds its
  /// paper, as in [JetReportExporter.toPdf]. Returns `true` when the job was handed to the OS and
  /// `false` when the user cancelled (not an error). Throws
  /// [PrintUnavailableException] where the platform cannot print.
  Future<bool> printReport(
    RenderedReport report, {
    String? jobName,
    PrintAdjustment adjustment = PrintAdjustment.none,
  }) async {
    final Uint8List pdfBytes =
        await const JetReportExporter().toPdf(report, adjustment: adjustment);
    final PageFormat page = frameOf(report.pageAt(0)).page;
    final String name =
        jobName ?? (report.title.isNotEmpty ? report.title : 'Report');
    final PrintDialogPresenter present = _presenter ?? _systemPrintDialog;
    return present(
      pdfBytes,
      jobName: name,
      pageWidthPt: page.width,
      pageHeightPt: page.height,
    );
  }
}

/// The default presenter: `package:printing`'s system dialog, or on the web the
/// browser's own.
///
/// `Printing.info()` never throws — unsupported platforms report
/// `canPrint: false`, which becomes a clean [PrintUnavailableException].
/// `onLayout` returns the same deterministic bytes whatever
/// paper the user picks: reflowing to the dialog's paper would break WYSIWYG.
///
/// On web, `browser_print_web.dart` opens the browser's print dialog for the
/// PDF, without `printing`. A cancelled dialog is not reported there, so the
/// result is `true` once the dialog opened, and `false` only when another print
/// replaced this one before that.
///
/// On **iOS/Android**, `Printing.layoutPdf` presents the native print/share
/// sheet for the deterministic [JetReportExporter.toPdf] bytes; there is no
/// desktop print dialog, and a user dismissal may report as success (the
/// `true`/`false` "handed off / cancelled" contract is best-effort on
/// mobile, as on web). `PrintUnavailableException` still covers genuinely
/// unsupported environments.
Future<bool> _systemPrintDialog(
  Uint8List pdfBytes, {
  required String jobName,
  required double pageWidthPt,
  required double pageHeightPt,
}) async {
  if (kIsWeb) return printInBrowser(pdfBytes);
  final PrintingInfo info = await Printing.info();
  if (!info.canPrint) {
    throw const PrintUnavailableException(
        'printing is not available on this platform '
        '(the printing plugin reports canPrint: false)');
  }
  return Printing.layoutPdf(
    onLayout: (_) async => pdfBytes,
    name: jobName,
    format: PdfPageFormat(pageWidthPt, pageHeightPt),
    // NEVER dynamic: the plugin's macOS dynamic mode blocks the main thread
    // on a semaphore inside the print operation while waiting for a Dart
    // reply that can only be delivered on that same thread — the app
    // freezes before the dialog opens. We have nothing to re-layout anyway:
    // the exported bytes ARE the artifact whatever paper the dialog picks;
    // pinned by default_presenter_channel_test.dart.
    dynamicLayout: false,
  );
}
