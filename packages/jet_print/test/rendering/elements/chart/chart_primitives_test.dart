// A chart with data: laid out by jet_charts_core, drawn as frame
// primitives.
import 'dart:math' as math;
import 'dart:ui' show Locale;

import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:jet_print/src/data/in_memory_data_source.dart';
import 'package:jet_print/src/data/jet_data_source.dart';
import 'package:jet_print/src/domain/band.dart';
import 'package:jet_print/src/domain/detail_scope.dart';
import 'package:jet_print/src/domain/elements/chart_element.dart';
import 'package:jet_print/src/domain/geometry.dart';
import 'package:jet_print/src/domain/page_format.dart';
import 'package:jet_print/src/domain/report_band.dart';
import 'package:jet_print/src/domain/report_definition.dart';
import 'package:jet_print/src/domain/report_element.dart';
import 'package:jet_print/src/domain/styles/color.dart';
import 'package:jet_print/src/domain/styles/text_style.dart';
import 'package:jet_print/src/rendering/elements/chart/chart_primitives.dart';
import 'package:jet_print/src/rendering/elements/renderers/chart_element_renderer.dart';
import 'package:jet_print/src/rendering/engine/jet_report_engine.dart';
import 'package:jet_print/src/rendering/engine/render_options.dart';
import 'package:jet_print/src/rendering/engine/rendered_report.dart';
import 'package:jet_print/src/rendering/fill/report_diagnostics.dart';
import 'package:jet_print/src/rendering/fill/report_filler.dart';
import 'package:jet_print/src/rendering/frame/primitive.dart';
import 'package:jet_print/src/rendering/layout/report_layouter.dart';
import 'package:jet_print/src/rendering/text/font_registry.dart';
import 'package:jet_print/src/rendering/text/metrics_text_measurer.dart';
import 'package:jet_print/src/rendering/text/text_measurer.dart';

const JetRect _box = JetRect(x: 30, y: 50, width: 300, height: 160);
const JetColor _blue = JetColor(0xFF4F8DF7);

const List<ChartPoint> _points = <ChartPoint>[
  ChartPoint('Jan', 10),
  ChartPoint('Feb', 25),
  ChartPoint('Mar', 15),
];

ChartElement _chart({
  ChartType type = ChartType.bar,
  List<ChartPoint> points = _points,
  JetRect bounds = _box,
  String? title = 'Sales',
  bool labels = true,
  bool legend = false,
  bool axes = true,
}) =>
    ChartElement(
      id: 'c',
      bounds: bounds,
      chartType: type,
      collectionField: 'items',
      valueExpression: r'$F{v}',
      categoryExpression: r'$F{n}',
      title: title,
      showValueLabels: labels,
      showLegend: legend,
      showAxes: axes,
      seriesColor: _blue,
      points: points,
    );

final TextMeasurer _measurer =
    MetricsTextMeasurer(FontRegistry()..registerDefault());

List<FramePrimitive> _draw(ChartElement el,
        {JetRect? bounds,
        TextMeasurer? measurer,
        void Function(String)? onWarning}) =>
    chartPrimitives(el,
        bounds: bounds ?? el.bounds,
        measurer: measurer ?? _measurer,
        palette: kChartPalette,
        onWarning: onWarning);

List<String> _texts(Iterable<FramePrimitive> primitives) => <String>[
      for (final TextRunPrimitive t in primitives.whereType<TextRunPrimitive>())
        t.lines.map((TextLine l) => l.text).join(' '),
    ];

ReportDefinition _definition(JetRect bounds, bool labels, String? title) =>
    ReportDefinition(
      name: 'chart',
      page: const PageFormat(
          width: 400, height: 300, margins: JetEdgeInsets.all(10)),
      body: ReportBody(
        root: DetailScope(
          id: 'root',
          children: <ScopeNode>[
            BandNode(Band(
              id: 'b',
              type: BandType.detail,
              height: bounds.y + bounds.height,
              elements: <ReportElement>[
                _chart(
                    bounds: bounds,
                    labels: labels,
                    title: title,
                    points: const <ChartPoint>[]),
              ],
            )),
          ],
        ),
      ),
    );

