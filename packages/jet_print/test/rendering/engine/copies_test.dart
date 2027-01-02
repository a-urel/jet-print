// `RenderOptions.copies` (#139, decision 0013): one job, several copies, each
// with its own parameter values.
import 'package:flutter_test/flutter_test.dart';
import 'package:jet_print/jet_print.dart';

import '../support/printed_text.dart';

TextElement _text(String id, String expression, {BoolProperty? visible}) =>
    TextElement(
      id: id,
      bounds: const JetRect(x: 0, y: 0, width: 280, height: 12),
      text: '',
      expression: expression,
      visible: visible ?? const BoolProperty(),
    );

/// Two rows, one per page, a title with the copy's label and a page footer.
ReportDefinition _definition({
  List<ReportElement>? title,
  Watermark? watermark,
  BoolProperty termsVisible = const BoolProperty(),
}) =>
    ReportDefinition(
      name: 'invoice',
      page: const PageFormat(
          width: 300, height: 120, margins: JetEdgeInsets.all(10)),
      parameters: const <ReportParameter>[
        ReportParameter(
            name: 'label', type: JetFieldType.string, defaultValue: 'none'),
      ],
      furniture: PageFurniture(
        watermark: watermark,
        pageFooter: Band(
          id: 'footer',
          type: BandType.pageFooter,
          height: 12,
          elements: <ReportElement>[
            _text('page',
                r'$P{label} + " " + $V{PAGE_NUMBER} + "/" + $V{PAGE_COUNT}'),
          ],
        ),
      ),
      body: ReportBody(
        title: Band(
          id: 'title',
          type: BandType.title,
          height: 12,
          elements: title ?? <ReportElement>[_text('t', r'$P{label}')],
        ),
        summary: Band(
          id: 'terms',
          type: BandType.summary,
          height: 70,
          visible: termsVisible,
          elements: <ReportElement>[_text('s', '"Terms"')],
        ),
        root: DetailScope(id: 'root', children: <ScopeNode>[
          BandNode(Band(
            id: 'd',
            type: BandType.detail,
            height: 30,
            elements: <ReportElement>[_text('row', r'$F{name}')],
          )),
        ]),
      ),
    );

const List<Map<String, Object?>> _rows = <Map<String, Object?>>[
  <String, Object?>{'name': 'first'},
  <String, Object?>{'name': 'second'},
];

List<Map<String, Object?>> _labels(List<String> labels) =>
    <Map<String, Object?>>[
      for (final String l in labels) <String, Object?>{'label': l},
    ];

RenderedReport _render(
  RenderOptions options, {
  ReportDefinition? definition,
  JetDataSource? source,
}) =>
    const JetReportEngine().renderDefinition(
        definition ?? _definition(), source ?? JetInMemoryDataSource(_rows),
        options: options);

/// Counts its opens, and hands out other rows each time.
class _ChangingSource implements JetDataSource {
  final List<Map<String, Object?>> opened = <Map<String, Object?>>[];

  @override
  DataSet open([Map<String, Object?> params = const <String, Object?>{}]) {
    opened.add(params);
    return JetInMemoryDataSource(<Map<String, Object?>>[
      <String, Object?>{
        'name': 'open ${opened.length}',
        'lines': <Map<String, Object?>>[
          <String, Object?>{'v': 1.5},
          <String, Object?>{'v': 2.25},
        ],
      },
    ]).open(params);
  }
}

