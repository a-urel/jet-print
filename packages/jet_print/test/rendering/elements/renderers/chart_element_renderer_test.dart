// ChartElementRenderer: measure returns the box; a bar chart fills one shape
// per point, a line chart strokes a path, a pie fills one per slice; a chart
// without points draws a placeholder.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jet_print/src/domain/elements/chart_element.dart';
import 'package:jet_print/src/domain/geometry.dart';
import 'package:jet_print/src/domain/page_format.dart';
import 'package:jet_print/src/domain/styles/color.dart';
import 'package:jet_print/src/rendering/elements/render_context.dart';
import 'package:jet_print/src/rendering/elements/renderers/chart_element_renderer.dart';
import 'package:jet_print/src/rendering/frame/frame_builder.dart';
import 'package:jet_print/src/rendering/frame/primitive.dart';
import 'package:jet_print/src/rendering/text/font_registry.dart';
import 'package:jet_print/src/rendering/text/metrics_text_measurer.dart';

import '../../../support/workspace.dart';
import '../chart/chart_placeholders.dart';

void main() {
  final RenderContext ctx = RenderContext(
      measurer: MetricsTextMeasurer(FontRegistry()..registerDefault()));
  const ChartElementRenderer renderer = ChartElementRenderer();
  const JetRect bounds = JetRect(x: 0, y: 0, width: 200, height: 120);

  ChartElement chart(ChartType t) => ChartElement(
        id: 'c1',
        bounds: bounds,
        chartType: t,
        collectionField: 'm',
        valueExpression: r'$F{v}',
        points: const <ChartPoint>[
          ChartPoint('Jan', 10),
          ChartPoint('Feb', 20),
          ChartPoint('Mar', 30),
        ],
      );

  test('measure returns the element box', () {
    expect(
      renderer.measure(chart(ChartType.bar), ctx, const JetConstraints()),
      const JetSize(200, 120),
    );
  });

  List<FramePrimitive> emit(ChartElement el) {
    final FrameBuilder out = FrameBuilder(PageFormat.a4Portrait);
    renderer.emit(el, ctx, bounds, out);
    return out.build().primitives;
  }

  /// The fills of every rectangle and path of element `c1`, in paint order.
  List<JetColor> fills(List<FramePrimitive> primitives) => <JetColor>[
        for (final FramePrimitive p in primitives)
          if (p.elementId == 'c1')
            if (switch (p) {
              RectPrimitive() => p.fill,
              PathPrimitive() => p.fill,
              _ => null,
            }
                case final JetColor fill?)
              fill,
      ];

  test('bar: one shape in the series colour per point, over gridlines', () {
    final List<FramePrimitive> prims = emit(chart(ChartType.bar));
    expect(fills(prims).where((JetColor c) => c == kDefaultChartColor),
        hasLength(3));
    expect(
        prims.whereType<PathPrimitive>().where((PathPrimitive p) =>
            p.fill == null &&
            p.stroke != null &&
            p.stroke != kDefaultChartColor),
        isNotEmpty);
  });

  test('line: strokes one path in the series colour', () {
    expect(
        emit(chart(ChartType.line)).whereType<PathPrimitive>().where(
            (PathPrimitive p) =>
                p.fill == null && p.stroke == kDefaultChartColor),
        hasLength(1));
  });

  test('pie: one path per slice, in the palette order', () {
    expect(fills(emit(chart(ChartType.pie))), kChartPalette.take(3));
  });

  List<FramePrimitive> placeholderPrims(ChartType type) {
    final FrameBuilder out = FrameBuilder(PageFormat.a4Portrait);
    renderer.emit(
        ChartElement(
            id: 'e',
            bounds: bounds,
            chartType: type,
            collectionField: 'm',
            valueExpression: r'$F{v}'),
        ctx,
        bounds,
        out);
    return out.build().primitives;
  }

  test('empty bar chart draws a bars glyph placeholder, no throw', () {
    final List<FramePrimitive> prims = placeholderPrims(ChartType.bar);
    // outline rect + 3 filled glyph bars + a baseline line. (No data → no chart.)
    final Iterable<RectPrimitive> rects =
        prims.whereType<RectPrimitive>().where((r) => r.elementId == 'e');
    expect(rects.length, greaterThanOrEqualTo(4)); // outline + 3 bars
    expect(rects.where((r) => r.fill != null).length, greaterThanOrEqualTo(3));
    expect(prims.whereType<LinePrimitive>().where((l) => l.elementId == 'e'),
        isNotEmpty);
  });

  test('empty line chart draws a polyline glyph placeholder', () {
    final List<FramePrimitive> prims = placeholderPrims(ChartType.line);
    // The polyline is a PathPrimitive; no filled bars (distinguishes from bar).
    expect(prims.whereType<PathPrimitive>().where((p) => p.elementId == 'e'),
        isNotEmpty);
    final Iterable<RectPrimitive> filled = prims
        .whereType<RectPrimitive>()
        .where((r) => r.elementId == 'e' && r.fill != null);
    expect(filled, isEmpty); // only the outline rect (stroke), no glyph bars
  });

  test('empty pie chart draws a sliced-circle glyph placeholder', () {
    final List<FramePrimitive> prims = placeholderPrims(ChartType.pie);
    // Ring is a PathPrimitive; two slice-divider LinePrimitives from the centre.
    expect(prims.whereType<PathPrimitive>().where((p) => p.elementId == 'e'),
        isNotEmpty);
    expect(
        prims
            .whereType<LinePrimitive>()
            .where((l) => l.elementId == 'e')
            .length,
        greaterThanOrEqualTo(2));
  });

  test('pie: showValueLabels emits extra TextRunPrimitives vs without', () {
    ChartElement pieChart({required bool labels}) => ChartElement(
          id: 'p1',
          bounds: bounds,
          chartType: ChartType.pie,
          collectionField: 'm',
          valueExpression: r'$F{v}',
          showValueLabels: labels,
          points: const <ChartPoint>[
            ChartPoint('Jan', 10),
            ChartPoint('Feb', 20),
            ChartPoint('Mar', 30),
          ],
        );

    final FrameBuilder outOff = FrameBuilder(PageFormat.a4Portrait);
    renderer.emit(pieChart(labels: false), ctx, bounds, outOff);
    final int textsOff =
        outOff.build().primitives.whereType<TextRunPrimitive>().length;

    final FrameBuilder outOn = FrameBuilder(PageFormat.a4Portrait);
    renderer.emit(pieChart(labels: true), ctx, bounds, outOn);
    final int textsOn =
        outOn.build().primitives.whereType<TextRunPrimitive>().length;

    // With labels on there should be one extra TextRunPrimitive per slice (3).
    expect(textsOn, textsOff + 3);
  });

  test('showLegend emits legend swatch RectPrimitives and TextRunPrimitives',
      () {
    ChartElement barChart({required bool legend}) => ChartElement(
          id: 'b2',
          bounds: bounds,
          chartType: ChartType.bar,
          collectionField: 'm',
          valueExpression: r'$F{v}',
          title: 'My Series',
          showLegend: legend,
          points: const <ChartPoint>[
            ChartPoint('Jan', 10),
            ChartPoint('Feb', 20),
          ],
        );

    final FrameBuilder outOff = FrameBuilder(PageFormat.a4Portrait);
    renderer.emit(barChart(legend: false), ctx, bounds, outOff);
    final List<FramePrimitive> primsOff = outOff.build().primitives;

    final FrameBuilder outOn = FrameBuilder(PageFormat.a4Portrait);
    renderer.emit(barChart(legend: true), ctx, bounds, outOn);
    final List<FramePrimitive> primsOn = outOn.build().primitives;

    // Legend adds at least one swatch RectPrimitive and one label TextRunPrimitive.
    final int rectsOff = primsOff
        .whereType<RectPrimitive>()
        .where((r) => r.elementId == 'b2')
        .length;
    final int rectsOn = primsOn
        .whereType<RectPrimitive>()
        .where((r) => r.elementId == 'b2')
        .length;
    expect(rectsOn, greaterThan(rectsOff));

    final int textsOff = primsOff.whereType<TextRunPrimitive>().length;
    final int textsOn = primsOn.whereType<TextRunPrimitive>().length;
    expect(textsOn, greaterThan(textsOff));
  });

  // Recorded at b717c17f, before jet_charts_core was used here. The design
  // canvas shows these, so a change here is a change of every canvas golden.
  test('a chart without points draws the recorded placeholder', () {
    expect(
        chartPlaceholdersText(),
        File('${findWorkspaceRoot().path}/packages/jet_print/test/fixtures/'
                'chart_placeholders_b717c17f.txt')
            .readAsStringSync());
  }, testOn: 'vm');

  test('a chart draws its title once', () {
    final Iterable<TextRunPrimitive> titles =
        emit(chart(ChartType.bar).copyWith(title: () => 'Sales'))
            .whereType<TextRunPrimitive>()
            .where((TextRunPrimitive t) => t.lines.first.text == 'Sales');
    expect(titles, hasLength(1));
  });
}