/// [charts] records, each with the same chart of [rows].
JetDataSource _source(List<(String, double)> rows, {int charts = 1}) =>
    JetInMemoryDataSource(<Map<String, Object?>>[
      for (int i = 0; i < charts; i++)
        <String, Object?>{
          'items': <Map<String, Object?>>[
            for (final (String n, double v) in rows)
              <String, Object?>{'n': n, 'v': v},
          ],
        },
    ]);

RenderedReport _report(List<(String, double)> rows,
        {JetRect bounds = _box,
        bool labels = true,
        Locale locale = const Locale('en')}) =>
    const JetReportEngine().renderDefinition(
      _definition(bounds, labels, null),
      _source(rows),
      options: RenderOptions(locale: locale),
    );

/// The area a primitive can paint: its clip, else the box around its bounds
/// turned about their centre.
JetRect _extent(FramePrimitive p) {
  if (p.clip case final JetRect clip?) return clip;
  final double w = p.bounds.width, h = p.bounds.height;
  final double c = math.cos(p.rotation).abs(), s = math.sin(p.rotation).abs();
  final double width = w * c + h * s, height = w * s + h * c;
  return JetRect(
      x: p.bounds.x + (w - width) / 2,
      y: p.bounds.y + (h - height) / 2,
      width: width,
      height: height);
}

/// Every coordinate of [p], its clip and its path included.
List<double> _numbers(FramePrimitive p) => <double>[
      for (final JetRect r in <JetRect>[
        p.bounds,
        if (p.clip case final JetRect clip?) clip,
      ]) ...<double>[r.x, r.y, r.width, r.height],
      if (p is PathPrimitive)
        for (final PathCommand c in p.commands)
          ...switch (c) {
            MoveTo() => <double>[c.to.dx, c.to.dy],
            LineTo() => <double>[c.to.dx, c.to.dy],
            ArcTo() => <double>[
                c.center.dx,
                c.center.dy,
                c.radius,
                c.startAngle,
                c.sweepAngle,
              ],
            ClosePath() => const <double>[],
          },
    ];

class _CountingMeasurer implements TextMeasurer {
  int calls = 0;
  final Set<(String, JetTextStyle)> distinct = <(String, JetTextStyle)>{};

  @override
  MeasuredText measure(String text, JetTextStyle style, {double? maxWidth}) {
    calls++;
    distinct.add((text, style));
    return _measurer.measure(text, style, maxWidth: maxWidth);
  }
}