void main() {
  test('the copies follow one another, each with its label and page numbers',
      () {
    final RenderedReport report =
        _render(RenderOptions(copies: _labels(<String>['Original', 'Copy 1'])));
    expect(report.pageCount, 4);
    expect(<Set<String>>[
      for (int i = 0; i < 4; i++) printedTextOf(report, i)
    ], <Set<String>>[
      <String>{'Original', 'first', 'second', 'Original 1/2'},
      <String>{'Terms', 'Original 2/2'},
      <String>{'Copy 1', 'first', 'second', 'Copy 1 1/2'},
      <String>{'Terms', 'Copy 1 2/2'},
    ]);
    expect(<int>[for (int i = 0; i < 4; i++) report.pageAt(i).index],
        <int>[0, 1, 2, 3]);
    expect(() => report.pageAt(4), throwsRangeError);
  });

  test('a copy lays its values over the shared parameters', () {
    final RenderedReport report = _render(const RenderOptions(
      parameters: <String, Object?>{'label': 'shared'},
      copies: <Map<String, Object?>>[
        <String, Object?>{},
        <String, Object?>{'label': 'own'},
      ],
    ));
    expect(printedTextOf(report, 0), contains('shared'));
    expect(printedTextOf(report, 2), contains('own'));
  });

  test('no copies renders once, as before', () {
    final RenderedReport report = _render(const RenderOptions());
    expect(const RenderOptions().copies, isEmpty);
    expect(report.pageCount, 2);
    expect(printedTextOf(report, 0), contains('none'));
  });

  test('a watermark and a visibility condition read the label', () {
    final RenderedReport report = _render(
      RenderOptions(copies: _labels(<String>['Original', 'Copy 1'])),
      definition: _definition(
        watermark: const Watermark(
            expression: r'IF($P{label} == "Original", "", "COPY")'),
        termsVisible:
            const BoolProperty(expression: r'$P{label} == "Original"'),
      ),
    );
    // Without the terms the copy is a page shorter.
    expect(report.pageCount, 3);
    expect(printedTextOf(report, 0), isNot(contains('COPY')));
    expect(printedTextOf(report, 1), contains('Terms'));
    expect(printedTextOf(report, 2),
        <String>{'COPY', 'Copy 1', 'first', 'second', 'Copy 1 1/1'});
  });

  test('the data is opened once, with the first copy\'s parameters', () {
    final _ChangingSource source = _ChangingSource();
    final RenderedReport report = _render(
      RenderOptions(copies: _labels(<String>['A', 'B', 'C'])),
      source: source,
      definition: _definition(
          title: <ReportElement>[_text('t', r'$P{label}')],
          termsVisible: const BoolProperty(value: false)),
    );
    expect(source.opened, <Map<String, Object?>>[
      <String, Object?>{'label': 'A'},
    ]);
    expect(report.pageCount, 3);
    for (int i = 0; i < 3; i++) {
      expect(printedTextOf(report, i), contains('open 1'));
    }
  });

  test('nested rows are there in every copy', () {
    final RenderedReport report = _render(
      RenderOptions(copies: _labels(<String>['A', 'B'])),
      source: _ChangingSource(),
      definition: ReportDefinition(
        name: 'n',
        page: const PageFormat(
            width: 300, height: 200, margins: JetEdgeInsets.all(10)),
        body: ReportBody(
          summary: Band(
              id: 's',
              type: BandType.summary,
              height: 12,
              elements: <ReportElement>[_text('sum', r'SUM($F{v})')]),
          root: DetailScope(id: 'root', children: <ScopeNode>[
            NestedScope(DetailScope(
                id: 'lines',
                collectionField: 'lines',
                children: <ScopeNode>[
                  BandNode(Band(
                      id: 'l',
                      type: BandType.detail,
                      height: 12,
                      elements: <ReportElement>[_text('v', r'$F{v}')])),
                ])),
          ]),
        ),
      ),
    );
    expect(report.pageCount, 2);
    expect(printedTextOf(report, 0), <String>{'1.5', '2.25', '3.75'});
    expect(printedTextOf(report, 1), printedTextOf(report, 0));
  });

  test('a problem every copy has is reported once', () {
    List<String> messages(int copies) {
      final RenderedReport report = _render(
        RenderOptions(
            copies:
                _labels(<String>[for (int i = 0; i < copies; i++) 'copy $i'])),
        definition: _definition(title: <ReportElement>[
          _text('bad', 'NOPE(1)'),
          _text('bad2', r'$F{name} * 2'),
        ]),
      );
      for (int i = 0; i < report.pageCount; i++) {
        report.pageAt(i);
      }
      return <String>[
        for (final Diagnostic d in report.diagnostics.entries) d.message,
      ];
    }

    expect(messages(1), isNotEmpty);
    expect(messages(3), messages(1));
  });

  test('the PDF holds every copy and pages stay lazy', () async {
    final List<int> seen = <int>[];
    final RenderedReport report = const JetReportEngine().renderDefinition(
      _definition(),
      JetInMemoryDataSource(_rows),
      options: RenderOptions(
        copies: _labels(<String>['Original', 'Copy 1']),
        onElementPrint: (ReportElement e, ElementPrintContext c) {
          if (e.id == 'page') seen.add(c.pageNumber);
          expect(c.pageCount, 2);
          return e;
        },
      ),
    );
    expect(seen, isEmpty);
    report.pageAt(3);
    expect(seen, <int>[2]);
    await const JetReportExporter().toPdf(report);
    expect(seen, <int>[2, 1, 2, 1]);
  });
}
