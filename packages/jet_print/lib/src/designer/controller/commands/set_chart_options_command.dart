/// Edits a [ChartElement]'s properties in one undoable step, preserving every
/// field not named. A no-op for a non-chart or absent [id].
library;

import '../../../domain/elements/chart_element.dart';
import '../../../domain/styles/color.dart';
import '../element_edit_command.dart';

/// Sets the named chart properties on element [id].
///
/// Every field not mentioned is preserved via [ChartElement.copyWith] — the
/// silent-drop trap cannot occur here because the command only merges the
/// explicitly-supplied non-null overrides into the existing element.
/// [categoryExpression] and [title] are nullable on the element, so they are
/// thunks here as in [ChartElement.copyWith]: `() => null` clears them.
///
/// Supplying [chartType] is a deliberate pick, so [ChartElement.copyWith]
/// clears any preserved [ChartElement.unknownChartType] — even picking
/// [ChartType.bar], the type an unknown one renders as.
///
/// A no-op for a non-chart or absent [id].
class SetChartOptionsCommand extends ElementEditCommand<ChartElement> {
  /// Creates a chart-options edit. Every parameter except [id] is optional;
  /// pass only the fields that should change.
  const SetChartOptionsCommand({
    required String id,
    this.chartType,
    this.collectionField,
    this.valueExpression,
    this.categoryExpression,
    this.title,
    this.showAxes,
    this.showValueLabels,
    this.showLegend,
    this.seriesColor,
    this.look,
  }) : super(id);

  /// The chart form (null = leave unchanged).
  final ChartType? chartType;

  /// The bound collection field name (null = leave unchanged).
  final String? collectionField;

  /// Per-item value expression (null = leave unchanged).
  final String? valueExpression;

  /// Per-item category expression (null = leave unchanged).
  final String? Function()? categoryExpression;

  /// Optional chart title (null = leave unchanged).
  final String? Function()? title;

  /// Whether to draw the value axis (null = leave unchanged).
  final bool? showAxes;

  /// Whether to draw value labels on each bar/slice (null = leave unchanged).
  final bool? showValueLabels;

  /// Whether to draw a legend swatch (null = leave unchanged).
  final bool? showLegend;

  /// Series color (null = leave unchanged).
  final JetColor? seriesColor;

  /// How the chart is laid out (null = leave unchanged).
  final ChartLook? look;

  @override
  String get label => 'Edit chart';

  @override
  ChartElement edit(ChartElement element) => element.copyWith(
        chartType: chartType,
        collectionField: collectionField,
        valueExpression: valueExpression,
        categoryExpression: categoryExpression,
        title: title,
        showAxes: showAxes,
        showValueLabels: showValueLabels,
        showLegend: showLegend,
        seriesColor: seriesColor,
        look: look,
      );
}
