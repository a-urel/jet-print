/// The Layout engine: places a resolved [FilledReport] band
/// stream onto pages with repeating page chrome, producing one [PageFrame] per
/// page. Geometry plus page-scoped chrome substitution (008c — `PAGE_NUMBER`/
/// `PAGE_COUNT`/params); no image byte-resolution. INTERNAL; the public surface
/// is the 011 JetReportEngine.
///
/// 011 adds the **lazy page-production seam**:
/// [ReportLayouter.layoutLazyDefinition] runs the measurement + pagination
/// logic as a cheap boundary-only pass (page breaks + page count, **no** paint
/// primitives), and the returned [LazyLayout] constructs each page's frame on
/// demand. The eager [ReportLayouter.layoutDefinition] is a thin wrapper over
/// the seam, so the two paths are the same code and stay byte-identical.
library;

import '../../domain/band.dart';
import '../../domain/bool_property.dart';
import '../../domain/column_bands.dart';
import '../../domain/column_layout.dart';
import '../../domain/detail_scope.dart';
import '../../domain/elements/image_element.dart';
import '../../domain/elements/image_source.dart';
import '../../domain/elements/text_element.dart';
import '../../domain/geometry.dart';
import '../../domain/group_level.dart';
import '../../domain/page_format.dart';
import '../../domain/report_band.dart';
import '../../domain/report_definition.dart';
import '../../domain/report_element.dart';
import '../../domain/report_parameter.dart';
import '../../domain/watermark.dart';
import '../../domain/watermark_expression.dart';
import '../../expression/aggregate/aggregate_functions.dart';
import '../../expression/aggregate/aggregate_synthesizer.dart';
import '../../expression/aggregate/variable_accumulator.dart';
import '../../expression/expression.dart';
import '../../expression/expression_exception.dart';
import '../../expression/format/apply_jet_format.dart';
import '../../expression/function_registry.dart';
import '../../expression/functions/built_in_functions.dart';
import '../../expression/value.dart';
import '../elements/built_in_element_renderers.dart';
import '../elements/element_renderer_registry.dart';
import '../elements/element_type_registry.dart';
import '../elements/render_context.dart';
import '../engine/element_print_callback.dart';
import '../fill/filled_report.dart';
import '../fill/page_totals.dart';
import '../fill/page_variables.dart';
import '../fill/report_diagnostics.dart';
import '../fill/visibility.dart';
import '../frame/frame_builder.dart';
import '../frame/page_frame.dart';
import '../frame/primitive.dart';
import '../text/font_registry.dart';
import '../text/metrics_text_measurer.dart';
import '../text/text_measurer.dart';
import '../watermark_primitive.dart';
import 'band_measurer.dart';
import 'page_eval_context.dart';

/// One open group instance during pagination: its [name], nesting [level]
/// (outermost = 0), the [headers] measured at its open (for reprint), its
/// [reprint] flag (008b), and, for a nested list's group, the index just past
/// its last band. A root group has no [end]: the bands that follow close it.
typedef _OpenGroup = ({
  String name,
  int level,
  List<MeasuredBand> headers,
  bool reprint,
  int? end,
});

/// The tallest page, in points, a [PageFormat.continuous] report should
/// produce. PDF readers commonly refuse a page side past 14,400 units — the
/// implementation limit ISO 32000-1 (Annex C) records for Acrobat — so a taller
/// roll page renders, but with a warning.
const double _kMaxContinuousPageExtent = 14400;

/// How far, in points, the bands of a `keepTogether` group may add up past the
/// space they fill and still count as fitting it. Fractional heights that fill
/// a page exactly on paper can miss it by a rounding error; no reader can see a
/// millionth of a point.
const double _kKeepTogetherTolerance = 1e-6;

/// A [PageFormat.continuous] page as the boundary pass fitted it: the [page]
/// grown to its content and the [bodyBottom] its footer hangs from.
typedef _FittedPage = ({PageFormat page, double bodyBottom});

/// One open group span during the extent pre-pass: its [name], nesting [level]
/// (outermost = 0), and the stream index [openIndex] of its opening header
/// (008b §6.1).
typedef _Span = ({String name, int level, int openIndex});

/// One body-band placement decided by the boundary pass: the measured [band] at
/// page-absolute (`[x]`, `[y]`). Frame construction replays these on demand.
typedef _PlacedBand = ({MeasuredBand band, double x, double y});

/// One band of page furniture and the left edge of each place it prints at: one
/// for most, one per column for a column header or footer (decision 0014).
typedef _Furniture = ({Band band, List<double> lefts});

/// The result of a layout: the paginated [pages] and collected [diagnostics].
class LayoutResult {
  /// Creates a layout result.
  const LayoutResult({required this.pages, required this.diagnostics});

  /// One frame per page, in order.
  final List<PageFrame> pages;

  /// The non-fatal issues collected during the pass.
  final ReportDiagnostics diagnostics;
}

/// The lazy page-production seam (011): page boundaries and
/// [pageCount] are already resolved (boundary-only pass, no paint
/// primitives); [buildPage] constructs one page's [PageFrame] on demand by
/// replaying that page's recorded placements through the unchanged renderer
/// `emit` path and substituting its page chrome.
///
/// INTERNAL — consumers reach this via `JetReportEngine.renderDefinition`,
/// whose `RenderedReport` adds per-page caching on top.
class LazyLayout {
  LazyLayout._({
    required PageFormat page,
    required List<List<_PlacedBand>> plans,
    required this.diagnostics,
    required ElementRendererRegistry renderers,
    required RenderContext ctx,
    required JetFunctionRegistry functions,
    required List<_Furniture> headers,
    required List<_Furniture> footers,
    required _Furniture? background,
    required Map<String, Expression> chromeExprs,
    required Set<String> chromeParseFailed,
    required Set<String> chromeFlagged,
    required Map<String, JetValue> params,
    required List<Map<String, JetValue>> pageVariables,
    required double top,
    required double bodyBottom,
    required Map<String, String> groupNames,
    required TextMeasurer measurer,
    List<_FittedPage>? fitted,
    JetElementPrintCallback? onElementPrint,
    Watermark? watermark,
  })  : _page = page,
        _plans = plans,
        _renderers = renderers,
        _ctx = ctx,
        _functions = functions,
        _headers = headers,
        _footers = footers,
        _background = background,
        _chromeExprs = chromeExprs,
        _chromeParseFailed = chromeParseFailed,
        _chromeFlagged = chromeFlagged,
        _params = params,
        _pageVariables = pageVariables,
        _top = top,
        _bodyBottom = bodyBottom,
        _groupNames = groupNames,
        _measurer = measurer,
        _fitted = fitted,
        _onElementPrint = onElementPrint,
        _watermark = watermark;

