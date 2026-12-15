/// Converts a jet_charts_core layout into frame primitives, so the canvas,
/// preview, PNG and PDF keep drawing one recorded picture.
///
/// Only charts with the modern look come through here (`modern_chart.dart`);
/// classic ones are still laid out with `chart_geometry.dart`
/// (`docs/decisions/0007`).
library;

import 'dart:math' as math;

import 'package:jet_charts_core/jet_charts_core.dart' as core;

import '../../../domain/geometry.dart';
import '../../../domain/styles/color.dart';
import '../../../domain/styles/text_style.dart';
import '../../frame/primitive.dart';
import '../../text/font_registry.dart';
import '../../text/text_measurer.dart';

/// Adapts the engine's [TextMeasurer] to jet_charts_core's, so a chart is laid
/// out with the very font bytes the PDF embeds.
///
/// Remembers every text it has laid out: core asks for the same label several
/// times while it looks for a layout that fits, and the converter needs its
/// lines once more. Create one per chart.
class ChartEngineMeasurer implements core.TextMeasurer {
  /// Creates the adapter over [_measurer].
  ChartEngineMeasurer(this._measurer);

  final TextMeasurer _measurer;
  final Map<(String, core.ChartTextStyle), MeasuredText> _done =
      <(String, core.ChartTextStyle), MeasuredText>{};

  /// The lines of [text] in [style], as the engine lays them out.
  MeasuredText lines(String text, core.ChartTextStyle style) =>
      _done[(text, style)] ??= _measurer.measure(text, _jetStyle(style));

  @override
  core.ChartSize measure(String text, core.ChartTextStyle style) {
    final MeasuredText m = lines(text, style);
    return core.ChartSize(m.size.width, m.size.height);
  }
}

JetTextStyle _jetStyle(core.ChartTextStyle s) => JetTextStyle(
      fontFamily:
          s.fontFamily.isEmpty ? FontRegistry.defaultFamily : s.fontFamily,
      fontSize: s.size,
      weight: s.bold ? JetFontWeight.bold : JetFontWeight.normal,
      color: _color(s.color),
      // Core wraps long labels itself and means every line to be centred in
      // the text's box. A single line fills its box, so this does not move it.
      align: JetTextAlign.center,
    );

JetColor _color(core.ChartColor c, {double opacity = 1}) =>
    JetColor(((opacity * 255).round().clamp(0, 255) << 24) | c.rgb);

/// A report theme: the engine's default font and the element palette.
core.ChartTheme reportChartTheme(List<JetColor> palette) =>
    core.ChartTheme.fromColors(
      palette: <core.ChartColor>[
        for (final JetColor c in palette)
          core.ChartColor.rgb(c.argb & 0xFFFFFF),
      ],
      fontFamily: FontRegistry.defaultFamily,
      text: core.ChartColor.rgb(0x333333),
      background: core.ChartColor.rgb(0xFFFFFF),
      fontSize: 8,
    );

/// Converts core [primitives] (chart-local coordinates) into frame primitives
/// placed at [bounds], in paint order, each tagged with [elementId].
///
/// Polylines and arcs get round joins, as core's own Flutter painter gives them.
/// A mitred one would spike past a sharp peak in a PDF and not on the canvas.
///
/// [measurer] breaks the text into lines; pass the one the layout was measured
/// with, or the text will not fit the boxes the layout gave it.
List<FramePrimitive> convertChartPrimitives(
  List<core.ChartPrimitive> primitives, {
  required JetRect bounds,
  required ChartEngineMeasurer measurer,
  String? elementId,
}) {
  final List<FramePrimitive> out = <FramePrimitive>[];
  JetRect page(core.ChartRect r) => JetRect(
      x: bounds.x + r.left,
      y: bounds.y + r.top,
      width: r.width,
      height: r.height);
  JetOffset at(core.ChartPoint q) => JetOffset(bounds.x + q.x, bounds.y + q.y);

  void walk(core.ChartPrimitive p, JetRect? clip) {
    switch (p) {
      case core.RectPrimitive():
        final JetRect box = page(p.rect);
        final JetColor? fill = p.fill == null ? null : _color(p.fill!);
        final JetColor? stroke = p.stroke == null ? null : _color(p.stroke!);
        final double radius = _cornerRadius(p);
        out.add(radius > 0
            ? PathPrimitive(
                bounds: box,
                commands: _roundedRect(box, radius, p.corners),
                fill: fill,
                stroke: stroke,
                strokeWidth: p.strokeWidth,
                elementId: elementId,
                clip: clip,
              )
            : RectPrimitive(
                bounds: box,
                fill: fill,
                stroke: stroke,
                strokeWidth: p.strokeWidth,
                elementId: elementId,
                clip: clip,
              ));
      case core.PathPrimitive():
        if (p.points.isEmpty) return;
        final List<JetOffset> pts = p.points.map(at).toList();
        out.add(PathPrimitive(
          bounds: _boundsOf(pts),
          commands: <PathCommand>[
            MoveTo(pts.first),
            for (final JetOffset q in pts.skip(1)) LineTo(q),
            if (p.closed) const ClosePath(),
          ],
          fill: p.fill == null ? null : _color(p.fill!, opacity: p.fillOpacity),
          stroke: p.stroke == null ? null : _color(p.stroke!),
          strokeWidth: p.strokeWidth,
          dashPattern: p.dash,
          roundJoin: true,
          elementId: elementId,
          clip: clip,
        ));
      case core.ArcPrimitive():
        out.add(_arc(p, at(p.center), elementId, clip));
      case core.TextPrimitive():
        final JetTextStyle st = _jetStyle(p.style);
        final MeasuredText m = measurer.lines(p.text, p.style);
        out.add(TextRunPrimitive(
          bounds: page(p.rect),
          lines: m.lines,
          style: st,
          fontFamily: m.fontFamily,
          rotation: p.rotationDegrees * math.pi / 180,
          elementId: elementId,
          clip: clip,
        ));
      case core.ClipPrimitive():
        // A frame primitive holds one clip rectangle, so nested ones are
        // folded into their intersection. `layoutChart` never nests them.
        final JetRect own = page(p.rect);
        final JetRect inner = clip == null ? own : _intersection(clip, own);
        if (!(inner.width > 0 && inner.height > 0)) return;
        for (final core.ChartPrimitive c in p.children) {
          walk(c, inner);
        }
    }
  }

  for (final core.ChartPrimitive p in primitives) {
    walk(p, null);
  }
  return out;
}

