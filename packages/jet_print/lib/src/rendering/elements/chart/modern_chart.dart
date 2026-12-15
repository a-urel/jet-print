/// Draws a chart with the modern look: `jet_charts_core` lays it out and the
/// result becomes frame primitives, the same ones the classic look ends in.
library;

import 'package:intl/intl.dart';
import 'package:intl/number_symbols.dart';
import 'package:jet_charts_core/jet_charts_core.dart' as core;
import 'package:jet_core/jet_core.dart' show FormatLocale;

import '../../../domain/elements/chart_element.dart';
import '../../../domain/geometry.dart';
import '../../../domain/styles/color.dart';
import '../../frame/primitive.dart';
import '../../text/text_measurer.dart';
import 'chart_frame_converter.dart';
import 'chart_model_mapper.dart';

/// The primitives of [el] with the modern look, placed at [bounds] in paint
/// order and tagged with the element's id.
///
/// Empty when [bounds] has no finite, positive area, or is too small for core
/// to place a plot; neither is reported. [palette] colours the
/// slices of a pie. Numbers are written with the decimal separator of the
/// current `Intl` locale, which the report engine sets around every page build.
///
/// [onWarning] is called once when the title, a legend entry or a value label
/// had no room and is missing. The message does not say how many, so a chart
/// repeated over records that lose different numbers of texts still gives the
/// report one warning. Category and axis labels that were thinned out are
/// expected and not reported.
List<FramePrimitive> modernChart(
  ChartElement el, {
  required JetRect bounds,
  required TextMeasurer measurer,
  required List<JetColor> palette,
  void Function(String message)? onWarning,
}) {
  final double width = bounds.width;
  final double height = bounds.height;
  if (!(width.isFinite && height.isFinite && width > 0 && height > 0)) {
    return const <FramePrimitive>[];
  }
  final ChartEngineMeasurer engine = ChartEngineMeasurer(measurer);
  final core.ChartLayout layout = core.layoutChart(
    chartFor(el),
    theme: reportChartTheme(palette),
    size: core.ChartSize(width, height),
    measurer: engine,
    locale: _formatLocale(),
  );

  if (layout.hidden.any((core.ChartHiddenLabel l) => _mustShow(l.id))) {
    onWarning?.call('Chart: some texts did not fit and were left out');
  }

  return convertChartPrimitives(
    <core.ChartPrimitive>[
      for (final core.ChartPrimitive p in layout.primitives)
        // A filled background would hide a watermark or a shape under the
        // chart. The thin outline between pie slices stays, and is white.
        if (core.ChartElementId.parse(p.id)?.kind !=
            core.ChartElementKind.background)
          p,
    ],
    bounds: bounds,
    measurer: engine,
    elementId: el.id,
  );
}

/// Whether the text with the primitive [id] is one the reader misses when it is
/// left out.
bool _mustShow(String id) => switch (core.ChartElementId.parse(id)?.kind) {
      core.ChartElementKind.title ||
      core.ChartElementKind.legendText ||
      core.ChartElementKind.dataLabel =>
        true,
      _ => false,
    };

/// The current `Intl` locale's separators, in core's terms.
///
/// Charts here format plain numbers only, so every other field stays English.
/// `NumberFormat` throws for a locale it has no symbols for; such a locale gets
/// the English separators.
FormatLocale _formatLocale() {
  final String name = Intl.verifiedLocale(
          Intl.getCurrentLocale(), NumberFormat.localeExists,
          onFailure: (_) => 'en_US') ??
      'en_US';
  final NumberSymbols symbols = NumberFormat.decimalPattern(name).symbols;
  const FormatLocale en = FormatLocale.enUS;
  return FormatLocale(
    decimalSeparator: symbols.DECIMAL_SEP,
    groupSeparator: symbols.GROUP_SEP,
    dateSeparator: en.dateSeparator,
    monthNames: en.monthNames,
    monthAbbreviations: en.monthAbbreviations,
    dayNames: en.dayNames,
    dayAbbreviations: en.dayAbbreviations,
    am: en.am,
    pm: en.pm,
    trueText: en.trueText,
    falseText: en.falseText,
    errorNames: en.errorNames,
    lcid: en.lcid,
    builtinCodes: en.builtinCodes,
    longDateCode: en.longDateCode,
    longTimeCode: en.longTimeCode,
    verified: en.verified,
  );
}