  final PageFormat _page;
  final List<List<_PlacedBand>> _plans;
  final ElementRendererRegistry _renderers;
  final RenderContext _ctx;
  final JetFunctionRegistry _functions;

  /// The bands above the body, top down: page header, then column header.
  final List<_Furniture> _headers;

  /// The bands below the body, top down: column footer, then page footer.
  final List<_Furniture> _footers;
  final _Furniture? _background;
  final Map<String, Expression> _chromeExprs;
  final Set<String> _chromeParseFailed;
  final Set<String> _chromeFlagged;
  final Map<String, JetValue> _params;

  /// Per page, its place in its section and its totals (decision 0011).
  /// Settled by the boundary pass, so that any page can be built alone. Every
  /// page has the same names.
  final List<Map<String, JetValue>> _pageVariables;
  final double _top;
  final double _bodyBottom;
  final TextMeasurer _measurer;

  /// Per page, the page and footer anchor a continuous report was fitted to;
  /// null for a sheet, whose every page is [_page] with [_bodyBottom].
  final List<_FittedPage>? _fitted;

  /// Each group's display name by id. A band carries its group's id, the key;
  /// the print callback is handed the name a host sees (#100).
  final Map<String, String> _groupNames;
  final JetElementPrintCallback? _onElementPrint;
  final Watermark? _watermark;

  /// The watermark primitive per page height. It is centred on the page, so a
  /// sheet report builds it once; a continuous one once per distinct height.
  final Map<double, FramePrimitive?> _watermarkByHeight =
      <double, FramePrimitive?>{};

  /// Chrome expressions already diagnosed at runtime, deduped across every
  /// page build regardless of build order.
  final Set<String> _runtimeDiagnosed = <String>{};

  /// The non-fatal issues collected so far: the boundary pass's diagnostics,
  /// plus any chrome runtime-evaluation errors appended as pages build.
  final ReportDiagnostics diagnostics;

  /// The total page count, exact from the boundary-only pass.
  int get pageCount => _plans.length;

  /// Translates band-local boxes to the page and emits each element's
  /// primitives — the unchanged 008a placement path, replayed on demand.
  void _place(
    List<({ReportElement element, JetRect bounds})> boxes,
    double leftX,
    double topY,
    FrameBuilder fb, {
    required int pageNumber,
    required BandType bandType,
    required String? bandName,
    required Map<String, JetValue> fields,
    required Map<String, JetValue> variables,
  }) {
    final JetElementPrintCallback? cb = _onElementPrint;
    final ElementPrintContext? ctx = cb == null
        ? null
        : ElementPrintContext(
            pageNumber: pageNumber,
            pageCount: pageCount,
            bandType: bandType,
            bandName: bandName,
            fields: fields,
            variables: variables,
          );
    for (final ({ReportElement element, JetRect bounds}) e in boxes) {
      ReportElement el = e.element;
      if (cb != null) {
        ReportElement? out;
        try {
          out = cb(el, ctx!);
        } catch (err) {
          diagnostics.warning('onElementPrint threw for "${el.id}": $err',
              elementId: el.id);
          out = el; // fail-safe to original
        }
        if (out == null) continue; // suppress
        if (out.runtimeType != el.runtimeType) {
          diagnostics.warning(
              'onElementPrint returned ${out.runtimeType} for "${el.id}" '
              '(expected ${el.runtimeType}); ignoring',
              elementId: el.id);
          out = el; // same-type guard
        }
        el = out;
      }
      fb.printable = el.printable;
      _renderers.rendererFor(el).emit(
            el,
            _ctx,
            JetRect(
              x: leftX + el.bounds.x,
              y: topY + el.bounds.y,
              width: el.bounds.width,
              height: e.bounds.height,
            ),
            fb,
          );
    }
    fb.printable = true;
  }

  /// Per-page chrome substitution (008c). Render follows null-propagation:
  /// a bare unavailable ref is JetNull -> blank; consumed by an operator/
  /// function it poisons to JetError -> '!ERR' (jetStringify of JetError).
  ReportElement _substitute(ReportElement el, int pageNumber) {
    if (el is! TextElement || el.expression == null) return el;
    if (_chromeParseFailed.contains(el.id)) return _resolvedText(el, '!ERR');
    final Expression? expr = _chromeExprs[el.id];
    if (expr == null) {
      // Unreachable: the pre-pass files every chrome text expression under
      // chromeExprs or chromeParseFailed. Surface a pre/post-pass drift loudly
      // (visible '!ERR' + diagnostic) instead of silently rendering authored
      // text.
      diagnostics.error(
          'internal: no compiled chrome expression for "${el.id}"',
          elementId: el.id);
      return _resolvedText(el, '!ERR');
    }
    final JetValue value = expr.evaluate(PageEvalContext(
      pageNumber: pageNumber,
      pageCount: pageCount,
      params: _params,
      functions: _functions,
      pageVariables: _pageVariables[pageNumber - 1],
    ));
    if (value is JetError && !_chromeFlagged.contains(el.id)) {
      if (_runtimeDiagnosed.add('${el.id} ${value.message}')) {
        diagnostics.error(
            'chrome text on "${el.id}" failed to evaluate: ${value.message}',
            elementId: el.id);
      }
    }
    // Apply the display format exactly as a body text does: a pattern that
    // does not fit the value's type, or is malformed, leaves it unchanged.
    final String? format = el.format;
    final JetValue formatted = (format != null && format.isNotEmpty)
        ? applyJetFormat(value, format)
        : value;
    return _resolvedText(el, jetStringify(formatted));
  }

  /// [el] carrying its final [text]: the expression and format are spent, and
  /// every other field is kept by `copyWith`, so none is dropped.
  TextElement _resolvedText(TextElement el, String text) =>
      el.copyWith(text: text, expression: () => null, format: () => null);

