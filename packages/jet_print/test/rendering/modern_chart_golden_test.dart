// Modern chart golden: the three chart types with `ChartLook.modern`.
//
// The same report as `chart_golden_test.dart`, so the two pairs of images show
// what the look changes. Public API only; `docs/testing.md`, *Goldens*, says
// which host may regenerate them.
@Tags(['golden'])
library;

import 'dart:typed_data';
import 'dart:ui' as ui;

// Deprecated since Flutter 3.47; why it stays: AGENTS.md, Traps.
// ignore: deprecated_member_use
import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jet_print/jet_print.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

ReportDefinition _definition() => const ReportDefinition(
      name: 'Modern Sales Chart',
      page: PageFormat.a4Portrait,
      body: ReportBody(
        root: DetailScope(
          id: 'root',
          children: <ScopeNode>[
            BandNode(Band(
              id: 'title',
              type: BandType.title,
              height: 30,
              elements: <ReportElement>[
                TextElement(
                  id: 'heading',
                  bounds: JetRect(x: 0, y: 4, width: 500, height: 22),
                  text: 'Monthly Sales',
                  style: JetTextStyle(fontSize: 16, weight: JetFontWeight.bold),
                ),
              ],
            )),
            BandNode(Band(
              id: 'barBand',
              type: BandType.detail,
              height: 160,
              elements: <ReportElement>[
                ChartElement(
                  id: 'barChart',
                  bounds: JetRect(x: 0, y: 0, width: 500, height: 155),
                  chartType: ChartType.bar,
                  look: ChartLook.modern,
                  collectionField: 'months',
                  valueExpression: r'$F{revenue}',
                  categoryExpression: r'$F{month}',
                  title: 'Revenue (Bar)',
                  showAxes: true,
                  showValueLabels: true,
                ),
              ],
            )),
            BandNode(Band(
              id: 'lineBand',
              type: BandType.detail,
              height: 160,
              elements: <ReportElement>[
                ChartElement(
                  id: 'lineChart',
                  bounds: JetRect(x: 0, y: 0, width: 500, height: 155),
                  chartType: ChartType.line,
                  look: ChartLook.modern,
                  collectionField: 'months',
                  valueExpression: r'$F{units}',
                  categoryExpression: r'$F{month}',
                  title: 'Units Sold (Line)',
                  showAxes: true,
                ),
              ],
            )),
            BandNode(Band(
              id: 'pieBand',
              type: BandType.detail,
              height: 180,
              elements: <ReportElement>[
                ChartElement(
                  id: 'pieChart',
                  bounds: JetRect(x: 50, y: 0, width: 400, height: 175),
                  chartType: ChartType.pie,
                  look: ChartLook.modern,
                  collectionField: 'months',
                  valueExpression: r'$F{revenue}',
                  categoryExpression: r'$F{month}',
                  title: 'Revenue Share (Pie)',
                  showAxes: false,
                  showValueLabels: true,
                  showLegend: true,
                ),
              ],
            )),
          ],
        ),
      ),
    );

JetDataSource _dataSource() => JetInMemoryDataSource(
      <Map<String, Object?>>[
        <String, Object?>{
          'months': <Map<String, Object?>>[
            <String, Object?>{'month': 'Jan', 'revenue': 1200.0, 'units': 45},
            <String, Object?>{'month': 'Feb', 'revenue': 1800.0, 'units': 62},
            <String, Object?>{'month': 'Mar', 'revenue': 1500.0, 'units': 54},
            <String, Object?>{'month': 'Apr', 'revenue': 2100.0, 'units': 78},
            <String, Object?>{'month': 'May', 'revenue': 1900.0, 'units': 68},
            <String, Object?>{'month': 'Jun', 'revenue': 2400.0, 'units': 88},
          ],
        },
      ],
      fields: const <FieldDef>[
        FieldDef('months', type: JetFieldType.collection, fields: <FieldDef>[
          FieldDef('month', type: JetFieldType.string),
          FieldDef('revenue', type: JetFieldType.double),
          FieldDef('units', type: JetFieldType.integer),
        ]),
      ],
    );

RenderedReport _report() => const JetReportEngine().renderDefinition(
      _definition(),
      _dataSource(),
    );

Future<void> _pump(WidgetTester tester, ThemeMode mode) async {
  await tester.binding.setSurfaceSize(const Size(600, 840));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(ShadApp(
    themeMode: mode,
    localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
      JetPrintLocalizations.delegate,
    ],
    supportedLocales: JetPrintLocalizations.supportedLocales,
    theme: ShadThemeData(
      brightness: Brightness.light,
      colorScheme: const ShadSlateColorScheme.light(),
    ),
    darkTheme: ShadThemeData(
      brightness: Brightness.dark,
      colorScheme: const ShadSlateColorScheme.dark(),
    ),
    home: JetReportPreview(report: _report()),
  ));
  await tester.pumpAndSettle();
}

Future<ui.Image> _decodeUi(Uint8List png) async {
  final ui.Codec codec = await ui.instantiateImageCodec(png);
  return (await codec.getNextFrame()).image;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('modern chart preview light golden', (WidgetTester tester) async {
    await _pump(tester, ThemeMode.light);
    await expectLater(
      find.byType(JetReportPreview),
      matchesGoldenFile('../goldens/modern_chart_preview_light.png'),
    );
  });

  test('modern chart page 1 raster (PNG) export golden', () async {
    final RenderedReport report = _report();
    const JetReportExporter exporter = JetReportExporter();
    final Uint8List png = await exporter.pageToPng(report, 0, scale: 2);
    final ui.Image image = await _decodeUi(png);
    await expectLater(
      image,
      matchesGoldenFile('../goldens/modern_chart_page1_2x.png'),
    );
  }, tags: 'golden');
}