/// The area [a] and [b] share. Its width or height is zero or negative when
/// they share none.
JetRect _intersection(JetRect a, JetRect b) {
  final double left = math.max(a.x, b.x);
  final double top = math.max(a.y, b.y);
  return JetRect(
      x: left,
      y: top,
      width: math.min(a.x + a.width, b.x + b.width) - left,
      height: math.min(a.y + a.height, b.y + b.height) - top);
}

/// The radius [p]'s rounded corners are drawn with, or 0 when it has none: at
/// most half its width or height, as core asks of a backend.
double _cornerRadius(core.RectPrimitive p) {
  final core.ChartCorners c = p.corners;
  if (!(c.topLeft || c.topRight || c.bottomRight || c.bottomLeft)) return 0;
  if (!p.cornerRadius.isFinite) return 0;
  return math.min(
      p.cornerRadius, math.min(p.rect.width / 2, p.rect.height / 2));
}

/// The outline of [r], clockwise from its top left, with the named [corners]
/// rounded by [radius] and the others square.
List<PathCommand> _roundedRect(
    JetRect r, double radius, core.ChartCorners corners) {
  final double right = r.x + r.width;
  final double bottom = r.y + r.height;
  const double quarter = math.pi / 2;
  final double tl = corners.topLeft ? radius : 0;
  final double tr = corners.topRight ? radius : 0;
  final double br = corners.bottomRight ? radius : 0;
  final double bl = corners.bottomLeft ? radius : 0;
  return <PathCommand>[
    MoveTo(JetOffset(r.x + tl, r.y)),
    LineTo(JetOffset(right - tr, r.y)),
    if (tr > 0) ArcTo(JetOffset(right - tr, r.y + tr), tr, -quarter, quarter),
    LineTo(JetOffset(right, bottom - br)),
    if (br > 0) ArcTo(JetOffset(right - br, bottom - br), br, 0, quarter),
    LineTo(JetOffset(r.x + bl, bottom)),
    if (bl > 0) ArcTo(JetOffset(r.x + bl, bottom - bl), bl, quarter, quarter),
    LineTo(JetOffset(r.x, r.y + tl)),
    if (tl > 0) ArcTo(JetOffset(r.x + tl, r.y + tl), tl, math.pi, quarter),
    const ClosePath(),
  ];
}

JetRect _boundsOf(List<JetOffset> pts) {
  double minX = pts.first.dx, maxX = minX, minY = pts.first.dy, maxY = minY;
  for (final JetOffset p in pts) {
    minX = math.min(minX, p.dx);
    maxX = math.max(maxX, p.dx);
    minY = math.min(minY, p.dy);
    maxY = math.max(maxY, p.dy);
  }
  return JetRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY);
}

/// A pie slice or donut segment as real arcs: centre -> outer arc -> close, or
/// outer arc -> inner arc back -> close for a ring. Core's angles are degrees.
PathPrimitive _arc(
    core.ArcPrimitive a, JetOffset c, String? elementId, JetRect? clip) {
  double rad(double deg) => deg * math.pi / 180;
  final double start = rad(a.startAngle);
  final double sweep = rad(a.sweepAngle);
  JetOffset on(double r, double t) =>
      JetOffset(c.dx + r * math.cos(t), c.dy + r * math.sin(t));
  final List<PathCommand> cmds = a.innerRadius > 0
      ? <PathCommand>[
          MoveTo(on(a.radius, start)),
          ArcTo(c, a.radius, start, sweep),
          LineTo(on(a.innerRadius, start + sweep)),
          ArcTo(c, a.innerRadius, start + sweep, -sweep),
          const ClosePath(),
        ]
      : sweep.abs() >= 2 * math.pi - 1e-9
          // A whole disc (a point marker): start on the rim. Starting at the
          // centre would leave a radial spoke when the path closes.
          ? <PathCommand>[
              MoveTo(on(a.radius, start)),
              ArcTo(c, a.radius, start, sweep),
              const ClosePath(),
            ]
          : <PathCommand>[
              MoveTo(c),
              ArcTo(c, a.radius, start, sweep),
              const ClosePath(),
            ];
  return PathPrimitive(
    // The full circle's square: a safe over-estimate of the slice.
    bounds: JetRect(
        x: c.dx - a.radius,
        y: c.dy - a.radius,
        width: a.radius * 2,
        height: a.radius * 2),
    commands: cmds,
    fill: a.fill == null ? null : _color(a.fill!),
    stroke: a.stroke == null ? null : _color(a.stroke!),
    strokeWidth: a.strokeWidth,
    roundJoin: true,
    elementId: elementId,
    clip: clip,
  );
}
