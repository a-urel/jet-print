/// Maps the report model's [ChartElement] onto jet_charts_core's chart model.
///
/// Kept apart from the frame converter: an export needs the chart's model, not
/// its picture.
library;

import 'package:jet_charts_core/jet_charts_core.dart' as core;

import '../../../domain/elements/chart_element.dart';
import '../../../domain/styles/color.dart';

/// The core chart for [el]'s resolved [ChartElement.points].
///
/// Bar charts are vertical columns, as they have always been here. Pie data
/// labels are percentages, as before; cartesian ones are values.
core.Chart chartFor(ChartElement el) {
  final bool pie = el.chartType == ChartType.pie;
  final String? title = (el.title ?? '').isEmpty ? null : el.title;
  final ({double? min, double? max}) zero = _zeroBound(el);
  return core.Chart(
    kind: switch (el.chartType) {
      ChartType.bar => core.ChartKind.column,
      ChartType.line => core.ChartKind.line,
      ChartType.pie => core.ChartKind.pie,
    },
    title: title == null ? null : core.ChartTitle(text: title),
    series: <core.ChartSeries>[
      core.ChartSeries(
        name: core.ChartData<String>(values: <String>[title ?? 'Series']),
        categories: core.ChartData<Object>(
            values: <Object>[for (final ChartPoint p in el.points) p.label]),
        values: core.ChartData<double>(
            values: <double>[for (final ChartPoint p in el.points) p.value]),
        color: pie ? null : _overWhite(el.seriesColor),
      ),
    ],
    categoryAxis: core.ChartAxis(visible: el.showAxes),
    valueAxis: core.ChartAxis(
      min: zero.min,
      max: zero.max,
      visible: el.showAxes,
      gridLines: el.showAxes,
    ),
    legend: core.ChartLegend(visible: el.showLegend),
    dataLabels: core.ChartDataLabels(
      visible: el.showValueLabels,
      showValue: !pie,
      showPercent: pie,
    ),
  );
}

/// The value axis bound that makes the bars of [el] start at zero.
///
/// Core's automatic axis follows Excel and leaves zero out when the values lie
/// close together. A bar is read by its length, so that would misstate the
/// values; a line is read by its slope and keeps the automatic axis. Values of
/// both signs, or all zero, need no bound: the automatic axis has zero in it.
///
/// This differs from Excel's own chart on purpose. The bound is part of the
/// chart's model, so an export carries it.
({double? min, double? max}) _zeroBound(ChartElement el) {
  if (el.chartType != ChartType.bar) return (min: null, max: null);
  final Iterable<double> values = el.points
      .map((ChartPoint p) => p.value)
      .where((double v) => v.isFinite && v != 0);
  final bool up = values.any((double v) => v > 0);
  final bool down = values.any((double v) => v < 0);
  return (min: up && !down ? 0 : null, max: down && !up ? 0 : null);
}

/// [color] as it looks on white. Core's colours are opaque, and white is the
/// background `reportChartTheme` gives a chart.
core.ChartColor _overWhite(JetColor color) {
  final double alpha = ((color.argb >> 24) & 0xFF) / 255;
  int channel(int shift) =>
      (((color.argb >> shift) & 0xFF) * alpha + 255 * (1 - alpha)).round();
  return core.ChartColor.rgb(
      (channel(16) << 16) | (channel(8) << 8) | channel(0));
}
