// lib/src/rendering/export/jet_report_exporter.dart
/// The export facade: turns the [RenderedReport] the preview
/// displays into shareable artifacts. Headless — bytes in, bytes out; the
/// host owns persistence.
library;

import 'dart:typed_data';

import '../engine/rendered_report.dart';
import '../paint/page_rasterizer.dart';
import '../paint/report_painter.dart';
import 'pdf_painter.dart';
import 'print_adjustment.dart';

/// Turns a rendered report into shareable artifacts — the export-side
/// counterpart of `JetReportPreview`.
///
/// Stateless and `const`-constructible. Every method consumes the same
/// [RenderedReport] the preview shows: no re-fill, no re-layout, no second
/// render pass. Content problems (unresolved images, failed expressions,
/// empty datasets) never throw — they are already materialized in the frames
/// as the preview's fallback primitives, so the artifact matches the preview;
/// only invalid requests throw.
class JetReportExporter {
  /// Creates the stateless exporter.
  const JetReportExporter();

  /// Exports the complete report as a PDF document, pages in order.
  ///
  /// The returned bytes are an in-memory PDF with one page per
  /// [RenderedReport.pageCount] at the template's true physical size in
  /// PostScript points, real selectable/searchable text placed at
  /// the pre-measured baselines, and the measuring fonts embedded.
  /// All pages are materialized via [RenderedReport.pageAt] regardless
  /// of what the preview has lazily viewed.
  ///
  /// Elements that are not `ReportElement.printable` are left out.
  ///
  /// [adjustment] moves and scales the content of every page for one printer;
  /// the pages keep their size. Throws an [ArgumentError] when its scale is not
  /// above zero or one of its values is not finite.
  ///
  /// Identical rendered inputs produce byte-identical output: the
  /// export path reads no clock, randomness, or ambient locale.
  Future<Uint8List> toPdf(
    RenderedReport report, {
    PrintAdjustment adjustment = PrintAdjustment.none,
  }) async {
    if (!(adjustment.scale > 0) ||
        !adjustment.scale.isFinite ||
        !adjustment.dx.isFinite ||
        !adjustment.dy.isFinite) {
      throw ArgumentError.value(adjustment, 'adjustment',
          'the scale must be above zero and every value finite');
    }
    // The registry the engine measured with, carried on the report (022) —
    // including any host fonts — so measure/draw/embed all share one byte
    // source and the PDF matches the preview exactly.
    final PdfPainter painter =
        PdfPainter(fontsOf(report), adjustment: adjustment);
    for (int i = 0; i < report.pageCount; i++) {
      await paintFrame(frameOf(report.pageAt(i)).printed, painter);
    }
    return painter.save();
  }

  /// Exports one page as a PNG image at [scale].
  ///
  /// The page is rasterized through the preview's own paint path (the same
  /// `CanvasPainter` the on-screen preview uses), so the pixels match the
  /// preview of that page by construction, except that elements that are not
  /// `ReportElement.printable` are left out. Output dimensions are
  /// exactly `round(page.width x scale)` by `round(page.height x scale)`
  /// pixels. For all pages, iterate `0.pageCount-1` in order.
  ///
  /// Throws a [RangeError] when [pageIndex] is outside `[0, pageCount)` —
  /// the same structured error [RenderedReport.pageAt] uses — and an
  /// [ArgumentError] when [scale] is not strictly positive. Content problems
  /// never throw (the frame already carries the preview's fallbacks).
  Future<Uint8List> pageToPng(
    RenderedReport report,
    int pageIndex, {
    double scale = 1.0,
  }) async {
    if (pageIndex < 0 || pageIndex >= report.pageCount) {
      throw RangeError.range(pageIndex, 0, report.pageCount - 1, 'pageIndex');
    }
    if (scale <= 0) {
      throw ArgumentError.value(scale, 'scale', 'must be strictly positive');
    }
    return const PageRasterizer().rasterize(
        frameOf(report.pageAt(pageIndex)).printed, fontsOf(report),
        scale: scale);
  }
}