  /// Whether a page-furniture band or element is shown on page [pageNumber].
  ///
  /// Evaluated per page against the page context, so `$V{PAGE_NUMBER}` and
  /// `$V{PAGE_COUNT}` are usable ("only on the first page"). Fail-safe like a
  /// body object: a broken expression keeps it visible, and its diagnostic is
  /// recorded once however many pages build.
  ///
  /// A page has no data row and only the page variables, so a field or any
  /// other variable would resolve to null and could turn into a clean `false`
  /// that hides the object without a word. Such a reference is diagnosed, as
  /// it is for chrome text, and the object stays visible.
  bool _furnitureVisible(BoolProperty visible, String id, int pageNumber) {
    if (visible == const BoolProperty()) return true; // fast path
    final String? unavailable = _pageUnavailableRefs(visible.expression);
    if (unavailable != null) {
      if (_runtimeDiagnosed.add('visible $id refs')) {
        diagnostics.warning(
            'visibility on "$id" references $unavailable, unavailable at page '
            'scope; shown',
            elementId: id);
      }
      return true;
    }
    final ReportDiagnostics found = ReportDiagnostics();
    final bool shown = resolveVisibility(
        visible,
        PageEvalContext(
          pageNumber: pageNumber,
          pageCount: pageCount,
          params: _params,
          functions: _functions,
          pageVariables: _pageVariables[pageNumber - 1],
        ),
        found,
        id: id);
    for (final Diagnostic d in found.entries) {
      if (_runtimeDiagnosed.add('visible $id ${d.message}')) diagnostics.add(d);
    }
    return shown;
  }

  /// The fields and non-page variables [source] references, described for a
  /// diagnostic, or null when it references neither (or does not parse — a
  /// parse failure is `resolveVisibility`'s to report).
  String? _pageUnavailableRefs(String? source) {
    if (source == null) return null;
    final ({
      Set<String> fields,
      Set<String> params,
      Set<String> variables
    }) refs;
    try {
      refs = Expression.parse(source).references;
    } on ExpressionException {
      return null;
    }
    final List<String> fields = refs.fields.toList()..sort();
    final List<String> vars = refs.variables
        .where((String v) =>
            !kPageScopedVariables.contains(v) &&
            !_pageVariables.first.containsKey(v))
        .toList()
      ..sort();
    if (fields.isEmpty && vars.isEmpty) return null;
    return <String>[
      if (fields.isNotEmpty) 'field(s) ${fields.join(', ')}',
      if (vars.isNotEmpty) 'non-page variable(s) ${vars.join(', ')}',
    ].join(' and ');
  }

  /// Places [furniture] with its top at [y] on page [pageNumber], unless it is
  /// hidden there.
  ///
  /// A hidden band still reserves its height, which is the caller's to add: the
  /// body's capacity was fixed by the boundary pass, before any page was known.
  void _placeFurniture(
      _Furniture furniture, double y, int pageNumber, FrameBuilder fb) {
    final Band band = furniture.band;
    if (!_furnitureVisible(band.visible, band.id, pageNumber)) return;
    final List<({ReportElement element, JetRect bounds})> boxes =
        <({ReportElement element, JetRect bounds})>[
      for (final ReportElement el in band.elements)
        if (_furnitureVisible(el.visible, el.id, pageNumber))
          (element: _substitute(el, pageNumber), bounds: el.bounds),
    ];
    for (final double x in furniture.lefts) {
      _place(boxes, x, y, fb,
          pageNumber: pageNumber,
          bandType: band.type,
          bandName: null,
          fields: const <String, JetValue>{},
          variables: const <String, JetValue>{});
    }
  }

  /// Builds page [index]'s frame: the background band and the watermark, the
  /// boundary pass's body placements in order, then the page and column
  /// header/footer chrome with this page's substitution (decision 0014).
  ///
  /// On page 0 only: if a title band is present, it is rendered at [_top]
  /// (above the page header), and the page-header chrome is shifted down by
  /// the title's height — matching JasperReports default ordering.  Body
  /// bands other than the title keep their boundary-pass y unchanged.
  PageFrame buildPage(int index) {
    if (index < 0 || index >= pageCount) {
      throw RangeError.range(index, 0, pageCount - 1, 'index');
    }
    final _FittedPage? fitted = _fitted?[index];
    final PageFormat page = fitted?.page ?? _page;
    final FrameBuilder fb = FrameBuilder(page);
    final int pageNumber = index + 1;

    // The bottom of the z-order is the background, then the watermark: a filled
    // background must not hide the mark.
    final _Furniture? background = _background;
    if (background != null) _placeFurniture(background, _top, pageNumber, fb);

    final Watermark? wmDef = _watermark;
    final FramePrimitive? wm = wmDef == null
        ? null
        : _watermarkByHeight.putIfAbsent(
            page.height, () => buildWatermarkPrimitive(wmDef, page, _measurer));
    if (wm != null) fb.add(wm);

    // On page 0, detect the title band so the page-header chrome can be
    // shifted below it.  titleShift is 0 on every other page (or when there
    // is no title), so the rest of the logic is byte-identical to before.
    double titleShift = 0;
    bool titleHandled = false;
    for (final _PlacedBand placed in _plans[index]) {
      if (!titleHandled &&
          index == 0 &&
          placed.band.source.type == BandType.title) {
        // Render the title at the very top of the page instead of at its
        // boundary-pass y (which sits below the page header).
        _place(placed.band.elements, placed.x, _top, fb,
            pageNumber: index + 1,
            bandType: placed.band.source.type,
            bandName: _groupNames[placed.band.source.group],
            fields: placed.band.source.fields,
            variables: placed.band.source.variables);
        titleShift = placed.band.height;
        titleHandled = true;
        continue;
      }
      _place(placed.band.elements, placed.x, placed.y, fb,
          pageNumber: index + 1,
          bandType: placed.band.source.type,
          bandName: _groupNames[placed.band.source.group],
          fields: placed.band.source.fields,
          variables: placed.band.source.variables);
    }
    double y = _top + titleShift;
    for (final _Furniture h in _headers) {
      _placeFurniture(h, y, pageNumber, fb);
      y += h.band.height;
    }
    y = fitted?.bodyBottom ?? _bodyBottom;
    for (final _Furniture f in _footers) {
      _placeFurniture(f, y, pageNumber, fb);
      y += f.band.height;
    }
    return fb.build();
  }
}

/// Lays a [FilledReport] out onto pages.
class ReportLayouter {
  /// Creates a layouter; [renderers], [measurer], and [functions] default to the
  /// built-ins.
  ReportLayouter({
    ElementRendererRegistry? renderers,
    TextMeasurer? measurer,
    JetFunctionRegistry? functions,
  })  : _renderers = renderers ?? _defaultRenderers(),
        _measurer =
            measurer ?? MetricsTextMeasurer(FontRegistry()..registerDefault()),
        _functions = functions ?? _defaultFunctions();

