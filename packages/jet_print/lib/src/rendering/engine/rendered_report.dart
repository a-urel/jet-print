/// The render output IR: a lazily-paginated [RenderedReport] of
/// [RenderedPage]s over the existing backend-agnostic `PageFrame` primitives,
/// plus the merged render diagnostics. The input to the on-screen preview and,
/// later, to an export backend — no rework needed there.
library;

import '../fill/report_diagnostics.dart';
import '../frame/page_frame.dart';
import '../text/font_registry.dart';

/// One paginated unit of a [RenderedReport], at the zero-based page [index].
///
/// A thin wrapper over the shared `PageFrame` — the identical frame type the
/// designer paints, so previewing a page is WYSIWYG by construction and an
/// export backend can consume it unchanged. Only the engine builds one.
class RenderedPage {
  const RenderedPage._(this.index, this._frame);

  /// The zero-based page index within the report.
  final int index;

  /// The page's display list: positioned, backend-agnostic primitives
  /// (including repeated page chrome with resolved `PAGE_NUMBER`/`PAGE_COUNT`).
  /// Private, and read through [frameOf], which the barrel does not export:
  /// the frame IR is internal, so a public field of it would publish every
  /// primitive at 1.0 (#105).
  final PageFrame _frame;
}

/// The result of `JetReportEngine.renderDefinition`: an exact [pageCount],
/// lazily-built pages via [pageAt], and the merged render [diagnostics].
///
/// Pages are built **on demand** and cached: requesting the first
/// page never constructs frames for the others, and re-requesting a page
/// returns the identical cached instance (determinism). [pageCount]
/// is exact up front — it is resolved by a cheap boundary-only pagination
/// pass that finds page breaks without building paint primitives.
class RenderedReport {
  /// Creates a rendered report over [pageCount] pages whose frames are
  /// produced on demand by [buildFrame], surfacing the diagnostics of
  /// [diagnosticsSources] merged in order. [title] carries the source
  /// template's name (for display, e.g. the preview toolbar); it defaults to
  /// empty.
  ///
  /// A report constructed here paints with the bundled default font only;
  /// `JetReportEngine.renderDefinition` attaches the registry it measured with
  /// instead.
  RenderedReport({
    required int pageCount,
    required PageFrame Function(int index) buildFrame,
    required List<ReportDiagnostics> diagnosticsSources,
    String title = '',
  }) : this._(
          pageCount: pageCount,
          buildFrame: buildFrame,
          diagnosticsSources: diagnosticsSources,
          title: title,
          fonts: FontRegistry()..registerDefault(),
        );

  RenderedReport._({
    required this.pageCount,
    required PageFrame Function(int index) buildFrame,
    required List<ReportDiagnostics> diagnosticsSources,
    required this.title,
    required FontRegistry fonts,
    List<ReportDiagnostics> copyDiagnosticsSources =
        const <ReportDiagnostics>[],
  })  : _buildFrame = buildFrame,
        _sources = List<ReportDiagnostics>.unmodifiable(diagnosticsSources),
        _copySources =
            List<ReportDiagnostics>.unmodifiable(copyDiagnosticsSources),
        _fonts = fonts;

  /// The total number of pages, exact from the moment of rendering.
  final int pageCount;

  /// The rendered template's name, for display (may be empty).
  final String title;

  /// The font registry this report was measured with (022). Private, and read
  /// through [fontsOf], which the barrel does not export: [FontRegistry] is
  /// internal, so a public field of it would publish its members (#102).
  final FontRegistry _fonts;

  final PageFrame Function(int index) _buildFrame;
  final List<ReportDiagnostics> _sources;
  final List<ReportDiagnostics> _copySources;
  final Map<int, RenderedPage> _cache = <int, RenderedPage>{};

  /// The non-fatal issues collected while rendering, merged across the fill
  /// and layout passes in pass order.
  ///
  /// Rendering never throws on malformed data — an unknown field, a missing
  /// parameter, an unresolvable image, or an empty dataset each best-effort
  /// renders and records a [Diagnostic] here instead. One that several copies
  /// (`RenderOptions.copies`) share is listed once.
  ReportDiagnostics get diagnostics {
    final ReportDiagnostics merged = ReportDiagnostics();
    for (final ReportDiagnostics source in _sources) {
      for (final Diagnostic entry in source.entries) {
        merged.add(entry);
      }
    }
    if (_copySources.isEmpty) return merged;
    final Set<Diagnostic> seen = merged.entries.toSet();
    for (final ReportDiagnostics source in _copySources) {
      for (final Diagnostic entry in source.entries) {
        if (seen.add(entry)) merged.add(entry);
      }
    }
    return merged;
  }

  /// The page at [index] (in `[0, pageCount)`), building its frame on first
  /// access and returning the identical cached page thereafter.
  RenderedPage pageAt(int index) {
    if (index < 0 || index >= pageCount) {
      throw RangeError.range(index, 0, pageCount - 1, 'index');
    }
    return _cache.putIfAbsent(
      index,
      () => RenderedPage._(index, _buildFrame(index)),
    );
  }
}

/// Creates a [RenderedReport] carrying the [fonts] its layout was measured with
/// (022) — INTERNAL, not exported from `jet_print.dart`.
///
/// `JetReportEngine.renderDefinition` builds one registry (the bundled
/// defaults plus any `RenderOptions.fonts`) and attaches it here, so the
/// preview, the PDF/PNG exporter and the printer paint and embed from the
/// **same** bytes layout was measured with, instead of building a parallel
/// default-only registry.
///
/// [copyDiagnosticsSources] are those of the second and later copies of a render
/// with `RenderOptions.copies`; what they repeat is not listed again.
RenderedReport renderedReportWithFonts({
  required int pageCount,
  required PageFrame Function(int index) buildFrame,
  required List<ReportDiagnostics> diagnosticsSources,
  required FontRegistry fonts,
  String title = '',
  List<ReportDiagnostics> copyDiagnosticsSources = const <ReportDiagnostics>[],
}) =>
    RenderedReport._(
      pageCount: pageCount,
      buildFrame: buildFrame,
      diagnosticsSources: diagnosticsSources,
      title: title,
      fonts: fonts,
      copyDiagnosticsSources: copyDiagnosticsSources,
    );

/// The font registry [report] was measured with — INTERNAL, not exported from
/// `jet_print.dart`. A report built with the public constructor carries a
/// bundled-default-only registry.
FontRegistry fontsOf(RenderedReport report) => report._fonts;

/// The display list of [page] — INTERNAL, not exported from `jet_print.dart`.
/// The preview, the exporters and the printer paint from it (#105).
PageFrame frameOf(RenderedPage page) => page._frame;
