// A group header shows its own group's totals (decision 0012).
//
// Every case renders through the public engine and reads what each page printed
// from `onElementPrint`. Values carry a fractional part on purpose: on the web a
// whole double has no `.0`.
import 'package:flutter_test/flutter_test.dart';
import 'package:jet_print/jet_print.dart';

TextElement _text(String id, String expression,
        {double y = 0,
        double width = 400,
        String? format,
        BoolProperty visible = const BoolProperty()}) =>
    TextElement(
      id: id,
      bounds: JetRect(x: 0, y: y, width: width, height: 10),
      text: '',
      expression: expression,
      format: format,
      visible: visible,
    );

Band _band(String id, BandType type, List<ReportElement> elements,
        {double height = 20, BoolProperty visible = const BoolProperty()}) =>
    Band(
        id: id,
        type: type,
        height: height,
        elements: elements,
        visible: visible);

GroupLevel _group(
  String id,
  String field, {
  List<ReportElement>? header,
  List<ReportElement>? footer,
  BoolProperty headerVisible = const BoolProperty(),
  double headerHeight = 20,
  bool reprint = false,
  bool keepTogether = false,
}) =>
    GroupLevel(
      id: id,
      name: 'Group $id',
      key: '\$F{$field}',
      reprintHeaderOnEachPage: reprint,
      keepTogether: keepTogether,
      header: header == null
          ? null
          : _band('$id.h', BandType.groupHeader, header,
              visible: headerVisible, height: headerHeight),
      footer:
          footer == null ? null : _band('$id.f', BandType.groupFooter, footer),
    );

ReportDefinition _report(
  List<GroupLevel> groups, {
  List<ScopeNode>? children,
  List<ReportVariable> variables = const <ReportVariable>[],
  PageFormat page =
      const PageFormat(width: 500, height: 800, margins: JetEdgeInsets.all(10)),
}) =>
    ReportDefinition(
      name: 'mizan',
      page: page,
      variables: variables,
      body: ReportBody(
        root: DetailScope(
          id: 'root',
          groups: groups,
          children: children ??
              <ScopeNode>[
                BandNode(_band('d', BandType.detail,
                    <ReportElement>[_text('d.v', r'$F{v}')])),
              ],
        ),
      ),
    );

const List<FieldDef> _fields = <FieldDef>[
  FieldDef('a', type: JetFieldType.string),
  FieldDef('b', type: JetFieldType.string),
  FieldDef('v', type: JetFieldType.double),
];

List<Map<String, Object?>> _rows(List<(String, String, num)> rows) =>
    <Map<String, Object?>>[
      for (final (String a, String b, num v) in rows)
        <String, Object?>{'a': a, 'b': b, 'v': v},
    ];

final List<Map<String, Object?>> _data = _rows(<(String, String, num)>[
  ('100', '100.1', 1.5),
  ('100', '100.1', 2),
  ('100', '100.2', 4),
  ('200', '200.1', 10.25),
]);

/// Everything printed, in page order: (page, element id, text).
({List<(int, String, String)> printed, List<Diagnostic> diagnostics}) _print(
  ReportDefinition def,
  List<Map<String, Object?>> rows, {
  List<FieldDef>? fields = _fields,
  JetDataSource? source,
}) {
  final List<(int, String, String)> printed = <(int, String, String)>[];
  final RenderedReport report = const JetReportEngine().renderDefinition(
    def,
    source ??
        (fields == null
            ? JetInMemoryDataSource(rows)
            : JetInMemoryDataSource(rows, fields: fields)),
    options: RenderOptions(
      onElementPrint: (ReportElement e, ElementPrintContext c) {
        if (e is TextElement) printed.add((c.pageNumber, e.id, e.text));
        return e;
      },
    ),
  );
  for (int p = 0; p < report.pageCount; p++) {
    report.pageAt(p);
  }
  return (printed: printed, diagnostics: report.diagnostics.entries.toList());
}