  final ElementRendererRegistry _renderers;
  final TextMeasurer _measurer;
  final JetFunctionRegistry _functions;

  // Built-ins flow through the canonical PAIRED registration path; the layouter's
  // dependency stays renderer-only (like ReportFiller's JetFunctionRegistry).
  static ElementRendererRegistry _defaultRenderers() {
    final ElementTypeRegistry reg = ElementTypeRegistry();
    registerBuiltInElementTypes(reg);
    return reg.renderers;
  }

  static JetFunctionRegistry _defaultFunctions() {
    final JetFunctionRegistry r = JetFunctionRegistry();
    registerBuiltInFunctions(r);
    return r;
  }

  /// Lays a reified [ReportDefinition] out eagerly: build-all over
  /// [layoutLazyDefinition], identical frames — only the driving loop differs
  /// (build-all here, on-demand there).
  LayoutResult layoutDefinition(ReportDefinition def, FilledReport filled,
      {JetElementPrintCallback? onElementPrint}) {
    final LazyLayout lazy =
        layoutLazyDefinition(def, filled, onElementPrint: onElementPrint);
    return LayoutResult(
      pages: <PageFrame>[
        for (int i = 0; i < lazy.pageCount; i++) lazy.buildPage(i),
      ],
      diagnostics: lazy.diagnostics,
    );
  }

