// What a chart without points draws, written out as text.
//
// `chartPlaceholdersText` was run on commit b717c17f and its result is
// `test/fixtures/chart_placeholders_b717c17f.txt`: the design canvas showed
// this before charts were laid out by jet_charts_core, and still must.
import 'package:jet_print/src/domain/elements/chart_element.dart';
import 'package:jet_print/src/domain/geometry.dart';
import 'package:jet_print/src/domain/page_format.dart';
import 'package:jet_print/src/rendering/elements/render_context.dart';
import 'package:jet_print/src/rendering/elements/renderers/chart_element_renderer.dart';
import 'package:jet_print/src/rendering/frame/frame_builder.dart';
import 'package:jet_print/src/rendering/frame/primitive.dart';
import 'package:jet_print/src/rendering/text/font_registry.dart';
import 'package:jet_print/src/rendering/text/metrics_text_measurer.dart';

/// Every primitive of the placeholder of each chart type, one per line.
/// [digits] is how many decimals a number keeps: 6 for the committed file,
/// because `sin` and `cos` may differ in their last bits between platforms.
String chartPlaceholdersText({int digits = 6}) {
  final StringBuffer out = StringBuffer();
  final RenderContext ctx = RenderContext(
      measurer: MetricsTextMeasurer(FontRegistry()..registerDefault()));
  for (final ChartType type in ChartType.values) {
    out.writeln('# ${type.name}');
    final ChartElement el = ChartElement(
      id: 'c',
      bounds: const JetRect(x: 12, y: 20, width: 260, height: 140),
      chartType: type,
      collectionField: 'm',
      valueExpression: r'$F{v}',
      title: 'Sales',
    );
    final FrameBuilder fb = FrameBuilder(PageFormat.a4Portrait);
    const ChartElementRenderer().emit(el, ctx, el.bounds, fb);
    for (final FramePrimitive p in fb.build().primitives) {
      out.writeln(_primitive(p, digits));
    }
  }
  return out.toString();
}

String _primitive(FramePrimitive p, int digits) {
  String n(double v) {
    final String s = v.toStringAsFixed(digits);
    return double.parse(s) == 0 ? 0.0.toStringAsFixed(digits) : s;
  }

  String at(JetOffset o) => '${n(o.dx)},${n(o.dy)}';
  String box(JetRect r) => '${n(r.x)},${n(r.y)},${n(r.width)},${n(r.height)}';
  final String detail = switch (p) {
    RectPrimitive() => 'rect ${p.fill} ${p.stroke} ${n(p.strokeWidth)}',
    LinePrimitive() => 'line ${at(p.start)} ${at(p.end)} ${p.color} '
        '${n(p.strokeWidth)} ${p.dashPattern}',
    PathPrimitive() => 'path ${p.fill} ${p.stroke} ${n(p.strokeWidth)} '
        '${p.dashPattern} ${p.commands.map((PathCommand c) => switch (c) {
              MoveTo() => 'M${at(c.to)}',
              LineTo() => 'L${at(c.to)}',
              ArcTo() => 'A${at(c.center)},${n(c.radius)},'
                  '${n(c.startAngle)},${n(c.sweepAngle)}',
              ClosePath() => 'Z',
            }).join(' ')}',
    TextRunPrimitive() => 'text ${p.fontFamily} ${n(p.style.fontSize)} '
        '${p.style.weight.name} ${p.style.italic} ${p.style.underline} '
        '${p.style.color} ${p.style.align.name} '
        '${p.lines.map((l) => '"${l.text}"@${n(l.top)},${n(l.baseline)},${n(l.width)}').join(' ')}',
    ImagePrimitive() => 'image',
  };
  return '${p.elementId} [${box(p.bounds)}] rot ${n(p.rotation)} '
      'clip ${p.clip == null ? null : box(p.clip!)} $detail';
}