List<String> _texts(List<(int, String, String)> printed, String id) => <String>[
      for (final (_, String i, String text) in printed)
        if (i == id) text,
    ];

List<double?> _numbers(List<(int, String, String)> printed, String id) =>
    _texts(printed, id).map(double.tryParse).toList();

Iterable<String> _problems(List<Diagnostic> all) => all
    .where((Diagnostic d) => d.severity != DiagnosticSeverity.info)
    .map((Diagnostic d) => d.message);

/// A source that, like a database cursor, can be read only once.
class _Once implements JetDataSource {
  _Once(this._rows);
  final List<Map<String, Object?>> _rows;
  int opened = 0;

  @override
  DataSet open([Map<String, Object?> params = const <String, Object?>{}]) {
    if (++opened > 1) throw StateError('opened twice');
    return JetInMemoryDataSource(_rows, fields: _fields).open(params);
  }
}

void main() {
  const String sum = r'SUM($F{v})';

  test('the header totals its own group, at every level', () {
    final result = _print(
      _report(<GroupLevel>[
        _group('a', 'a', header: <ReportElement>[_text('ha', sum)]),
        _group('b', 'b', header: <ReportElement>[_text('hb', sum)]),
      ]),
      _data,
    );
    expect(_numbers(result.printed, 'ha'), <double>[7.5, 10.25]);
    expect(_numbers(result.printed, 'hb'), <double>[3.5, 4, 10.25]);
    expect(_problems(result.diagnostics), isEmpty);
  });

  test('every aggregate equals the same text in the footer', () {
    const Map<String, String> texts = <String, String>{
      'sum': sum,
      'avg': r'AVG($F{v})',
      'count': r'COUNT($F{v})',
      'min': r'MIN($F{v})',
      'max': r'MAX($F{v})',
      'sumPlus': r'SUM($F{v}) + 500.5',
      'rounded': r'ROUND(MAX($F{v}), 1)',
      'formatted': r'FORMAT(SUM($F{v}), "0.00")',
      'product': r'SUM($F{v} * 2)',
    };
    List<ReportElement> elements(String prefix) => <ReportElement>[
          for (final MapEntry<String, String> e in texts.entries)
            _text('$prefix.${e.key}', e.value),
        ];
    final result = _print(
      _report(<GroupLevel>[
        _group('a', 'a', header: elements('h'), footer: elements('f')),
      ]),
      _data,
    );
    for (final String name in texts.keys) {
      expect(
          _texts(result.printed, 'h.$name'), _texts(result.printed, 'f.$name'),
          reason: name);
      expect(_texts(result.printed, 'h.$name'), isNot(contains('!ERR')));
    }
    expect(_numbers(result.printed, 'h.max'), <double>[4, 10.25]);
  });

  test('a format on the element applies to the total', () {
    final result = _print(
      _report(<GroupLevel>[
        _group('a', 'a',
            header: <ReportElement>[_text('h', sum, format: '0.000')]),
      ]),
      _data,
    );
    expect(_texts(result.printed, 'h'), <String>['7.500', '10.250']);
  });

  test('a nested list is totalled too, and an unclear name is not guessed', () {
    const List<FieldDef> fields = <FieldDef>[
      FieldDef('a', type: JetFieldType.string),
      FieldDef('lines', type: JetFieldType.collection, fields: <FieldDef>[
        FieldDef('v', type: JetFieldType.double),
        FieldDef('x', type: JetFieldType.double),
      ]),
      FieldDef('other', type: JetFieldType.collection, fields: <FieldDef>[
        FieldDef('x', type: JetFieldType.double),
      ]),
    ];
    Map<String, Object?> row(String a, List<num> lines) => <String, Object?>{
          'a': a,
          'lines': <Map<String, Object?>>[
            for (final num v in lines) <String, Object?>{'v': v, 'x': v},
          ],
          'other': const <Map<String, Object?>>[],
        };
    final result = _print(
      _report(
        <GroupLevel>[
          _group('a', 'a', header: <ReportElement>[
            _text('h', sum),
            _text('unclear', r'SUM($F{x})'),
          ], footer: <ReportElement>[
            _text('f', sum),
            _text('unclear.f', r'SUM($F{x})'),
          ]),
        ],
        children: <ScopeNode>[
          BandNode(
              _band('d', BandType.detail, <ReportElement>[_text('t', '"-"')])),
        ],
      ),
      <Map<String, Object?>>[
        row('1', <num>[1.5, 2]),
        row('1', <num>[3]),
        row('2', <num>[4.25]),
      ],
      fields: fields,
    );
    expect(_numbers(result.printed, 'h'), <double>[6.5, 4.25]);
    expect(_texts(result.printed, 'f'), _texts(result.printed, 'h'));
    expect(_numbers(result.printed, 'unclear'), <double?>[null, null]);
    expect(
        _texts(result.printed, 'unclear'), _texts(result.printed, 'unclear.f'));
  });

  test('everything else in the header keeps its first-row meaning', () {
    final result = _print(
      _report(
        <GroupLevel>[
          _group('a', 'a', header: <ReportElement>[
            _text('field', r'$F{v}'),
            _text('variable', r'$V{running}'),
            _text(
                'mixed',
                r'FORMAT($F{v}, "0.00") + " " + '
                    r'FORMAT($V{running}, "0.00") + " " + '
                    r'FORMAT(SUM($F{v}), "0.00")'),
          ]),
        ],
        variables: const <ReportVariable>[
          ReportVariable(
              name: 'running',
              expression: r'$F{v}',
              calculation: JetCalculation.sum),
        ],
      ),
      _data,
    );
    expect(_numbers(result.printed, 'field'), <double>[1.5, 10.25]);
    expect(_numbers(result.printed, 'variable'), <double>[1.5, 17.75]);
    expect(_texts(result.printed, 'mixed'),
        <String>['1.50 1.50 7.50', '10.25 17.75 10.25']);
  });

  test('a hidden header stays hidden, and a visible one reads its first row',
      () {
    final result = _print(
      _report(<GroupLevel>[
        _group('a', 'a',
            header: <ReportElement>[
              _text('h', sum),
              _text('part', sum,
                  visible: const BoolProperty(expression: r'$F{v} > 100')),
            ],
            headerVisible: const BoolProperty(expression: r'$F{a} == "200"')),
      ]),
      _data,
    );
    expect(_numbers(result.printed, 'h'), <double>[10.25]);
    expect(_texts(result.printed, 'part'), isEmpty);
  });

  test('a repeated header repeats the whole total', () {
    final result = _print(
      _report(
        <GroupLevel>[
          _group('a', 'a',
              header: <ReportElement>[_text('h', sum)], reprint: true),
        ],
        page: const PageFormat(
            width: 500, height: 80, margins: JetEdgeInsets.all(10)),
      ),
      _rows(<(String, String, num)>[
        for (int i = 0; i < 5; i++) ('1', '', 1.5),
      ]),
    );
    expect(_numbers(result.printed, 'h'), <double>[7.5, 7.5, 7.5]);
  });

  test('a total that wraps makes the header taller before pages are cut', () {
    // Room for the header and two rows, unless the header needs two lines.
    int pages(double width) {
      final ReportDefinition def = _report(
        <GroupLevel>[
          _group('a', 'a',
              header: <ReportElement>[
                _text('h',
                    r'"Total of the whole group: " + FORMAT(SUM($F{v}), "0.00")',
                    width: width),
              ],
              keepTogether: true),
        ],
        page: const PageFormat(
            width: 500, height: 80, margins: JetEdgeInsets.all(10)),
      );
      return const JetReportEngine()
          .renderDefinition(
              def,
              JetInMemoryDataSource(
                  _rows(<(String, String, num)>[
                    ('1', '', 1.5),
                    ('1', '', 2),
                  ]),
                  fields: _fields))
          .pageCount;
    }

    expect(pages(400), 1);
    expect(pages(60), 2);
  });

  test('a crosstab before the rows does not move the totals', () {
    final result = _print(
      _report(
        <GroupLevel>[
          _group('a', 'a', header: <ReportElement>[_text('h', sum)]),
        ],
        children: <ScopeNode>[
          const CrosstabNode(Crosstab(
            id: 'x',
            name: 'x',
            rowGroups: <CrosstabGroup>[
              CrosstabGroup(id: 'xr', name: 'r', expression: r'$F{a}'),
            ],
            columnGroups: <CrosstabGroup>[
              CrosstabGroup(id: 'xc', name: 'c', expression: r'$F{b}'),
            ],
            measures: <CrosstabMeasure>[
              CrosstabMeasure(
                  id: 'xm',
                  name: 'm',
                  expression: r'$F{v}',
                  aggregate: JetCalculation.sum),
            ],
          )),
          BandNode(_band(
              'd', BandType.detail, <ReportElement>[_text('d.v', r'$F{v}')])),
        ],
      ),
      _data,
    );
    final List<String> order = <String>[
      for (final (_, String id, _) in result.printed)
        if (id == 'h' || id == 'd.v') id,
    ];
    expect(order, <String>['h', 'd.v', 'd.v', 'd.v', 'h', 'd.v']);
    expect(_numbers(result.printed, 'h'), <double>[7.5, 10.25]);
  });

  test('a page total counts the same rows beside a header total', () {
    final ReportDefinition def = _report(<GroupLevel>[
      _group('a', 'a', header: <ReportElement>[_text('h', sum)]),
    ]).copyWith(
      furniture: PageFurniture(
        pageFooter: _band(
            'pf', BandType.pageFooter, <ReportElement>[_text('page', sum)]),
      ),
    );
    final result = _print(def, _data);
    expect(_numbers(result.printed, 'h'), <double>[7.5, 10.25]);
    expect(_numbers(result.printed, 'page'), <double>[17.75]);
  });

  test('unsorted rows show each run its own total', () {
    final result = _print(
      _report(<GroupLevel>[
        _group('a', 'a', header: <ReportElement>[_text('h', sum)]),
      ]),
      _rows(<(String, String, num)>[
        ('1', '', 1.5),
        ('2', '', 2.5),
        ('1', '', 4.25),
      ]),
    );
    expect(_numbers(result.printed, 'h'), <double>[1.5, 2.5, 4.25]);
    expect(_problems(result.diagnostics).single, contains('not sorted'));
  });

  test('no rows print no header', () {
    final result = _print(
      _report(<GroupLevel>[
        _group('a', 'a', header: <ReportElement>[_text('h', sum)]),
      ]),
      const <Map<String, Object?>>[],
    );
    expect(_texts(result.printed, 'h'), isEmpty);
  });

  test('the data is opened once', () {
    final _Once source = _Once(_data);
    final result = _print(
      _report(<GroupLevel>[
        _group('a', 'a', header: <ReportElement>[_text('h', sum)]),
      ]),
      const <Map<String, Object?>>[],
      source: source,
    );
    expect(_numbers(result.printed, 'h'), <double>[7.5, 10.25]);
    expect(source.opened, 1);
  });

  test('a fault in a completed header names the row the header came from', () {
    // Row 3 opens the second group; the group ends with row 4.
    final ReportDefinition def = _report(<GroupLevel>[
      _group('a', 'a', header: <ReportElement>[
        _text('plain', r'$F{gone}'),
        _text('h', r'COALESCE($F{gone}, "-") + FORMAT(SUM($F{v}), "0.00")'),
      ]),
    ]);
    final result = _print(
      def,
      _rows(<(String, String, num)>[
        ('1', '', 1.5),
        ('1', '', 2),
        ('2', '', 3),
        ('2', '', 4),
        ('3', '', 5),
      ]),
      fields: null, // no schema: each row that lacks the field is reported
    );
    final List<String> rows = <String>[
      for (final String m in _problems(result.diagnostics))
        if (m.contains('gone')) m.split(':').first,
    ];
    // Once per header, though two of its elements read the missing field.
    expect(rows, <String>['Row 1', 'Row 3', 'Row 5']);
  });

  group('validate', () {
    ReportDefinition withHeader(String expression) => _report(<GroupLevel>[
          _group('a', 'a', header: <ReportElement>[_text('h', expression)]),
        ]);
    const JetDataSchema schema = JetDataSchema(name: 's', fields: <FieldDef>[
      FieldDef('a', type: JetFieldType.string),
      FieldDef('v', type: JetFieldType.double),
      FieldDef('l1', type: JetFieldType.collection, fields: <FieldDef>[
        FieldDef('x', type: JetFieldType.double),
        FieldDef('only', type: JetFieldType.double),
      ]),
      FieldDef('l2', type: JetFieldType.collection, fields: <FieldDef>[
        FieldDef('x', type: JetFieldType.double),
      ]),
    ]);

    test('accepts a total of a main or a nested field', () {
      for (final String e in <String>[sum, r'SUM($F{only}) + 1']) {
        expect(
            validate(withHeader(e), schema: schema)
                .where((Diagnostic d) => d.elementId == 'h'),
            isEmpty,
            reason: e);
      }
    });

    test('still rejects one in a nested scope, whose groups do not print', () {
      final ReportDefinition def = _report(
        const <GroupLevel>[],
        children: <ScopeNode>[
          NestedScope(DetailScope(
            id: 'lines',
            collectionField: 'l1',
            groups: <GroupLevel>[
              _group('n', 'x', header: <ReportElement>[
                _text('nh', r'SUM($F{only})'),
              ]),
            ],
          )),
        ],
      );
      expect(
          validate(def)
              .where((Diagnostic d) => d.severity == DiagnosticSeverity.error)
              .single
              .elementId,
          'nh');
    });

    test('reports an unknown and an ambiguous field', () {
      for (final String e in <String>[r'SUM($F{gone})', r'SUM($F{x})']) {
        expect(
            validate(withHeader(e), schema: schema).where((Diagnostic d) =>
                d.elementId == 'h' && d.severity == DiagnosticSeverity.error),
            hasLength(1),
            reason: e);
      }
    });
  });

  group('file format', () {
    int version(ReportDefinition def) =>
        JetReportFormat.encodeDefinition(def)['schemaVersion']! as int;
    ReportDefinition withTexts({String header = r'$F{a}', String? footer}) =>
        _report(<GroupLevel>[
          _group('a', 'a',
              header: <ReportElement>[_text('h', header)],
              footer:
                  footer == null ? null : <ReportElement>[_text('f', footer)]),
        ]);

    test('a header with an aggregate stamps version 4', () {
      expect(version(withTexts(header: sum)), 4);
      expect(version(withTexts(header: r'ROUND(MAX($F{v}), 2)')), 4);
    });

    test('a header without one does not', () {
      expect(version(withTexts(footer: sum)), 2);
      expect(version(withTexts(header: r'MAX($F{v}, 3)')), 2);
      expect(version(withTexts(header: '"SUM(1)"')), 2);
      expect(version(withTexts(header: 'SUM(')), 2);
    });

    test('a version 2 file with one still opens, and prints the total', () {
      final Map<String, Object?> json = <String, Object?>{
        ...JetReportFormat.encodeDefinition(withTexts(header: sum)),
        'schemaVersion': 2,
      };
      final ReportDefinition def = JetReportFormat.decodeDefinition(json);
      expect(def, withTexts(header: sum));
      expect(_numbers(_print(def, _data).printed, 'h'), <double>[7.5, 10.25]);
    });
  });
}