  /// Runs the boundary-only pass over a reified [ReportDefinition]:
  /// page chrome comes from [ReportDefinition.furniture] and group pagination
  /// flags from the master [GroupLevel]s. Measures bands, decides every page
  /// break, and records per-page placements **without** constructing paint
  /// primitives; the returned [LazyLayout] knows the exact page count and builds
  /// any page's frame on demand.
  LazyLayout layoutLazyDefinition(ReportDefinition def, FilledReport filled,
      {JetElementPrintCallback? onElementPrint}) {
    final ReportDiagnostics diagnostics = ReportDiagnostics();
    // A page may be built more than once, and an element may be drawn once per
    // row: what a renderer reports is recorded once per element and message.
    final Set<(String?, String)> warned = <(String?, String)>{};
    final RenderContext ctx = RenderContext(
      measurer: _measurer,
      warn: (String message, {String? elementId}) {
        if (warned.add((elementId, message))) {
          diagnostics.warning(message, elementId: elementId);
        }
      },
    );
    final BandMeasurer bandMeasurer = BandMeasurer(_renderers, ctx);

    final PageFormat page = def.page;
    // Roll paper: nothing is ever full, so no break below is a capacity break.
    final bool continuous = page.continuous;
    if (filled.page != page) {
      diagnostics.warning(
          'filled.page differs from template.page; using template.page');
    }

    final double left = page.margins.left;
    final double top = page.margins.top;
    final double bottom = page.height - page.margins.bottom;
    final double contentHeight = bottom - top;

    final PageTotals? pageTotals = filled.pageTotals;
    final PageFurniture furniture = pageTotals?.furniture ?? def.furniture;
    final ColumnLayout? grid = multiColumnLayout(def);
    final List<double> once = <double>[left];
    final List<double> perColumn = <double>[
      for (int c = 0; c < (grid?.columnCount ?? 1); c++)
        left + c * ((grid?.columnWidth ?? 0) + (grid?.columnSpacing ?? 0)),
    ];
    final List<_Furniture> headers = <_Furniture>[
      if (furniture.pageHeader case final Band band) (band: band, lefts: once),
      if (furniture.columnHeader case final Band band)
        (band: band, lefts: perColumn),
    ];
    final List<_Furniture> footers = <_Furniture>[
      if (furniture.columnFooter case final Band band)
        (band: band, lefts: perColumn),
      if (furniture.pageFooter case final Band band) (band: band, lefts: once),
    ];
    final _Furniture? background = switch (furniture.background) {
      final Band band => (band: band, lefts: once),
      null => null,
    };
    final Set<String> pageVariableNames = <String>{
      ...kPageScopedVariables,
      for (int i = 0; i < (pageTotals?.tracks.length ?? 0); i++)
        for (final PageTotalSpan span in PageTotalSpan.values)
          PageAggregate.nameFor(i, span),
    };
    double sumHeight(List<_Furniture> bands) {
      double h = 0;
      for (final _Furniture f in bands) {
        h += f.band.height;
      }
      return h;
    }

    final double headerHeight = sumHeight(headers);
    final double footerHeight = sumHeight(footers);
    final double bodyTop = top + headerHeight;
    final double bodyBottom = bottom - footerHeight;
    final double bodyCapacity = bodyBottom - bodyTop;

    if (bodyCapacity <= 0 && !continuous) {
      diagnostics.warning(
          'page chrome (header $headerHeight + footer $footerHeight) leaves no '
          'room for body on a $contentHeight-pt printable height; chrome '
          'overlaps and body bands overflow');
    }

    // Compile-and-classify chrome text expressions ONCE (008c §5).
    final Map<String, Expression> chromeExprs = <String, Expression>{};
    final Set<String> chromeParseFailed = <String>{};
    final Set<String> chromeFlagged = <String>{};
    for (final _Furniture f in <_Furniture>[
      ...headers,
      ...footers,
      if (background != null) background,
    ]) {
      for (final ReportElement el in f.band.elements) {
        if (el is TextElement && el.expression != null) {
          final Expression expr;
          try {
            expr = Expression.parse(el.expression!);
          } on ExpressionException catch (e) {
            diagnostics.error(
                'chrome text on "${el.id}" failed to parse: ${e.message}',
                elementId: el.id);
            chromeParseFailed.add(el.id);
            chromeFlagged.add(el.id);
            continue;
          }
          chromeExprs[el.id] = expr;
          final ({
            Set<String> fields,
            Set<String> params,
            Set<String> variables
          }) refs = expr.references;
          if (refs.fields.isNotEmpty) {
            diagnostics.warning(
                'chrome text on "${el.id}" references field(s) '
                '${(refs.fields.toList()..sort()).join(', ')}, which have no '
                'data row at page scope',
                elementId: el.id);
            chromeFlagged.add(el.id);
          }
          final List<String> nonPageVars = refs.variables
              .where((String v) => !pageVariableNames.contains(v))
              .toList()
            ..sort();
          if (nonPageVars.isNotEmpty) {
            diagnostics.warning(
                'chrome text on "${el.id}" references non-page variable(s) '
                '${nonPageVars.join(', ')}, unavailable at page scope',
                elementId: el.id);
            chromeFlagged.add(el.id);
          }
        } else if (el is ImageElement && el.source is! BytesImageSource) {
          diagnostics.info(
              'chrome image on "${el.id}" is not embedded; renders a placeholder',
              elementId: el.id);
        }
      }
    }

    // Group lookup keyed by id (FilledBand.group carries the id; the name is
    // display-only, #100). Synthetic groups (crosstabs) are appended last, so
    // they become the innermost levels and nest inside any open master group.
    final List<GroupLevel> definitionGroups = def.body.root.groups;
    final List<GroupLevel> groups = <GroupLevel>[
      ...definitionGroups,
      ...filled.syntheticGroups,
    ];
    final Map<String, int> levelOf = <String, int>{
      for (int i = 0; i < groups.length; i++) groups[i].id: i,
    };
    final Map<String, GroupLevel> groupById = <String, GroupLevel>{
      for (final GroupLevel g in groups) g.id: g,
    };
    // Only a synthetic (crosstab) group emits several header bands per
    // instance, so only its back-to-back headers are one header run. An
    // ordinary group owns one header band: two in a row are two instances
    // (a footer-less group whose rows printed nothing) and lay out as two.
    final Set<String> multiHeaderGroups = <String>{
      for (final GroupLevel g in filled.syntheticGroups) g.id,
    };

    // The groups of nested lists are not among [groups]: their ids are absent
    // from the tables above, so the band stream never opens or closes one.
    // Fill says where each begins and ends (decision 0015).
    final List<GroupLevel> nestedLevels = _nestedGroupsOf(def.body.root);
    // Synthetic groups are left out: they carry their header bands in the
    // stream, not in the model.
    for (final GroupLevel g in <GroupLevel>[
      ...definitionGroups,
      ...nestedLevels,
    ]) {
      if ((g.keepTogether || g.reprintHeaderOnEachPage || g.startNewPage) &&
          g.header == null) {
        diagnostics
            .info('group "${g.name}" sets keepTogether/reprintHeaderOnEachPage/'
                'startNewPage but has no group-header band; the flag has no '
                'effect');
      }
    }

    final List<MeasuredBand> measured = <MeasuredBand>[
      for (final FilledBand b in filled.bands) bandMeasurer.measure(b),
    ];

    final ColumnLayout? columns = def.soleDetailBand?.columnLayout;
    final List<List<_PlacedBand>> plans;
    // Where each page's body content ends — what a continuous page is fitted
    // to. A sheet ignores it.
    final List<double> bodyEnds = <double>[];
    // The page each filled band was placed on, and the pages a `startNewPage`
    // break opened: what the page totals fold by.
    final List<int> pageOfBand = <int>[];
    final Set<int> sectionStarts = <int>{};

    if (columns != null && measured.isNotEmpty) {
      // Spec 034 — uniform label grid, horizontal print order. Cells are fixed
      // (designed) height; the next row advances by the pitch, so over-tall
      // content clips rather than reflowing.
      final double labelHeight = def.soleDetailBand!.height;
      final int cols = columns.columnCount < 1 ? 1 : columns.columnCount;
      final double pitch = labelHeight + columns.rowSpacing;
      int rowsPerPage = pitch <= 0
          ? 1
          : ((bodyCapacity + columns.rowSpacing) / pitch).floor();
      if (rowsPerPage < 1) rowsPerPage = 1;
      // A roll holds every label on one page.
      final int cellsPerPage =
          continuous ? measured.length : rowsPerPage * cols;

      plans = <List<_PlacedBand>>[<_PlacedBand>[]];
      for (int i = 0; i < measured.length; i++) {
        final int k = i % cellsPerPage;
        if (i > 0 && k == 0) plans.add(<_PlacedBand>[]);
        final int row = k ~/ cols;
        final int col = k % cols;
        final double x =
            left + col * (columns.columnWidth + columns.columnSpacing);
        final double y = bodyTop + row * pitch;
        plans.last.add((band: measured[i], x: x, y: y));
        pageOfBand.add(plans.length - 1);
        // Cells are the designed height, so a row ends at y + labelHeight.
        if (k == 0) {
          bodyEnds.add(y + labelHeight);
        } else {
          bodyEnds.last = y + labelHeight;
        }
      }
    } else {
      final List<double> cum = <double>[0];
      for (final MeasuredBand mb in measured) {
        cum.add(cum.last + mb.height);
      }
      // By the index of its opening header: how tall a kept group is, and the
      // index just past its last band.
      final Map<int, ({double extent, int end})> keepExtent =
          <int, ({double extent, int end})>{};
      final Set<int> startNewPageAt = <int>{};
      // By the first of the outer headers that open together with such headers:
      // those headers. Their break goes there when all fit on the new page.
      final Map<int, List<int>> startNewPageAbove = <int, List<int>>{};
      final Set<String> seenStartNewPageGroup = <String>{};
      final List<_Span> spanStack = <_Span>[];
      void finalizeSpan(_Span s, int exitIndex) {
        if (groupById[s.name]!.keepTogether) {
          keepExtent[s.openIndex] =
              (extent: cum[exitIndex] - cum[s.openIndex], end: exitIndex);
        }
      }

      /// The first of the outer groups' headers directly above the header at
      /// [k], or [k] itself. Those opened together with it, so a page that
      /// starts for the inner group starts above them all. A crosstab's own
      /// groups are not authored levels, and keep their break.
      int outermostHeaderAt(int k) {
        int first = k;
        int level = levelOf[filled.bands[k].group]!;
        if (level >= definitionGroups.length) return k;
        while (first > 0) {
          final FilledBand above = filled.bands[first - 1];
          final int? outer = levelOf[above.group];
          if (above.type != BandType.groupHeader ||
              outer == null ||
              outer >= level) {
            break;
          }
          first--;
          level = outer;
        }
        return first;
      }

      // By the index of the band after them: the outermost level of the root
      // groups that ended there.
      final Map<int, int> groupsEndAt = <int, int>{};
      for (final (:int at, :int level) in filled.groupEnds) {
        final int? outer = groupsEndAt[at];
        groupsEndAt[at] = outer == null || level < outer ? level : outer;
      }

      String? spanPrevHeader;
      for (int k = 0; k < filled.bands.length; k++) {
        final FilledBand band = filled.bands[k];
        final int? ended = groupsEndAt[k];
        if (ended != null) {
          while (spanStack.isNotEmpty && spanStack.last.level >= ended) {
            finalizeSpan(spanStack.removeLast(), k);
          }
        }
        final bool isGroupBand = (band.type == BandType.groupHeader ||
                band.type == BandType.groupFooter) &&
            band.group != null &&
            levelOf.containsKey(band.group);
        final int level = isGroupBand ? levelOf[band.group]! : -1;
        final bool newHeader = band.type == BandType.groupHeader &&
            isGroupBand &&
            (spanPrevHeader != band.group ||
                !multiHeaderGroups.contains(band.group));
        if (newHeader) {
          if (groupById[band.group]!.startNewPage &&
              !seenStartNewPageGroup.add(band.group!)) {
            startNewPageAt.add(k);
            final int first = outermostHeaderAt(k);
            if (first < k) (startNewPageAbove[first] ??= <int>[]).add(k);
          }
          while (spanStack.isNotEmpty && spanStack.last.level >= level) {
            finalizeSpan(spanStack.removeLast(), k);
          }
        } else if (band.type == BandType.groupFooter && isGroupBand) {
          while (spanStack.isNotEmpty && spanStack.last.level > level) {
            finalizeSpan(spanStack.removeLast(), k);
          }
        } else if (band.type == BandType.summary ||
            band.type == BandType.noData) {
          while (spanStack.isNotEmpty) {
            finalizeSpan(spanStack.removeLast(), k);
          }
        }
        if (newHeader) {
          spanStack.add((name: band.group!, level: level, openIndex: k));
        }
        spanPrevHeader = (band.type == BandType.groupHeader && isGroupBand)
            ? band.group
            : null;
      }
      while (spanStack.isNotEmpty) {
        finalizeSpan(spanStack.removeLast(), filled.bands.length);
      }

      // By the index of its header: each nested list's group, and its level. It
      // counts on from the root groups, and a list within a list from the
      // groups it prints in, so that a deeper group always has a higher one.
      final Map<int, NestedGroupSpan> nestedAt = <int, NestedGroupSpan>{};
      final Map<int, int> nestedLevelAt = <int, int>{};
      final List<int> enclosingEnds = <int>[];
      for (final NestedGroupSpan span in filled.nestedGroups) {
        while (enclosingEnds.isNotEmpty && enclosingEnds.last <= span.start) {
          enclosingEnds.removeLast();
        }
        nestedAt[span.start] = span;
        nestedLevelAt[span.start] = groups.length + enclosingEnds.length;
        enclosingEnds.add(span.end);
        final int? pageStart = span.pageStart;
        if (pageStart != null) {
          startNewPageAt.add(span.start);
          if (pageStart < span.start) {
            (startNewPageAbove[pageStart] ??= <int>[]).add(span.start);
          }
        }
        if (span.level.keepTogether) {
          keepExtent[span.start] =
              (extent: cum[span.end] - cum[span.start], end: span.end);
        }
      }

      /// The level of the group whose header is at [i], or -1 when that band is
      /// no group header.
      int headerLevelAt(int i) {
        final FilledBand band = filled.bands[i];
        if (band.type != BandType.groupHeader) return -1;
        return nestedLevelAt[i] ?? levelOf[band.group] ?? -1;
      }

      /// Whether the header at [i] repeats on the pages its group runs over.
      bool repeatsHeaderAt(int i) =>
          (nestedAt[i]?.level ?? groupById[filled.bands[i].group]!)
              .reprintHeaderOnEachPage;

      /// Whether the band at [i] is the header of a group with another one
      /// inside it.
      bool isOuterHeader(int i) {
        final NestedGroupSpan? nested = nestedAt[i];
        if (nested != null) return nested.hasInner;
        final int level = headerLevelAt(i);
        return level >= 0 && level < definitionGroups.length - 1;
      }

      final List<_OpenGroup> openStack = <_OpenGroup>[];
      final List<List<_PlacedBand>> linearPlans = <List<_PlacedBand>>[
        <_PlacedBand>[]
      ];
      double cursorY = bodyTop;
      // Where this page's own bands begin, below the headers it repeats. Another
      // break from here would only repeat them on one more page.
      double pageTop = bodyTop;
      // Bands before this index belong to a kept group that fits this page, so
      // a rounding error must not send the last of them to the next one.
      int keptUntil = 0;

      void reEmitHeaders() {
        for (final _OpenGroup g in openStack) {
          if (!g.reprint) continue;
          for (final MeasuredBand hmb in g.headers) {
            linearPlans.last.add((band: hmb, x: left, y: cursorY));
            cursorY += hmb.height;
          }
        }
      }

      void breakPage() {
        bodyEnds.add(cursorY);
        linearPlans.add(<_PlacedBand>[]);
        cursorY = bodyTop;
        keptUntil = 0;
        reEmitHeaders();
        pageTop = cursorY;
      }

      /// The height of the headers a page break would repeat now.
      double repeatedHeight() {
        double height = 0;
        for (final _OpenGroup g in openStack) {
          if (!g.reprint) continue;
          for (final MeasuredBand hmb in g.headers) {
            height += hmb.height;
          }
        }
        return height;
      }

      /// Whether a page that starts with the header at [first] has room for the
      /// header at [last] too, and for its group when `keepTogether` holds it.
      bool startsTogether(int first, int last) {
        if (continuous) return true;
        double repeated = repeatedHeight();
        double y = bodyTop + repeated;
        for (int j = first; j <= last; j++) {
          final double height = measured[j].height;
          if (j > first) {
            final double? kept = keepExtent[j]?.extent;
            final bool moves = kept != null &&
                kept <= bodyCapacity - repeated + _kKeepTogetherTolerance;
            if (moves
                ? y + kept > bodyBottom + _kKeepTogetherTolerance
                : y + height > bodyBottom) {
              return false;
            }
          }
          y += height;
          if (repeatsHeaderAt(j)) {
            repeated += height;
          }
        }
        return true;
      }

      /// Whether the header at [i], of a group with another one inside it,
      /// would end this page with nothing of the inner group below it, and a
      /// page break before it would bring the two together.
      ///
      /// Only the headers of outer groups are looked at. The innermost group's
      /// header may still be the last band of a page, as may the header of a
      /// report's only group; so may one that `startNewPage` parts from what
      /// follows, since that break is asked for.
      bool strandsOuterHeader(int i) {
        // The groups that are open here enclose the one that opens at [i].
        double repeated = repeatedHeight();
        double here = cursorY;
        double fresh = bodyTop + repeated;
        int outer = -1;
        for (int j = i; j < filled.bands.length; j++) {
          final FilledBand band = filled.bands[j];
          final int level = headerLevelAt(j);
          if (j > i) {
            final bool follows = band.type == BandType.groupHeader
                ? level < 0 || level > outer
                : band.type != BandType.groupFooter &&
                    band.type != BandType.summary &&
                    band.type != BandType.noData;
            if (!follows ||
                startNewPageAt.contains(j) ||
                groupsEndAt.containsKey(j)) {
              return false;
            }
            final double? kept = keepExtent[j]?.extent;
            final bool moves = kept != null &&
                kept <= bodyCapacity - repeated + _kKeepTogetherTolerance;
            final double need = moves ? kept : measured[j].height;
            final double limit =
                moves ? bodyBottom + _kKeepTogetherTolerance : bodyBottom;
            if (here + need > limit) return fresh + need <= limit;
          }
          if (!isOuterHeader(j)) return false;
          outer = level;
          here += measured[j].height;
          fresh += measured[j].height;
          if (repeatsHeaderAt(j)) {
            repeated += measured[j].height;
          }
        }
        return false;
      }

      String? prevHeaderGroup;
      for (int i = 0; i < filled.bands.length; i++) {
        final FilledBand band = filled.bands[i];
        final MeasuredBand mb = measured[i];
        final NestedGroupSpan? nested = nestedAt[i];
        while (openStack.isNotEmpty && (openStack.last.end ?? i + 1) <= i) {
          openStack.removeLast();
        }
        final int? ended = groupsEndAt[i];
        if (ended != null) {
          while (openStack.isNotEmpty && openStack.last.level >= ended) {
            openStack.removeLast();
          }
        }
        final bool isGroupBand = (band.type == BandType.groupHeader ||
                band.type == BandType.groupFooter) &&
            band.group != null &&
            levelOf.containsKey(band.group);
        final int level = isGroupBand ? levelOf[band.group]! : -1;

        // A header either continues a synthetic group's header run or opens a
        // new instance. A new instance closes the previous one at its level
        // (and anything deeper) *before* the break checks below, so a break
        // the new header causes never reprints the instance it replaces.
        final bool continuesHeaderRun = band.type == BandType.groupHeader &&
            isGroupBand &&
            prevHeaderGroup == band.group &&
            multiHeaderGroups.contains(band.group) &&
            openStack.isNotEmpty &&
            openStack.last.name == band.group;
        if (band.type == BandType.groupHeader &&
            isGroupBand &&
            !continuesHeaderRun) {
          while (openStack.isNotEmpty && openStack.last.level >= level) {
            openStack.removeLast();
          }
        } else if (band.type == BandType.groupFooter && isGroupBand) {
          while (openStack.isNotEmpty && openStack.last.level > level) {
            openStack.removeLast();
          }
        } else if (band.type == BandType.summary ||
            band.type == BandType.noData) {
          openStack.clear();
        }

        // An inner group's break is taken above the outer headers when the new
        // page holds them both, and then not a second time at its own header.
        for (final int inner in startNewPageAbove[i] ?? const <int>[]) {
          if (!startsTogether(i, inner)) break;
          startNewPageAt
            ..remove(inner)
            ..add(i);
        }
        if (startNewPageAt.contains(i) && cursorY > bodyTop) {
          if (nested == null) {
            while (openStack.isNotEmpty && openStack.last.level >= level) {
              openStack.removeLast();
            }
          }
          breakPage();
          // A nested list lies within one record, so its pages stay in one
          // section (decision 0015, point 7).
          if (nested == null) sectionStarts.add(linearPlans.length - 1);
        }

        bool broke = false;
        if (!continuous && keepExtent.containsKey(i)) {
          final (:double extent, :int end) = keepExtent[i]!;
          final double fresh = bodyCapacity - repeatedHeight();
          if (extent <= fresh + _kKeepTogetherTolerance) {
            if (cursorY + extent > bodyBottom + _kKeepTogetherTolerance &&
                cursorY > bodyTop) {
              breakPage();
              broke = true;
            }
            if (end > keptUntil) keptUntil = end;
          }
        }
        // A run of outer headers is looked at once, from its first one.
        if (!continuous &&
            !broke &&
            i >= keptUntil &&
            isOuterHeader(i) &&
            !(i > 0 &&
                isOuterHeader(i - 1) &&
                headerLevelAt(i - 1) < headerLevelAt(i)) &&
            cursorY > bodyTop &&
            strandsOuterHeader(i)) {
          breakPage();
          broke = true;
        }
        if (!continuous &&
            !broke &&
            cursorY + mb.height >
                (i < keptUntil
                    ? bodyBottom + _kKeepTogetherTolerance
                    : bodyBottom) &&
            cursorY > pageTop) {
          breakPage();
        }
        if (!continuous && bodyCapacity > 0 && mb.height > bodyCapacity) {
          diagnostics.warning('band height ${mb.height} exceeds body capacity '
              '$bodyCapacity; content overflows');
        }
        linearPlans.last.add((band: mb, x: left, y: cursorY));
        pageOfBand.add(linearPlans.length - 1);
        cursorY += mb.height;

        if (nested != null) {
          openStack.add((
            name: nested.level.id,
            level: nestedLevelAt[i]!,
            headers: <MeasuredBand>[mb],
            reprint: nested.level.reprintHeaderOnEachPage,
            end: nested.end,
          ));
        } else if (band.type == BandType.groupHeader && isGroupBand) {
          if (continuesHeaderRun) {
            openStack.last.headers.add(mb);
          } else {
            // The previous instance was already closed before the checks.
            openStack.add((
              name: band.group!,
              level: level,
              headers: <MeasuredBand>[mb],
              reprint: groupById[band.group]!.reprintHeaderOnEachPage,
              end: null,
            ));
          }
        } else if (band.type == BandType.groupFooter && isGroupBand) {
          final bool runEnd = i + 1 >= filled.bands.length ||
              filled.bands[i + 1].type != BandType.groupFooter ||
              filled.bands[i + 1].group != band.group;
          if (runEnd) {
            while (openStack.isNotEmpty && openStack.last.level >= level) {
              openStack.removeLast();
            }
          }
        }
        prevHeaderGroup = (band.type == BandType.groupHeader && isGroupBand)
            ? band.group
            : null;
      }

      bodyEnds.add(cursorY);
      plans = linearPlans;
    }

    // A continuous page is as tall as its content plus the footer and bottom
    // margin, and never shorter than the authored height; its footer then
    // hangs from the end of the content rather than from a fixed bottom.
    List<_FittedPage>? fitted;
    if (continuous) {
      fitted = <_FittedPage>[];
      bool warnedTooTall = false;
      for (int p = 0; p < plans.length; p++) {
        final double contentEnd = p < bodyEnds.length ? bodyEnds[p] : bodyTop;
        final double fit = contentEnd + footerHeight + page.margins.bottom;
        final double height = fit > page.height ? fit : page.height;
        if (height > _kMaxContinuousPageExtent && !warnedTooTall) {
          warnedTooTall = true;
          diagnostics
              .warning('continuous page ${p + 1} is ${height.round()}pt tall, '
                  'past the ${_kMaxContinuousPageExtent.toInt()}pt many PDF '
                  'readers accept; start a new page per group to split it');
        }
        fitted.add((
          page: height == page.height ? page : page.copyWith(height: height),
          bodyBottom: height - page.margins.bottom - footerHeight,
        ));
      }
    }

    return LazyLayout._(
      page: page,
      plans: plans,
      diagnostics: diagnostics,
      renderers: _renderers,
      ctx: ctx,
      functions: _functions,
      headers: headers,
      footers: footers,
      background: background,
      chromeExprs: chromeExprs,
      chromeParseFailed: chromeParseFailed,
      chromeFlagged: chromeFlagged,
      params: filled.params,
      pageVariables: _pageVariablesFor(
        pageCount: plans.length,
        sectionStarts: sectionStarts,
        pageOfBand: pageOfBand,
        tracks: pageTotals?.tracks ?? const <PageTotalTrack>[],
      ),
      top: top,
      bodyBottom: bodyBottom,
      groupNames: <String, String>{
        for (final GroupLevel g in nestedLevels) g.id: g.name,
        for (final GroupLevel g in groups) g.id: g.name,
      },
      measurer: _measurer,
      fitted: fitted,
      onElementPrint: onElementPrint,
      watermark: _resolveWatermark(def, filled.params, diagnostics),
    );
  }

