/// The public render facade: one call from a reified
/// [ReportDefinition] plus host data to a lazily-paginated, locale-aware
/// [RenderedReport]. A thin orchestrator over the existing `ReportFiller` and
/// `ReportLayouter` — it owns **no** rendering logic of its own.
library;

import 'package:intl/intl.dart';

import '../../data/declared_schema.dart';
import '../../data/jet_data_source.dart';
import '../../data/recorded_data_source.dart';
import '../../domain/report_definition.dart';
import '../../domain/report_parameter.dart';
import '../../expression/format/apply_jet_format.dart';
import '../../expression/function_registry.dart';
import '../../expression/functions/built_in_functions.dart';
import '../../expression/host_functions.dart';
import '../fill/report_diagnostics.dart';
import '../fill/report_filler.dart';
import '../layout/report_layouter.dart';
import '../text/font_registry.dart';
import '../text/metrics_text_measurer.dart';
import 'render_options.dart';
import 'rendered_report.dart';

/// Fills a reified report definition with real data and paginates it for
/// preview (and, in a later slice, export).
///
/// ```dart
/// final RenderedReport report = const JetReportEngine().renderDefinition(
///   definition,                    // a reified ReportDefinition
///   JetInMemoryDataSource(rows),   // the host's records
///   options: const RenderOptions(
///     parameters: {'printedBy': 'A. Urel'},
///     locale: Locale('de'),
///   ),
/// );
/// ```
///
/// The engine is stateless and `const`; each [renderDefinition] composes the
/// fill pass (expression evaluation, master/detail iteration,
/// variables/aggregates) with the lazy layout pass (pagination, repeated page
/// chrome, `PAGE_NUMBER`/`PAGE_COUNT`), threading the per-render parameters and
/// locale through both.
///
/// Guarantees:
///
/// * **Never throws on malformed data**: unknown fields,
///   missing parameters, unresolvable images, and empty datasets best-effort
///   render and surface on [RenderedReport.diagnostics].
/// * **Deterministic**: identical (definition, data, parameters,
///   locale) produce byte-identical pages — no clock, no randomness, no
///   ambient-locale reads.
/// * **Lazy first page**: the returned report resolves its exact
///   page count up front, but builds each page's frame only when requested.
/// * **Read-only over definitions**: rendering never mutates or
///   re-serializes the definition.
/// * **Does not validate**: rendering never calls `validate`. A definition
///   validation rejects (a band in the wrong slot, a duplicate id) still
///   renders best effort, and [RenderedReport.diagnostics] carries only what
///   rendering itself found. A host that builds definitions in code checks
///   them itself, e.g. `if (validate(definition).hasErrors) ...`. Output is
///   promised stable only for definitions `validate` accepts, so a validation
///   check added later changes no render (decided in #98).
class JetReportEngine {
  /// Creates the stateless render engine.
  const JetReportEngine();

