// What a classic chart draws, written out as text.
//
// `classicChartsText` was run on commit b717c17f, before charts could be laid
// out by jet_charts_core, and its result is
// `test/fixtures/classic_charts_b717c17f.txt`. This file therefore only uses
// what that commit already had: no `look`, and no field added to a primitive
// since.
import 'package:jet_print/src/domain/elements/chart_element.dart';
import 'package:jet_print/src/domain/geometry.dart';
import 'package:jet_print/src/domain/page_format.dart';
import 'package:jet_print/src/rendering/elements/render_context.dart';
import 'package:jet_print/src/rendering/elements/renderers/chart_element_renderer.dart';
import 'package:jet_print/src/rendering/frame/frame_builder.dart';
import 'package:jet_print/src/rendering/frame/primitive.dart';
import 'package:jet_print/src/rendering/text/font_registry.dart';
import 'package:jet_print/src/rendering/text/metrics_text_measurer.dart';

/// Every primitive of a set of classic charts, one per line. [digits] is how
/// many decimals a number keeps: 6 for the committed file, because `sin` and
/// `cos` may differ in their last bits between platforms.
String classicChartsText({int digits = 6}) {
  final StringBuffer out = StringBuffer();
  final RenderContext ctx = RenderContext(
      measurer: MetricsTextMeasurer(FontRegistry()..registerDefault()));
  for (final ChartType type in ChartType.values) {
    for (final (String name, ChartElement el) in <(String, ChartElement)>[
      ('full', _chart(type, _months, title: 'Sales', all: true)),
      ('plain', _chart(type, _months)),
      ('negative and small', _chart(type, _awkward, all: true)),
      ('empty', _chart(type, const <ChartPoint>[], title: 'Sales')),
    ]) {
      out.writeln('# ${type.name}, $name');
      final FrameBuilder fb = FrameBuilder(PageFormat.a4Portrait);
      const ChartElementRenderer().emit(el, ctx, el.bounds, fb);
      for (final FramePrimitive p in fb.build().primitives) {
        out.writeln(_primitive(p, digits));
      }
    }
  }
  return out.toString();
}

const List<ChartPoint> _months = <ChartPoint>[
  ChartPoint('Jan', 1200),
  ChartPoint('Feb', 1800),
  ChartPoint('Mar', 1500),
  ChartPoint('Apr', 2400),
];

const List<ChartPoint> _awkward = <ChartPoint>[
  ChartPoint('A long category name', 0.12),
  ChartPoint('B', -0.5),
  ChartPoint('C', 0.37),
];

ChartElement _chart(ChartType type, List<ChartPoint> points,
        {String? title, bool all = false}) =>
    ChartElement(
      id: 'c',
      bounds: const JetRect(x: 12, y: 20, width: 260, height: 140),
      chartType: type,
      collectionField: 'm',
      valueExpression: r'$F{v}',
      title: title,
      showValueLabels: all,
      showLegend: all,
      points: points,
    );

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