  /// The groups of every nested list below [scope], at any depth.
  static List<GroupLevel> _nestedGroupsOf(DetailScope scope) => <GroupLevel>[
        for (final ScopeNode node in scope.children)
          if (node is NestedScope) ...<GroupLevel>[
            ...node.scope.groups,
            ..._nestedGroupsOf(node.scope),
          ],
      ];

  /// What each page's furniture can read beyond the page number: its place in
  /// its section, and every page aggregate over this page, up to its end and
  /// before it (decision 0011).
  ///
  /// The carried total is folded in row order by the accumulator the summary
  /// uses, so the last one of a report with one section equals the summary's
  /// own total exactly.
  static List<Map<String, JetValue>> _pageVariablesFor({
    required int pageCount,
    required Set<int> sectionStarts,
    required List<int> pageOfBand,
    required List<PageTotalTrack> tracks,
  }) {
    final List<Map<String, JetValue>> pages = <Map<String, JetValue>>[
      for (int p = 0; p < pageCount; p++) <String, JetValue>{},
    ];
    for (int start = 0; start < pageCount;) {
      int end = start + 1;
      while (end < pageCount && !sectionStarts.contains(end)) {
        end++;
      }
      for (int p = start; p < end; p++) {
        // Text, for the reason PAGE_NUMBER is.
        pages[p][JetPageVariables.sectionPageNumber] =
            JetString('${p - start + 1}');
        pages[p][JetPageVariables.sectionPageCount] =
            JetString('${end - start}');
      }
      start = end;
    }
    for (int t = 0; t < tracks.length; t++) {
      final PageTotalTrack track = tracks[t];
      final VariableAccumulator onPage = VariableAccumulator(track.calculation);
      final VariableAccumulator carried =
          VariableAccumulator(track.calculation);
      int next = 0;
      for (int p = 0; p < pageCount; p++) {
        if (sectionStarts.contains(p)) carried.reset();
        final JetValue before = carried.value;
        onPage.reset();
        // A row before any band (-1) belongs to the first page.
        while (next < track.values.length &&
            (track.bandIndexes[next] < 0 ||
                pageOfBand[track.bandIndexes[next]] <= p)) {
          onPage.fold(track.values[next]);
          carried.fold(track.values[next]);
          next++;
        }
        void set(PageTotalSpan span, JetValue value) =>
            pages[p][PageAggregate.nameFor(t, span)] = track.fallback ?? value;
        set(PageTotalSpan.brought, before);
        set(PageTotalSpan.page, onPage.value);
        set(PageTotalSpan.carried, carried.value);
      }
    }
    return pages;
  }