void main() {
  test('draws the title, the categories and the values, tagged with the id',
      () {
    final List<FramePrimitive> drawn = _draw(_chart());
    expect(_texts(drawn),
        containsAll(<String>['Sales', 'Jan', 'Feb', 'Mar', '25']));
    expect(drawn.map((FramePrimitive p) => p.elementId).toSet(), <String>{'c'});
  });

  group('locale', () {
    const List<(String, double)> rows = <(String, double)>[
      ('a', 0.12),
      ('b', 0.37),
    ];

    test('decimals follow the render locale', () {
      final List<String> texts = _texts(
          frameOf(_report(rows, locale: const Locale('tr')).pageAt(0))
              .primitives);
      expect(texts, containsAll(<String>['0,12', '0,37']));
      expect(texts.where((String t) => t.contains('0.1')), isEmpty);
    });

    test('a page built after render returns still uses the locale', () {
      final RenderedReport report = _report(rows, locale: const Locale('tr'));
      final List<String> texts = Intl.withLocale(
              'en_US', () => _texts(frameOf(report.pageAt(0)).primitives))
          as List<String>;
      expect(texts, containsAll(<String>['0,12', '0,37']));
    });

    test('a locale intl does not know falls back to English separators', () {
      expect(NumberFormat.localeExists('ku'), isFalse);
      final List<String> texts = _texts(
          frameOf(_report(rows, locale: const Locale('ku')).pageAt(0))
              .primitives);
      expect(texts, containsAll(<String>['0.12', '0.37']));
    });
  });

  test('zero, 10x10, NaN and negative sizes do not throw', () {
    for (final ChartType type in ChartType.values) {
      for (final (double w, double h) in <(double, double)>[
        (0, 100),
        (100, 0),
        (-5, 100),
        (100, -5),
        (double.nan, 100),
        (100, double.infinity),
      ]) {
        expect(
            _draw(_chart(type: type),
                bounds: JetRect(x: 0, y: 0, width: w, height: h)),
            isEmpty,
            reason: '$type $w x $h');
      }
      _draw(_chart(type: type, legend: true),
          bounds: const JetRect(x: 0, y: 0, width: 10, height: 10));
    }
  });

  test('values that are not finite draw nothing that is not finite', () {
    for (final ChartType type in ChartType.values) {
      final List<FramePrimitive> drawn =
          _draw(_chart(type: type, points: const <ChartPoint>[
        ChartPoint('a', double.nan),
        ChartPoint('b', double.infinity),
        ChartPoint('c', 3),
      ]));
      expect(drawn, isNotEmpty);
      for (final FramePrimitive p in drawn) {
        expect(_numbers(p).where((double v) => !v.isFinite), isEmpty,
            reason: '$type $p');
      }
    }
  });

  // Regression (#63, #68): such a maximum once threw, or never ended, while the
  // axis was scaled.
  test('extreme finite values end, and draw nothing that is not finite', () {
    for (final ChartType type in ChartType.values) {
      for (final double extreme in <double>[
        double.maxFinite,
        double.maxFinite / 3,
        -double.maxFinite,
        double.minPositive,
        1e-320,
      ]) {
        final List<FramePrimitive> drawn = _draw(_chart(
            type: type,
            points: <ChartPoint>[
              const ChartPoint('a', 1),
              ChartPoint('b', extreme)
            ]));
        expect(drawn.length, lessThan(200), reason: '$type $extreme');
        for (final FramePrimitive p in drawn) {
          expect(_numbers(p).where((double v) => !v.isFinite), isEmpty,
              reason: '$type $extreme $p');
        }
      }
    }
  });

  test('a pie splits the circle by value and closes every slice', () {
    final List<PathPrimitive> slices = _draw(_chart(
            type: ChartType.pie,
            points: const <ChartPoint>[ChartPoint('a', 1), ChartPoint('b', 3)]))
        .whereType<PathPrimitive>()
        .where((PathPrimitive p) => kChartPalette.contains(p.fill))
        .toList();
    expect(slices, hasLength(2));
    final List<double> sweeps = <double>[
      for (final PathPrimitive p in slices)
        p.commands.whereType<ArcTo>().single.sweepAngle,
    ];
    expect(sweeps[0] + sweeps[1], closeTo(2 * math.pi, 1e-6));
    expect(sweeps[1], closeTo(3 * sweeps[0], 1e-6));
    expect(slices.map((PathPrimitive p) => p.commands.last),
        everyElement(isA<ClosePath>()));
  });

  for (final int count in <int>[40, 100]) {
    test('$count long categories stay inside the element', () {
      for (final ChartType type in ChartType.values) {
        final List<FramePrimitive> drawn = _draw(_chart(
          type: type,
          legend: true,
          points: <ChartPoint>[
            for (int i = 0; i < count; i++)
              ChartPoint('A rather long category $i', 10.0 + i % 7),
          ],
        ));
        expect(drawn, isNotEmpty);
        for (final FramePrimitive p in drawn) {
          final JetRect r = _extent(p);
          expect(r.x, greaterThanOrEqualTo(_box.x - 0.01), reason: '$p');
          expect(r.y, greaterThanOrEqualTo(_box.y - 0.01), reason: '$p');
          expect(r.x + r.width, lessThanOrEqualTo(_box.x + _box.width + 0.01),
              reason: '$p');
          expect(r.y + r.height, lessThanOrEqualTo(_box.y + _box.height + 0.01),
              reason: '$p');
        }
      }
    });
  }

  test('a watermark and a shape behind a chart stay visible', () {
    for (final ChartType type in ChartType.values) {
      for (final FramePrimitive p in _draw(_chart(type: type, axes: false))) {
        final JetColor? fill = switch (p) {
          RectPrimitive() => p.fill,
          PathPrimitive() => p.fill,
          _ => null,
        };
        if (fill == null) continue;
        expect(
            p.bounds.width >= _box.width - 1 &&
                p.bounds.height >= _box.height - 1,
            isFalse,
            reason: '$type fills the element: $p');
      }
    }
  });

  group('warnings', () {
    List<Diagnostic> chartWarnings(RenderedReport report) =>
        report.diagnostics.entries
            .where((Diagnostic d) => d.message.startsWith('Chart:'))
            .toList();

    test('a title or value label without room is reported once', () {
      final ReportDefinition definition = _definition(
          const JetRect(x: 0, y: 0, width: 80, height: 40),
          true,
          'A title far too long for a chart of this size');
      const List<(String, double)> rows = <(String, double)>[
        ('a', 10),
        ('b', 20),
        ('c', 30),
      ];
      final FillResult fill =
          ReportFiller().fillDefinition(definition, _source(rows, charts: 2));
      final LazyLayout layout = ReportLayouter(measurer: _measurer)
          .layoutLazyDefinition(definition, fill.report);
      expect(layout.pageCount, 1, reason: 'fixture sanity: both on one page');
      // Two records draw the chart twice, and the page is built twice.
      layout.buildPage(0);
      layout.buildPage(0);
      final Diagnostic warning = layout.diagnostics.entries.single;
      expect(warning.severity, DiagnosticSeverity.warning);
      expect(warning.elementId, 'c');
      expect(
          warning.message, 'Chart: some texts did not fit and were left out');
    });

    test('records that lose different numbers of texts share one warning', () {
      List<String> drawn(List<(String, double)> rows) {
        final List<String> warnings = <String>[];
        _draw(
            _chart(
                title: 'A title far too long for a chart of this size',
                labels: true,
                points: <ChartPoint>[
                  for (final (String label, double value) in rows)
                    ChartPoint(label, value),
                ]),
            bounds: const JetRect(x: 0, y: 0, width: 80, height: 40),
            onWarning: warnings.add);
        return warnings;
      }

      // One text is missing here and several there; the words are the same, so
      // the report keeps a single warning for the element.
      expect(drawn(const <(String, double)>[('a', 10)]),
          <String>['Chart: some texts did not fit and were left out']);
      expect(
          drawn(<(String, double)>[
            for (int i = 0; i < 12; i++) ('c$i', 1000.0 + i),
          ]),
          <String>['Chart: some texts did not fit and were left out']);
    });

    test('thinned category labels alone are not reported', () {
      final RenderedReport report = _report(
        <(String, double)>[
          for (int i = 0; i < 100; i++) ('A long category $i', i.toDouble()),
        ],
        labels: false,
      );
      final List<String> texts = _texts(frameOf(report.pageAt(0)).primitives);
      expect(texts.where((String t) => t.contains('category')).length,
          lessThan(100),
          reason: 'fixture sanity: some labels are thinned');
      expect(chartWarnings(report), isEmpty);
    });

    test('a chart whose texts all fit is not reported', () {
      final List<String> warnings = <String>[];
      _draw(_chart(), onWarning: warnings.add);
      expect(warnings, isEmpty);
    });
  });

  group('value axis', () {
    List<ChartPoint> points(List<double> values) => <ChartPoint>[
          for (final (int i, double v) in values.indexed)
            ChartPoint(String.fromCharCode(0x61 + i), v),
        ];
    List<FramePrimitive> draw(ChartType type, List<double> values) => _draw(
        _chart(type: type, points: points(values), title: null, labels: false));
    List<double> barHeights(List<FramePrimitive> primitives) => <double>[
          for (final FramePrimitive p in primitives)
            if (switch (p) {
              RectPrimitive() => p.fill == _blue,
              PathPrimitive() => p.fill == _blue,
              _ => false,
            })
              p.bounds.height,
        ];

    for (final double sign in <double>[1, -1]) {
      test('bars close together keep their proportions, sign $sign', () {
        final List<FramePrimitive> drawn = draw(
            ChartType.bar, <double>[2100 * sign, 2200 * sign, 2400 * sign]);
        expect(_texts(drawn), contains('0'));
        final List<double> heights = barHeights(drawn);
        expect(heights, hasLength(3));
        expect(heights[2] / heights[0], closeTo(2400 / 2100, 0.01));
      });
    }

    test('bars of both signs still reach below zero', () {
      final List<String> texts =
          _texts(draw(ChartType.bar, <double>[2400, -2100]));
      expect(texts, containsAll(<String>['0', '-2000', '2000']));
    });

    test('bars that are all zero keep the axis from 0 to 1', () {
      final List<String> texts = _texts(draw(ChartType.bar, <double>[0, 0]));
      expect(texts, containsAll(<String>['0', '1']));
      expect(texts, isNot(contains('1.2')));
    });

    test('a line may start above zero', () {
      expect(_texts(draw(ChartType.line, <double>[2100, 2200, 2400])),
          isNot(contains('0')));
    });
  });

  test('a negative bar goes below the zero line', () {
    final List<FramePrimitive> bars = _draw(_chart(points: const <ChartPoint>[
      ChartPoint('up', 10),
      ChartPoint('down', -10),
    ]))
        .where((FramePrimitive p) => switch (p) {
              RectPrimitive() => p.fill == _blue,
              PathPrimitive() => p.fill == _blue,
              _ => false,
            })
        .toList();
    expect(bars, hasLength(2));
    expect(bars[1].bounds.y,
        closeTo(bars[0].bounds.y + bars[0].bounds.height, 0.01));
    expect(bars[1].bounds.height, greaterThan(1));
  });

  test('every text run was measured with the report font', () {
    for (final ChartType type in ChartType.values) {
      final Iterable<TextRunPrimitive> runs =
          _draw(_chart(type: type, legend: true)).whereType<TextRunPrimitive>();
      expect(runs, isNotEmpty);
      for (final TextRunPrimitive t in runs) {
        expect(t.fontFamily, FontRegistry.defaultFamily);
        expect(t.style.fontFamily, FontRegistry.defaultFamily);
      }
    }
  });

  test('1000 points ask the engine for each distinct text and style once', () {
    final _CountingMeasurer counting = _CountingMeasurer();
    _draw(
        _chart(points: <ChartPoint>[
          for (int i = 0; i < 1000; i++) ChartPoint('C$i', (i % 10).toDouble()),
        ]),
        measurer: counting);
    expect(counting.calls, greaterThan(1000));
    expect(counting.calls, counting.distinct.length);
  });

  test('lines and slices are stroked with round joins', () {
    for (final ChartType type in <ChartType>[ChartType.line, ChartType.pie]) {
      final Iterable<PathPrimitive> stroked = _draw(_chart(type: type))
          .whereType<PathPrimitive>()
          .where((PathPrimitive p) => p.stroke != null);
      expect(stroked, isNotEmpty);
      expect(stroked.every((PathPrimitive p) => p.roundJoin), isTrue);
    }
  });
}
