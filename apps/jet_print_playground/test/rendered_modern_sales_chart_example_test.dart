// Renders the modern sales-chart sample through the public engine: one page,
// each title and month printed, and nothing left out for lack of room.
import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_test/flutter_test.dart';
import 'package:jet_print/jet_print.dart';
import 'package:jet_print/src/rendering/engine/rendered_report.dart'
    show frameOf;
import 'package:jet_print/src/rendering/frame/primitive.dart'
    show TextRunPrimitive;
import 'package:jet_print/src/rendering/text/text_measurer.dart' show TextLine;
import 'package:jet_print_playground/rendered_modern_sales_chart_example.dart';
import 'package:jet_print_playground/sales_chart_sample.dart';

/// Every text run's joined text, across every page's primitives.
List<String> _allRunTexts(RenderedReport r) => <String>[
      for (int i = 0; i < r.pageCount; i++)
        for (final TextRunPrimitive p
            in frameOf(r.pageAt(i)).primitives.whereType<TextRunPrimitive>())
          p.lines.map((TextLine l) => l.text).join(),
    ];

void main() {
  group('rendered modern sales chart example', () {
    test('one page with every title, month and value', () {
      final RenderedReport report = renderModernSalesChartDefinition();
      expect(report.pageCount, 1);

      final List<String> texts = _allRunTexts(report);
      for (final String title in <String>[
        'Monthly Sales',
        'Revenue (Bar)',
        'Units Sold (Line)',
        'Revenue Share (Pie)',
      ]) {
        expect(texts.where((String t) => t == title), hasLength(1),
            reason: title);
      }
      for (final String month in <String>[
        'Jan',
        'Feb',
        'Mar',
        'Apr',
        'May',
        'Jun',
      ]) {
        // Under the bars and under the line; the pie names no slice.
        expect(texts.where((String t) => t == month).length,
            greaterThanOrEqualTo(2),
            reason: month);
      }
    });

    test('renders without a diagnostic: every text has room', () {
      final RenderedReport report = renderModernSalesChartDefinition();
      _allRunTexts(report); // builds every page
      expect(report.diagnostics.entries, isEmpty);
    });

    test('the render locale sets the decimal separator', () {
      final JetDataSource source =
          JetInMemoryDataSource(const <Map<String, Object?>>[
        <String, Object?>{
          'months': <Map<String, Object?>>[
            <String, Object?>{'month': 'Jan', 'revenue': 1.25, 'units': 4},
            <String, Object?>{'month': 'Feb', 'revenue': 2.75, 'units': 6},
          ],
        },
      ], fields: salesChartSchema.fields);
      List<String> texts(Locale locale) => _allRunTexts(
          renderModernSalesChartDefinition(source: source, locale: locale));

      expect(texts(const Locale('en')), contains('1.25'));
      expect(texts(const Locale('tr')), contains('1,25'));
      expect(texts(const Locale('tr')), isNot(contains('1.25')));
    });
  });
}