  /// The watermark of [def] with its expression replaced by the text it gives,
  /// or null when that text is empty: the host asked for no mark on this render,
  /// so an image set beside the expression is not drawn either.
  Watermark? _resolveWatermark(ReportDefinition def,
      Map<String, JetValue> params, ReportDiagnostics diagnostics) {
    final Watermark? watermark = def.furniture.watermark;
    final String? source = watermark?.expression;
    if (watermark == null || source == null) return watermark;
    String? problem = watermarkExpressionProblem(source);
    String text = '!ERR';
    if (problem == null) {
      final JetValue value = Expression.parse(source).evaluate(PageEvalContext(
        pageNumber: 0, // unused: an expression that reads a page is a problem
        pageCount: 0,
        params: params,
        functions: _functions,
      ));
      text = jetStringify(value);
      if (value is JetError) {
        problem = 'watermark failed to evaluate: ${value.message}';
      }
    }
    if (problem != null) diagnostics.error(problem);
    // A declared parameter the host leaves out has its own diagnostic.
    for (final String name in unknownWatermarkParameters(source, <String>{
      ...params.keys,
      for (final ReportParameter p in def.parameters) p.name,
    })) {
      diagnostics.warning('watermark reads parameter "$name", which is neither '
          'declared nor passed');
    }
    if (text.trim().isEmpty) return null;
    return watermark.copyWith(text: text, expression: () => null);
  }
}
