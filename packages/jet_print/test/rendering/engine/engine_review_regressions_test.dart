// Defects that a review of the 2.0.0 engine found, each rendered from a small
// report through the public engine. Every case reads what the pages printed.
import 'package:flutter_test/flutter_test.dart';
import 'package:jet_print/jet_print.dart';

const String _product = r'SUM($F{price} * $F{qty})';

const List<FieldDef> _orderFields = <FieldDef>[
  FieldDef('order', type: JetFieldType.string),
  FieldDef('rate', type: JetFieldType.double),
  FieldDef('lines', type: JetFieldType.collection, fields: <FieldDef>[
    FieldDef('name', type: JetFieldType.string),
    FieldDef('price', type: JetFieldType.double),
    FieldDef('qty', type: JetFieldType.double),
  ]),
];

const List<Map<String, Object?>> _orders = <Map<String, Object?>>[
  <String, Object?>{
    'order': 'x',
    'rate': 2.0,
    'lines': <Map<String, Object?>>[
      <String, Object?>{'name': 'a', 'price': 2.25, 'qty': 3.0},
      <String, Object?>{'name': 'b', 'price': 5.5, 'qty': 2.0},
    ],
  },
];

Band _band(String id, BandType type, String expression,
        {double height = 20, String? visible}) =>
    Band(
      id: id,
      type: type,
      height: height,
      visible: BoolProperty(expression: visible),
      elements: <ReportElement>[
        TextElement(
          id: id,
          bounds: JetRect(x: 0, y: 0, width: 400, height: height),
          text: '',
          expression: expression,
        ),
      ],
    );

ReportDefinition _report({
  required List<ScopeNode> children,
  List<GroupLevel> groups = const <GroupLevel>[],
  PageFurniture furniture = const PageFurniture(),
  Band? summary,
  double bodyHeight = 100,
}) =>
    ReportDefinition(
      name: 'r',
      page: PageFormat(
          width: 420,
          height: bodyHeight + 20,
          margins: const JetEdgeInsets.all(10)),
      furniture: furniture,
      body: ReportBody(
        summary: summary,
        root: DetailScope(id: 'root', groups: groups, children: children),
      ),
    );

ScopeNode _rows(String expression) =>
    BandNode(_band('row', BandType.detail, expression));

final List<ScopeNode> _lines = <ScopeNode>[
  NestedScope(DetailScope(
    id: 'lines',
    collectionField: 'lines',
    children: <ScopeNode>[_rows(r'$F{name}')],
  )),
];

/// The texts of every page, each as `element id: text`.
List<List<String>> _pages(ReportDefinition def, List<Map<String, Object?>> rows,
    {List<FieldDef>? fields}) {
  final Map<int, List<String>> pages = <int, List<String>>{};
  final RenderedReport report = const JetReportEngine().renderDefinition(
    def,
    fields == null
        ? JetInMemoryDataSource(rows)
        : JetInMemoryDataSource(rows, fields: fields),
    options: RenderOptions(
      onElementPrint: (ReportElement e, ElementPrintContext c) {
        if (e is TextElement) {
          (pages[c.pageNumber] ??= <String>[]).add('${e.id}: ${e.text}');
        }
        return e;
      },
    ),
  );
  for (int p = 0; p < report.pageCount; p++) {
    report.pageAt(p);
  }
  return <List<String>>[
    for (int p = 1; p <= report.pageCount; p++) pages[p] ?? <String>[],
  ];
}

