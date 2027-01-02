// The two checks issue #139 asks for: a VAT breakdown per rate, and Turkish
// letters that can be read back out of the PDF.
@TestOn('vm')
library;

import 'dart:ui' show Locale;

import 'package:flutter_test/flutter_test.dart';
import 'package:jet_print/jet_print.dart';

import '../support/printed_text.dart';
import 'support/pdf_inspector.dart';

TextElement _t(String id, String expression, {double x = 0, String? format}) =>
    TextElement(
        id: id,
        bounds: JetRect(x: x, y: 0, width: 90, height: 12),
        text: '',
        expression: expression,
        format: format);

Band _band(String id, BandType type, List<ReportElement> elements) =>
    Band(id: id, type: type, height: 14, elements: elements);

/// One invoice: three lines over two rates, and the breakdown its host sends.
final List<Map<String, Object?>> _invoice = <Map<String, Object?>>[
  <String, Object?>{
    'no': 'A-1',
    'lines': <Map<String, Object?>>[
      <String, Object?>{'item': 'Kağıt', 'net': 100.5, 'rate': 20},
      <String, Object?>{'item': 'Ekmek', 'net': 50.25, 'rate': 1},
      <String, Object?>{'item': 'Defter', 'net': 200.25, 'rate': 20},
    ],
    'vat': <Map<String, Object?>>[
      <String, Object?>{'vatRate': 1, 'base': 50.25, 'tax': 0.5025},
      <String, Object?>{'vatRate': 20, 'base': 300.75, 'tax': 60.15},
    ],
  },
];

RenderedReport _render(ReportBody body, {Locale locale = const Locale('en')}) =>
    const JetReportEngine().renderDefinition(
      ReportDefinition(
        name: 'invoice',
        page: const PageFormat(
            width: 400, height: 300, margins: JetEdgeInsets.all(10)),
        body: body,
      ),
      JetInMemoryDataSource(_invoice),
      options: RenderOptions(locale: locale),
    );

final ScopeNode _lines = NestedScope(DetailScope(
  id: 'lines',
  collectionField: 'lines',
  children: <ScopeNode>[
    BandNode(_band('line', BandType.detail, <ReportElement>[
      _t('item', r'$F{item}'),
    ])),
  ],
));

void main() {
  group('VAT breakdown per rate', () {
    test('the summary band totals a nested breakdown', () {
      final RenderedReport report = _render(ReportBody(
        summary: _band('s', BandType.summary, <ReportElement>[
          _t('base', r'SUM($F{base})', format: '#,##0.00'),
          _t('tax', r'SUM($F{tax})', x: 100, format: '#,##0.00'),
          _t('rates', r'COUNT($F{vatRate})', x: 200, format: '0'),
        ]),
        root: DetailScope(id: 'root', children: <ScopeNode>[_lines]),
      ));
      expect(report.diagnostics.entries, isEmpty);
      expect(printedTextOf(report, 0),
          <String>{'Kağıt', 'Ekmek', 'Defter', '351.00', '60.65', '2'});
    });

    test('a list after the lines prints one row per rate', () {
      final RenderedReport report = _render(ReportBody(
        summary: _band('s', BandType.summary, <ReportElement>[
          _t('tax', r'SUM($F{tax})', format: '0.00'),
        ]),
        root: DetailScope(id: 'root', children: <ScopeNode>[
          _lines,
          NestedScope(DetailScope(
            id: 'vat',
            collectionField: 'vat',
            children: <ScopeNode>[
              BandNode(_band('rate', BandType.detail, <ReportElement>[
                _t('r', r'"VAT " + FORMAT($F{vatRate}, "0") + "%"'),
                _t('b', r'$F{base}', x: 100, format: '0.00'),
                _t('a', r'$F{tax}', x: 200, format: '0.00'),
              ])),
            ],
          )),
        ]),
      ));
      expect(report.diagnostics.entries, isEmpty);
      expect(printedTextOf(report, 0).toList(), <String>[
        'Kağıt', 'Ekmek', 'Defter', //
        'VAT 1%', '50.25', '0.50', //
        'VAT 20%', '300.75', '60.15', //
        '60.65',
      ]);
    });

    test('a crosstab after the lines groups them by rate itself', () {
      final RenderedReport report = _render(ReportBody(
        root: DetailScope(id: 'root', children: <ScopeNode>[
          _lines,
          const CrosstabNode(Crosstab(
            id: 'ct',
            collectionField: 'lines',
            rowGroups: <CrosstabGroup>[
              CrosstabGroup(id: 'rate', name: 'rate', expression: r'$F{rate}'),
            ],
            columnGroups: <CrosstabGroup>[
              CrosstabGroup(id: 'all', name: 'all', expression: '"Base"'),
            ],
            measures: <CrosstabMeasure>[
              CrosstabMeasure(
                  id: 'net',
                  name: 'net',
                  aggregate: JetCalculation.sum,
                  expression: r'$F{net}',
                  format: '0.00'),
            ],
          )),
        ]),
      ));
      expect(report.diagnostics.entries, isEmpty);
      expect(printedTextOf(report, 0),
          containsAll(<String>['50.25', '300.75', '351.00']));
    });
  });

  test('Turkish letters read back out of the PDF, in every default face',
      () async {
    const String lower = 'ğüşıöç çığ';
    const String upper = 'ĞÜŞİÖÇ IĞDIR';
    final List<JetTextStyle> styles = <JetTextStyle>[
      for (final JetFontWeight w in <JetFontWeight>[
        JetFontWeight.normal,
        JetFontWeight.bold
      ])
        for (final bool italic in <bool>[false, true])
          JetTextStyle(weight: w, italic: italic),
    ];
    for (final JetTextStyle style in styles) {
      final RenderedReport report = _render(ReportBody(
        title: _band('t', BandType.title, <ReportElement>[
          TextElement(
              id: 'l',
              bounds: const JetRect(x: 0, y: 0, width: 180, height: 14),
              text: lower,
              style: style),
          TextElement(
              id: 'u',
              bounds: const JetRect(x: 190, y: 0, width: 180, height: 14),
              text: upper,
              style: style),
        ]),
        root: const DetailScope(id: 'root'),
      ));
      expect(
          PdfInspector(await const JetReportExporter().toPdf(report)).allText,
          <String>{lower, upper},
          reason: '$style');
    }
  });

  test('the casing functions follow Turkish in the PDF too', () async {
    final RenderedReport report = _render(
      ReportBody(
        title: _band('t', BandType.title, <ReportElement>[
          _t('u', 'UPPER("ışık izi")'),
          _t('l', 'LOWER("IŞIK İZİ")', x: 100),
        ]),
        root: const DetailScope(id: 'root'),
      ),
      locale: const Locale('tr'),
    );
    expect(PdfInspector(await const JetReportExporter().toPdf(report)).allText,
        <String>{'IŞIK İZİ', 'ışık izi'});
  });
}