  /// Fills [definition] with [source]'s records (and [options]), paginates, and
  /// returns a lazily-paginated [RenderedReport] — the native render path over
  /// the reified model.
  RenderedReport renderDefinition(
    ReportDefinition definition,
    JetDataSource source, {
    RenderOptions options = const RenderOptions(),
  }) {
    final String localeTag =
        Intl.canonicalizedLocale(options.locale.toLanguageTag());
    // One registry per render: the bundled defaults, then host families
    // (last-registration-wins). It drives layout MEASUREMENT and is carried on
    // the returned report so preview/export/print paint from the identical
    // bytes — never a second default-only build (022 C7).
    final FontRegistry fonts = FontRegistry()
      ..registerDefault()
      ..registerHostFonts(options.fonts);
    // Likewise one function table per render, shared by the fill and the page
    // builds: the built-ins, then the host's.
    final JetFunctionRegistry functions = JetFunctionRegistry();
    registerBuiltInFunctions(functions);
    registerHostFunctions(functions, options.functions);
    // Locale and currency symbol scope every pass that formats, including the
    // page builds that run after this returns.
    T scoped<T>(T Function() body) => _withLocale(
        localeTag, () => runWithCurrencySymbol(options.currencySymbol, body));
    final Set<String>? knownFields =
        options.knownFields ?? declaredFieldNames(source);

    /// One whole report: its pages, and its diagnostics in pass order.
    ({LazyLayout pages, List<ReportDiagnostics> diagnostics}) render(
        JetDataSource source,
        Map<String, Object?> params,
        ReportDiagnostics paramDiagnostics) {
      final FillResult fill = scoped(
        () => ReportFiller(functions: functions).fillDefinition(
          definition,
          source,
          params: params,
          knownFields: knownFields,
          unresolvedFieldToken: options.unresolvedFieldToken,
        ),
      );
      final LazyLayout pages = scoped(
        () => ReportLayouter(
                measurer: MetricsTextMeasurer(fonts), functions: functions)
            .layoutLazyDefinition(definition, fill.report,
                onElementPrint: options.onElementPrint),
      );
      return (
        pages: pages,
        diagnostics: <ReportDiagnostics>[
          paramDiagnostics,
          fill.diagnostics,
          pages.diagnostics,
        ],
      );
    }

    // Decision 0013: each copy is a report of its own, over the same rows.
    final List<Map<String, Object?>> copies = options.copies.isEmpty
        ? const <Map<String, Object?>>[<String, Object?>{}]
        : options.copies;
    JetDataSource rows = source;
    final List<LazyLayout> layouts = <LazyLayout>[];
    final List<ReportDiagnostics> firstDiagnostics = <ReportDiagnostics>[];
    final List<ReportDiagnostics> copyDiagnostics = <ReportDiagnostics>[];
    for (final Map<String, Object?> copy in copies) {
      final ReportDiagnostics paramDiagnostics = ReportDiagnostics();
      final Map<String, Object?> params = _effectiveParameters(definition,
          <String, Object?>{...options.parameters, ...copy}, paramDiagnostics);
      if (layouts.isEmpty && copies.length > 1) {
        rows = scoped(() => RecordedDataSource(source, params));
      }
      final ({LazyLayout pages, List<ReportDiagnostics> diagnostics}) rendered =
          render(rows, params, paramDiagnostics);
      (layouts.isEmpty ? firstDiagnostics : copyDiagnostics)
          .addAll(rendered.diagnostics);
      layouts.add(rendered.pages);
    }
    return renderedReportWithFonts(
      title: definition.name,
      pageCount: layouts.fold(0, (int n, LazyLayout l) => n + l.pageCount),
      fonts: fonts,
      // Lazy builds run later, outside render()'s scope — re-enter the render
      // locale and currency symbol per build so formatting in page chrome
      // stays deterministic.
      buildFrame: (int index) {
        int page = index;
        int copy = 0;
        while (page >= layouts[copy].pageCount) {
          page -= layouts[copy++].pageCount;
        }
        return scoped(() => layouts[copy].buildPage(page));
      },
      diagnosticsSources: firstDiagnostics,
      copyDiagnosticsSources: copyDiagnostics,
    );
  }

  /// Runs [body] with [localeTag] as the current Intl locale, typed
  /// (`Intl.withLocale` is declared `dynamic`).
  static T _withLocale<T>(String localeTag, T Function() body) =>
      Intl.withLocale<T>(localeTag, body) as T;

  /// The parameter values the render actually uses: the [supplied] map,
  /// backfilled with declared defaults. A parameter the definition declares
  /// with neither a supplied value nor a default gets a diagnostic and
  /// resolves as empty.
  static Map<String, Object?> _effectiveParameters(
    ReportDefinition definition,
    Map<String, Object?> supplied,
    ReportDiagnostics diagnostics,
  ) {
    final Map<String, Object?> effective = <String, Object?>{
      ...supplied,
    };
    for (final ReportParameter parameter in definition.parameters) {
      if (effective.containsKey(parameter.name)) continue;
      if (parameter.defaultValue != null) {
        effective[parameter.name] = parameter.defaultValue;
      } else {
        diagnostics.warning(
            'Parameter "${parameter.name}" was not supplied and declares no '
            'default; it renders as empty');
      }
    }
    return effective;
  }
}
