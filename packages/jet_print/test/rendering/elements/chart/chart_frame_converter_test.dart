// ChartPrimitive (jet_charts_core) -> FramePrimitive.
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:jet_charts_core/jet_charts_core.dart' as core;
import 'package:jet_print/src/domain/geometry.dart';
import 'package:jet_print/src/domain/styles/color.dart';
import 'package:jet_print/src/domain/styles/text_style.dart';
import 'package:jet_print/src/rendering/elements/chart/chart_frame_converter.dart';
import 'package:jet_print/src/rendering/frame/primitive.dart';
import 'package:jet_print/src/rendering/text/font_registry.dart';
import 'package:jet_print/src/rendering/text/metrics_text_measurer.dart';

core.Chart _chart(core.ChartKind kind) => core.Chart(
      kind: kind,
      title: const core.ChartTitle(text: 'Sales'),
      series: <core.ChartSeries>[
        core.ChartSeries(
          name: core.ChartData<String>(values: <String>['Revenue']),
          categories: core.ChartData<Object>(
              values: <Object>['Jan', 'Feb', 'Mar', 'Apr']),
          values: core.ChartData<double>(values: <double>[10, 25, 15, 30]),
        ),
      ],
    );

void main() {
  final MetricsTextMeasurer measurer =
      MetricsTextMeasurer(FontRegistry()..registerDefault());
  const JetRect bounds = JetRect(x: 40, y: 100, width: 300, height: 180);

  List<FramePrimitive> convert(List<core.ChartPrimitive> primitives) =>
      convertChartPrimitives(primitives,
          bounds: bounds, measurer: ChartEngineMeasurer(measurer));

  List<FramePrimitive> laidOut(core.ChartKind kind, {String? elementId}) =>
      convertChartPrimitives(
        core
            .layoutChart(
              _chart(kind),
              theme: reportChartTheme(const <JetColor>[
                JetColor(0xFF4F8DF7),
                JetColor(0xFFF7894F),
                JetColor(0xFF4FB76B),
                JetColor(0xFFB74F9E),
              ]),
              size: core.ChartSize(bounds.width, bounds.height),
              measurer: ChartEngineMeasurer(measurer),
            )
            .primitives,
        bounds: bounds,
        measurer: ChartEngineMeasurer(measurer),
        elementId: elementId,
      );

  test('measurer adapter reports the engine width and height', () {
    final ChartEngineMeasurer m = ChartEngineMeasurer(measurer);
    final core.ChartTextStyle s = core.ChartTextStyle(
        fontFamily: '', size: 10, color: core.ChartColor.rgb(0));
    final core.ChartSize one = m.measure('Hello', s);
    final core.ChartSize two = m.measure('Hello\nHello', s);
    expect(one.width, greaterThan(0));
    expect(two.height, closeTo(one.height * 2, 0.001));
    expect(two.width, closeTo(one.width, 0.001));
  });

  test('column chart converts to rects, lines/paths and text, offset by bounds',
      () {
    final List<FramePrimitive> r =
        laidOut(core.ChartKind.column, elementId: 'c1');
    expect(r.whereType<RectPrimitive>(), isNotEmpty);
    expect(r.whereType<TextRunPrimitive>(), isNotEmpty);
    for (final FramePrimitive p in r) {
      expect(p.elementId, 'c1');
      expect(p.bounds.x, greaterThanOrEqualTo(bounds.x - 0.001));
      expect(p.bounds.y, greaterThanOrEqualTo(bounds.y - 0.001));
      expect(p.bounds.x + p.bounds.width,
          lessThanOrEqualTo(bounds.x + bounds.width + 0.5));
    }
  });

  test('pie slices are real arcs, one closed path per slice', () {
    final List<FramePrimitive> r = laidOut(core.ChartKind.pie);
    final List<PathPrimitive> slices = r
        .whereType<PathPrimitive>()
        .where((PathPrimitive p) => p.commands.any((c) => c is ArcTo))
        .toList();
    expect(slices, hasLength(4));
    for (final PathPrimitive p in slices) {
      expect(p.commands.first, isA<MoveTo>());
      expect(p.commands.last, isA<ClosePath>());
    }
  });

  test('line chart children carry the plot clip, inside the element', () {
    final List<FramePrimitive> r = laidOut(core.ChartKind.line);
    final Iterable<FramePrimitive> clipped =
        r.where((FramePrimitive p) => p.clip != null);
    expect(clipped, isNotEmpty);
    for (final FramePrimitive p in clipped) {
      final JetRect c = p.clip!;
      expect(c.x, greaterThanOrEqualTo(bounds.x));
      expect(c.x + c.width, lessThanOrEqualTo(bounds.x + bounds.width + 0.001));
    }
  });

  test('fillOpacity becomes colour alpha; the stroke stays opaque', () {
    final List<FramePrimitive> out = convert(<core.ChartPrimitive>[
      core.PathPrimitive(
        'p',
        <core.ChartPoint>[
          core.ChartPoint(0, 0),
          core.ChartPoint(10, 0),
          core.ChartPoint(10, 10),
        ],
        closed: true,
        fill: core.ChartColor.rgb(0x112233),
        stroke: core.ChartColor.rgb(0x445566),
        fillOpacity: 0.5,
      ),
    ]);
    final PathPrimitive p = out.single as PathPrimitive;
    expect(p.fill!.argb, 0x80112233);
    expect(p.stroke!.argb, 0xFF445566);
  });

  test('a core dash pattern becomes the frame dashPattern', () {
    final List<FramePrimitive> out = convert(<core.ChartPrimitive>[
      core.PathPrimitive(
        'p',
        <core.ChartPoint>[core.ChartPoint(0, 0), core.ChartPoint(10, 0)],
        stroke: core.ChartColor.rgb(0),
        dash: <double>[4, 2],
      ),
    ]);
    expect((out.single as PathPrimitive).dashPattern, <double>[4, 2]);
  });

  test('a donut segment is outer arc, inner arc back, closed', () {
    final List<FramePrimitive> out = convert(<core.ChartPrimitive>[
      core.ArcPrimitive('a', core.ChartPoint(50, 50), 40, 20, 0, 90,
          fill: core.ChartColor.rgb(0xFF0000)),
    ]);
    final List<PathCommand> c = (out.single as PathPrimitive).commands;
    expect(c.whereType<ArcTo>(), hasLength(2));
    expect(c.whereType<ArcTo>().last.sweepAngle,
        closeTo(-c.whereType<ArcTo>().first.sweepAngle, 1e-9),
        reason: 'the inner arc returns the way the outer one went');
  });

  test('a full-circle disc (point marker) has no spoke to its centre', () {
    final List<FramePrimitive> out = convert(<core.ChartPrimitive>[
      core.ArcPrimitive('m', core.ChartPoint(50, 50), 2.5, 0, 0, 360,
          fill: core.ChartColor.rgb(0xFF0000)),
    ]);
    final List<PathCommand> c = (out.single as PathPrimitive).commands;
    expect(c.whereType<LineTo>(), isEmpty);
    final MoveTo start = c.first as MoveTo;
    expect(start.to.dx, closeTo(bounds.x + 50 + 2.5, 1e-9),
        reason: 'starts on the rim, not at the centre');
  });

  test('a rect without a corner radius stays a RectPrimitive', () {
    final List<FramePrimitive> out = convert(<core.ChartPrimitive>[
      core.RectPrimitive('r', const core.ChartRect(10, 20, 30, 40),
          fill: core.ChartColor.rgb(0x112233)),
      // Corners named but no radius, and a radius but no corner named: both
      // are square by core's contract.
      core.RectPrimitive('r', const core.ChartRect(10, 20, 30, 40),
          fill: core.ChartColor.rgb(0x112233),
          corners: const core.ChartCorners(topLeft: true)),
      core.RectPrimitive('r', const core.ChartRect(10, 20, 30, 40),
          fill: core.ChartColor.rgb(0x112233), cornerRadius: 4),
    ]);
    expect(
        out,
        everyElement(const RectPrimitive(
          bounds: JetRect(x: 50, y: 120, width: 30, height: 40),
          fill: JetColor(0xFF112233),
        )));
    expect(out, hasLength(3));
  });

  test('an unregistered theme font is drawn in the family it was measured in',
      () {
    final core.ChartTextStyle style = core.ChartTextStyle(
        fontFamily: 'No Such Font', size: 10, color: core.ChartColor.rgb(0));
    final core.ChartSize size =
        ChartEngineMeasurer(measurer).measure('Hello', style);
    final TextRunPrimitive run = convert(<core.ChartPrimitive>[
      core.TextPrimitive(
          't', 'Hello', core.ChartRect(0, 0, size.width, size.height), style),
    ]).single as TextRunPrimitive;
    expect(run.fontFamily, FontRegistry.defaultFamily);
    expect(run.lines.single.width, size.width);
  });

  group('nested clips', () {
    // The boxes are read back relative to the element's corner.
    core.RectPrimitive rect() =>
        core.RectPrimitive('r', const core.ChartRect(0, 0, 200, 200),
            fill: core.ChartColor.rgb(0));

    test('nested clips intersect', () {
      final List<FramePrimitive> out = convert(<core.ChartPrimitive>[
        core.ClipPrimitive('outer',
            const core.ChartRect(0, 0, 100, 100), <core.ChartPrimitive>[
          core.ClipPrimitive('inner', const core.ChartRect(50, 50, 100, 100),
              <core.ChartPrimitive>[rect()]),
          rect(),
        ]),
        rect(),
      ]);
      expect(out.map((FramePrimitive p) => p.clip), <JetRect?>[
        JetRect(x: bounds.x + 50, y: bounds.y + 50, width: 50, height: 50),
        // A clip ends with its children.
        JetRect(x: bounds.x, y: bounds.y, width: 100, height: 100),
        null,
      ]);
    });

    test('disjoint nested clips draw nothing', () {
      final List<FramePrimitive> out = convert(<core.ChartPrimitive>[
        core.ClipPrimitive(
            'outer', const core.ChartRect(0, 0, 40, 40), <core.ChartPrimitive>[
          core.ClipPrimitive('apart', const core.ChartRect(50, 0, 40, 40),
              <core.ChartPrimitive>[rect()]),
          core.ClipPrimitive('touching', const core.ChartRect(40, 0, 40, 40),
              <core.ChartPrimitive>[rect()]),
        ]),
      ]);
      expect(out, isEmpty);
    });
  });

  group('rounded rects', () {
    PathPrimitive rounded(core.ChartCorners corners, double radius) =>
        convert(<core.ChartPrimitive>[
          core.RectPrimitive('r', const core.ChartRect(10, 20, 30, 40),
              fill: core.ChartColor.rgb(0x112233),
              stroke: core.ChartColor.rgb(0x445566),
              strokeWidth: 2,
              cornerRadius: radius,
              corners: corners),
        ]).single as PathPrimitive;

    const core.ChartCorners all = core.ChartCorners(
        topLeft: true, topRight: true, bottomRight: true, bottomLeft: true);

    test('a rounded rect becomes a closed path with ArcTo corners', () {
      final PathPrimitive p =
          rounded(const core.ChartCorners(topLeft: true, topRight: true), 4);
      expect(p.bounds, const JetRect(x: 50, y: 120, width: 30, height: 40));
      expect(p.fill, const JetColor(0xFF112233));
      expect(p.stroke, const JetColor(0xFF445566));
      expect(p.strokeWidth, 2);
      expect(p.commands.first, isA<MoveTo>());
      expect(p.commands.last, isA<ClosePath>());
      final List<ArcTo> arcs = p.commands.whereType<ArcTo>().toList();
      expect(arcs.map((ArcTo a) => a.center), <JetOffset>[
        const JetOffset(76, 124),
        const JetOffset(54, 124),
      ]);
      expect(arcs.map((ArcTo a) => a.radius), everyElement(4));
      // The bottom corners stay square.
      expect(p.commands, contains(const LineTo(JetOffset(80, 160))));
      expect(p.commands, contains(const LineTo(JetOffset(50, 160))));
    });

    test('each arc starts where the line before it ends', () {
      // ArcTo joins the pen to its start with a straight line, so a wrong
      // angle or centre would show as a notch, not as an error.
      final List<PathCommand> c = rounded(all, 4).commands;
      expect(c.whereType<ArcTo>(), hasLength(4));
      JetOffset on(ArcTo a, double t) => JetOffset(
          a.center.dx + a.radius * math.cos(t),
          a.center.dy + a.radius * math.sin(t));
      JetOffset pen = (c.first as MoveTo).to;
      for (final PathCommand command in c.skip(1)) {
        switch (command) {
          case LineTo():
            pen = command.to;
          case ArcTo():
            final JetOffset start = on(command, command.startAngle);
            expect(start.dx, closeTo(pen.dx, 1e-9));
            expect(start.dy, closeTo(pen.dy, 1e-9));
            pen = on(command, command.startAngle + command.sweepAngle);
          case ClosePath():
            final JetOffset first = (c.first as MoveTo).to;
            expect(pen.dx, closeTo(first.dx, 1e-9));
            expect(pen.dy, closeTo(first.dy, 1e-9));
          case MoveTo():
            fail('one contour only');
        }
      }
    });

    test('a radius is kept to half the shorter side', () {
      expect(
          rounded(all, 100)
              .commands
              .whereType<ArcTo>()
              .map((ArcTo a) => a.radius),
          everyElement(15));
    });
  });

  test('an arc keeps its angles, radii, fill and outline', () {
    final PathPrimitive p = convert(<core.ChartPrimitive>[
      core.ArcPrimitive('a', const core.ChartPoint(50, 60), 40, 20, -90, 90,
          fill: core.ChartColor.rgb(0x112233),
          stroke: core.ChartColor.rgb(0x445566),
          strokeWidth: 1.5),
    ]).single as PathPrimitive;
    final List<ArcTo> arcs = p.commands.whereType<ArcTo>().toList();
    const JetOffset centre = JetOffset(90, 160);
    expect(arcs.map((ArcTo a) => a.center), everyElement(centre));
    expect(arcs.map((ArcTo a) => a.radius), <double>[40, 20]);
    expect(arcs.first.startAngle, closeTo(-math.pi / 2, 1e-9));
    expect(arcs.first.sweepAngle, closeTo(math.pi / 2, 1e-9));
    expect(arcs.last.startAngle, closeTo(0, 1e-9));
    expect(arcs.last.sweepAngle, closeTo(-math.pi / 2, 1e-9));
    expect(p.fill, const JetColor(0xFF112233));
    expect(p.stroke, const JetColor(0xFF445566));
    expect(p.strokeWidth, 1.5);
    expect(p.bounds, const JetRect(x: 50, y: 120, width: 80, height: 80));
  });

  test('text keeps its box, rotation and style', () {
    final TextRunPrimitive run = convert(<core.ChartPrimitive>[
      core.TextPrimitive(
          't',
          'Hello',
          const core.ChartRect(10, 20, 30, 12),
          core.ChartTextStyle(
              fontFamily: '',
              size: 9,
              bold: true,
              color: core.ChartColor.rgb(0x112233)),
          rotationDegrees: -90),
    ]).single as TextRunPrimitive;
    expect(run.bounds, const JetRect(x: 50, y: 120, width: 30, height: 12));
    expect(run.rotation, closeTo(-math.pi / 2, 1e-9));
    expect(run.style.fontSize, 9);
    expect(run.style.weight, JetFontWeight.bold);
    expect(run.style.color, const JetColor(0xFF112233));
  });

  test('the lines of a wrapped label are centred on each other', () {
    // Core wraps a long category label itself and centres the block on its
    // tick; a shorter line drawn from the left would sit off the tick.
    final TextRunPrimitive run = convert(<core.ChartPrimitive>[
      core.TextPrimitive(
          't',
          'North\nAmerica',
          const core.ChartRect(0, 0, 40, 24),
          core.ChartTextStyle(
              fontFamily: '', size: 9, color: core.ChartColor.rgb(0))),
    ]).single as TextRunPrimitive;
    expect(run.lines, hasLength(2));
    expect(run.style.align, JetTextAlign.center);
  });

  test('the report theme carries the palette, the default font and the colours',
      () {
    final core.ChartTheme t = reportChartTheme(
        const <JetColor>[JetColor(0xFF112233), JetColor(0xFF445566)]);
    expect(t.palette, <core.ChartColor>[
      core.ChartColor.rgb(0x112233),
      core.ChartColor.rgb(0x445566),
    ]);
    expect(t.axisLabels.fontFamily, FontRegistry.defaultFamily);
    expect(t.axisLabels.size, 8);
    expect(t.axisLabels.color, core.ChartColor.rgb(0x333333));
    expect(t.background, core.ChartColor.rgb(0xFFFFFF));
  });
}
