/// Renders a [ChartElement] as frame primitives (rects/paths/text) — no widget
/// chart library, so canvas, preview, and export agree by construction. A chart
/// with points is laid out by [chartPrimitives]; one without, as on the design
/// canvas, is drawn here as a placeholder.
library;

import '../../../domain/elements/chart_element.dart';
import '../../../domain/geometry.dart';
import '../../../domain/styles/color.dart';
import '../../../domain/styles/text_style.dart';
import '../../frame/frame_builder.dart';
import '../../frame/primitive.dart';
import '../../text/text_measurer.dart';
import '../chart/chart_primitives.dart';
import '../element_renderer.dart';
import '../placeholder.dart';
import '../render_context.dart';

/// Left gutter (points) of the placeholder, where the value axis goes.
const double kChartGutterLeft = 28;

/// Bottom gutter (points) of the placeholder, where the category labels go.
const double kChartGutterBottom = 14;

/// Top gutter (points) of the placeholder for the title, when one is set.
const double kChartTitleGutter = 14;

/// Bottom gutter (points) of the placeholder for the legend, when shown.
const double kChartLegendGutter = 16;

/// The slice palette for pie charts (bar/line use the element's seriesColor).
const List<JetColor> kChartPalette = <JetColor>[
  JetColor(0xFF4F8DF7),
  JetColor(0xFFF7894F),
  JetColor(0xFF4FB76B),
  JetColor(0xFFB74F9E),
  JetColor(0xFFE0C341),
  JetColor(0xFF5FC6C9),
];

/// The built-in renderer for `chart` elements.
class ChartElementRenderer extends ElementRenderer<ChartElement> {
  /// Const constructor.
  const ChartElementRenderer();

  static const JetTextStyle _titleStyle = JetTextStyle(fontSize: 7);

  @override
  JetSize measure(
          ChartElement el, RenderContext ctx, JetConstraints constraints) =>
      JetSize(el.bounds.width, el.bounds.height);

  @override
  void emit(
      ChartElement el, RenderContext ctx, JetRect bounds, FrameBuilder out) {
    if (el.points.isEmpty) {
      _emitPlaceholder(el, ctx, bounds, out);
      return;
    }
    chartPrimitives(
      el,
      bounds: bounds,
      measurer: ctx.measurer,
      palette: kChartPalette,
      onWarning: (String message) => ctx.warn?.call(message, elementId: el.id),
    ).forEach(out.add);
  }

  /// Draws the title and a chart glyph instead of a blank box when there is no
  /// resolved series (design-time, unbound, or an empty collection): the same
  /// affordance the source-less image element gives.
  void _emitPlaceholder(
      ChartElement el, RenderContext ctx, JetRect bounds, FrameBuilder out) {
    final String? title = el.title;
    final double titleGutter = title != null ? kChartTitleGutter : 0;
    final double legendGutter = el.showLegend ? kChartLegendGutter : 0;
    final bool axes = el.showAxes && el.chartType != ChartType.pie;
    final double left = axes ? kChartGutterLeft : 0;
    final double bottom = (axes ? kChartGutterBottom : 0) + legendGutter;

    if (title != null) {
      final MeasuredText measured =
          ctx.measurer.measure(title, _titleStyle, maxWidth: bounds.width);
      out.add(TextRunPrimitive(
        bounds: JetRect(
            x: bounds.x,
            y: bounds.y,
            width: bounds.width,
            height: kChartTitleGutter),
        lines: measured.lines,
        style: _titleStyle,
        fontFamily: measured.fontFamily,
        elementId: el.id,
      ));
    }
    emitChartPlaceholder(
      out,
      JetRect(
        x: bounds.x + left,
        y: bounds.y + titleGutter,
        width: bounds.width - left,
        height: bounds.height - titleGutter - bottom,
      ),
      el.chartType,
      elementId: el.id,
    );
  }
}
