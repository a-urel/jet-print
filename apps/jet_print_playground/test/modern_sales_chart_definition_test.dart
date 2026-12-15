// Confirms the modern sales-chart sample is the classic one with another look:
// same data structure, same three charts, nothing else changed. Public API
// only.
import 'package:flutter_test/flutter_test.dart';
import 'package:jet_print/jet_print.dart';
import 'package:jet_print_playground/modern_sales_chart_sample.dart';
import 'package:jet_print_playground/sales_chart_sample.dart';

List<ChartElement> _charts(ReportDefinition definition) => <ChartElement>[
      for (final BandNode node
          in definition.body.root.children.whereType<BandNode>())
        ...node.band.elements.whereType<ChartElement>(),
    ];

void main() {
  group('modern sales chart sample', () {
    test('every chart has the modern look, and only the look differs', () {
      final List<ChartElement> classic = _charts(salesChartDefinition());
      final List<ChartElement> modern = _charts(modernSalesChartDefinition());

      expect(classic.map((ChartElement c) => c.look),
          everyElement(ChartLook.classic),
          reason: 'the classic sample is not touched');
      expect(modern, <ChartElement>[
        for (final ChartElement c in classic)
          c.copyWith(look: ChartLook.modern),
      ]);
      expect(modern.map((ChartElement c) => c.chartType),
          <ChartType>[ChartType.bar, ChartType.line, ChartType.pie]);
    });

    test('the heading is a body.title band, not a per-row band', () {
      final Band? title = modernSalesChartDefinition().body.title;
      expect(title?.type, BandType.title);
      expect(title!.elements.whereType<TextElement>().single.text,
          'Monthly Sales');
    });

    test('validate(modernSalesChartDefinition()) reports no warning or error',
        () {
      // Not `isEmpty`: like the classic sample, three per-row bands under one
      // scope give a note of severity info.
      expect(
          validate(modernSalesChartDefinition())
              .where((Diagnostic d) => d.severity != DiagnosticSeverity.info),
          isEmpty);
    });
  });
}
