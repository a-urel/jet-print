// A report prints whatever its patterns say: one that cannot be read leaves the
// value as it is, and in FORMAT() it is an error in that element. Either way the
// rest of the report prints. The designer's preview renders through the same
// engine.
import 'dart:ui' show Locale;

import 'package:flutter_test/flutter_test.dart';
import 'package:jet_print/jet_print.dart';
import 'package:jet_print/src/rendering/engine/rendered_report.dart'
    show frameOf;
import 'package:jet_print/src/rendering/frame/primitive.dart';
import 'package:jet_print/src/rendering/text/text_measurer.dart';

TextElement _text(String id, {required String expression, String? format}) =>
    TextElement(
      id: id,
      bounds: JetRect(x: id == 'next' ? 200 : 0, y: 0, width: 180, height: 18),
      text: '',
      expression: expression,
      format: format,
    );

RenderedReport _render(String pattern, {String? expression}) =>
    const JetReportEngine().renderDefinition(
      ReportDefinition(
        name: 'r',
        page: const PageFormat(
            width: 400, height: 200, margins: JetEdgeInsets.all(10)),
        parameters: const <ReportParameter>[
          ReportParameter(name: 'total', type: JetFieldType.double),
        ],
        furniture: PageFurniture(
          pageFooter: Band(
            id: 'pf',
            type: BandType.pageFooter,
            height: 20,
            elements: <ReportElement>[
              _text('footer', expression: r'$P{total}', format: pattern),
            ],
          ),
        ),
        body: ReportBody(
          root: DetailScope(
            id: 'root',
            children: <ScopeNode>[
              BandNode(Band(
                id: 'd',
                type: BandType.detail,
                height: 24,
                elements: <ReportElement>[
                  _text('value',
                      expression: expression ?? r'$F{amount}',
                      format: expression == null ? pattern : null),
                  _text('next', expression: r'$F{amount}', format: '0.00'),
                ],
              )),
            ],
          ),
        ),
      ),
      JetInMemoryDataSource(<Map<String, Object?>>[
        <String, Object?>{'amount': 1234.5},
      ]),
      options: const RenderOptions(
        locale: Locale('en'),
        parameters: <String, Object?>{'total': 99.5},
      ),
    );

String _shown(RenderedReport report, String id) => frameOf(report.pageAt(0))
    .primitives
    .whereType<TextRunPrimitive>()
    .firstWhere((TextRunPrimitive p) => p.elementId == id)
    .lines
    .map((TextLine l) => l.text)
    .join();

void main() {
  // The last is one intl itself calls malformed: the others are treated alike.
  for (final String pattern in <String>['#,##0.00;-', '#,##0;', '0.0.0']) {
    test('the pattern "$pattern" leaves the value of a text as it is', () {
      final RenderedReport report = _render(pattern);
      expect(_shown(report, 'value'), '1234.5');
      expect(_shown(report, 'next'), '1234.50');
      expect(_shown(report, 'footer'), '99.5');
      expect(report.diagnostics.entries, isEmpty);
    });

    test('the pattern "$pattern" in FORMAT() is an error in that text', () {
      final RenderedReport report =
          _render('0.0', expression: 'FORMAT(\$F{amount}, "$pattern")');
      expect(_shown(report, 'value'), '!ERR');
      expect(_shown(report, 'next'), '1234.50');
      expect(report.diagnostics.entries.single.message,
          'Expression error: FORMAT failed: invalid pattern "$pattern"');
    });
  }
}