void main() {
  group('an aggregate over several fields of a nested list', () {
    final Map<String, ReportDefinition> bands = <String, ReportDefinition>{
      'the summary': _report(
          children: _lines, summary: _band('t', BandType.summary, _product)),
      'a group header': _report(children: _lines, groups: <GroupLevel>[
        GroupLevel(
            id: 'g',
            name: 'g',
            key: r'$F{order}',
            header: _band('t', BandType.groupHeader, _product)),
      ]),
      'a group footer': _report(children: _lines, groups: <GroupLevel>[
        GroupLevel(
            id: 'g',
            name: 'g',
            key: r'$F{order}',
            footer: _band('t', BandType.groupFooter, _product)),
      ]),
      'the page footer': _report(
          children: _lines,
          furniture: PageFurniture(
              pageFooter: _band('t', BandType.pageFooter, _product))),
    };
    for (final MapEntry<String, ReportDefinition> band in bands.entries) {
      test('is the same total in ${band.key}', () {
        expect(_pages(band.value, _orders, fields: _orderFields).single,
            contains('t: 17.75'));
        expect(
            validate(band.value,
                schema: const JetDataSchema(name: 's', fields: _orderFields)),
            isEmpty);
      });
    }

    test('folds a deeper list in the header of a nested group', () {
      final ReportDefinition def = _report(children: <ScopeNode>[
        NestedScope(DetailScope(
          id: 'customers',
          collectionField: 'customers',
          groups: <GroupLevel>[
            GroupLevel(
                id: 'g',
                name: 'g',
                key: r'$F{order}',
                header: _band('t', BandType.groupHeader, _product)),
          ],
          children: <ScopeNode>[_rows(r'$F{order}')],
        )),
      ]);
      expect(
          _pages(def, <Map<String, Object?>>[
            <String, Object?>{'customers': _orders},
          ]).single,
          <String>['t: 17.75', 'row: x']);
    });
  });

  test('an apostrophe in a field name starts no string', () {
    const String sum = r"SUM($F{it's}) + SUM($F{b})";
    final ReportDefinition def = _report(
      children: <ScopeNode>[_rows(r"$F{it's}")],
      summary: _band('s', BandType.summary, sum),
      furniture:
          PageFurniture(pageFooter: _band('p', BandType.pageFooter, sum)),
    );
    expect(
        _pages(def, <Map<String, Object?>>[
          <String, Object?>{"it's": 1.25, 'b': 2},
        ]).single,
        containsAll(<String>['s: 3.25', 'p: 3.25']));
  });

  test('a barcode encodes the digits of a whole double that a text prints', () {
    // On the web both are the same number.
    final List<String> data = <String>[];
    const JetReportEngine().renderDefinition(
      _report(children: const <ScopeNode>[
        BandNode(Band(
          id: 'row',
          type: BandType.detail,
          height: 40,
          elements: <ReportElement>[
            BarcodeElement(
              id: 'code',
              bounds: JetRect(x: 0, y: 0, width: 200, height: 40),
              symbology: BarcodeSymbology.ean8,
              data: '',
              dataField: 'v',
            ),
          ],
        )),
      ]),
      JetInMemoryDataSource(const <Map<String, Object?>>[
        <String, Object?>{'v': 96385074.0},
      ]),
      options: RenderOptions(
        onElementPrint: (ReportElement e, ElementPrintContext c) {
          data.add((e as BarcodeElement).data);
          return e;
        },
      ),
    ).pageAt(0);
    expect(data, <String>['96385074']);
  });

  group('a root group whose header is hidden', () {
    List<Map<String, Object?>> rows(String customers) => <Map<String, Object?>>[
          for (final (int i, String c) in customers.split('').indexed)
            <String, Object?>{'c': c, 'n': '$c$i', 'amount': 10.25},
        ];
    ReportDefinition def({bool reprint = false, bool keep = false}) => _report(
          children: <ScopeNode>[_rows(r'$F{n}')],
          groups: <GroupLevel>[
            GroupLevel(
              id: 'g',
              name: 'g',
              key: r'$F{c}',
              reprintHeaderOnEachPage: reprint,
              keepTogether: keep,
              header: _band('h', BandType.groupHeader,
                  r'CONCAT($F{c}, " ", SUM($F{amount}))',
                  visible: r'$F{c} != "-"'),
            ),
          ],
        );

    test('does not get the previous group\'s header on its next page', () {
      expect(_pages(def(reprint: true), rows('AA-----')), <List<String>>[
        <String>['h: A 20.5', 'row: A0', 'row: A1', 'row: -2', 'row: -3'],
        <String>['row: -4', 'row: -5', 'row: -6'],
      ]);
    });

    test('is no part of the previous group that is kept together', () {
      // A is three bands, and two are left on page 1 after B.
      expect(_pages(def(keep: true), rows('BBAA-----')), <List<String>>[
        <String>['h: B 20.5', 'row: B0', 'row: B1'],
        <String>['h: A 20.5', 'row: A2', 'row: A3', 'row: -4', 'row: -5'],
        <String>['row: -6', 'row: -7', 'row: -8'],
      ]);
    });
  });

  test('no page holds only the headers that it repeats', () {
    // The repeated header and the next one do not fit together, on any page.
    final ReportDefinition def = _report(
      bodyHeight: 80,
      children: <ScopeNode>[_rows(r'$F{n}')],
      groups: <GroupLevel>[
        GroupLevel(
            id: 'a',
            name: 'a',
            key: r'$F{a}',
            reprintHeaderOnEachPage: true,
            header: _band('a', BandType.groupHeader, r'$F{a}', height: 50)),
        GroupLevel(
            id: 'b',
            name: 'b',
            key: r'$F{b}',
            startNewPage: true,
            header: _band('b', BandType.groupHeader, r'$F{b}', height: 40)),
      ],
    );
    expect(
        _pages(def, const <Map<String, Object?>>[
          <String, Object?>{'a': 'A', 'b': 'B1', 'n': '1'},
          <String, Object?>{'a': 'A', 'b': 'B2', 'n': '2'},
        ]).skip(1),
        <List<String>>[
          <String>['a: A', 'b: B1'],
          <String>['a: A', 'row: 1'],
          <String>['a: A', 'b: B2'],
          <String>['a: A', 'row: 2'],
        ]);
  });
}
