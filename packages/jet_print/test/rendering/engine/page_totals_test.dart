// Page totals and carried-forward totals in page furniture (decision 0011).
//
// Every case renders through the public engine and reads what each page printed
// from `onElementPrint`, which sees the furniture's final text. Values carry a
// fractional part on purpose: on the web a whole double has no `.0`.
import 'package:flutter_test/flutter_test.dart';
import 'package:jet_print/jet_print.dart';

TextElement _text(String id, String expression,
        {double y = 0, String? format, BoolProperty? visible}) =>
    TextElement(
      id: id,
      bounds: JetRect(x: 0, y: y, width: 400, height: 10),
      text: '',
      expression: expression,
      format: format,
      visible: visible ?? const BoolProperty(),
    );

Band _detail(String id, String field,
        {double height = 40, BoolProperty? visible}) =>
    Band(
      id: id,
      type: BandType.detail,
      height: height,
      visible: visible ?? const BoolProperty(),
      elements: <ReportElement>[_text('$id.text', '\$F{$field}')],
    );

const String _sum = r'SUM($F{v})';
const String _carried = r'CARRIED(SUM($F{v}))';
const String _brought = r'BROUGHT(SUM($F{v}))';

/// A page whose body holds 120 pt: three 40 pt rows, with the 30 pt header and
/// the 30 pt footer.
ReportDefinition _report({
  required DetailScope root,
  List<ReportElement>? header,
  List<ReportElement>? footer,
  Band? title,
  Band? summary,
  PageFormat page =
      const PageFormat(width: 500, height: 200, margins: JetEdgeInsets.all(10)),
}) =>
    ReportDefinition(
      name: 'carry',
      page: page,
      furniture: PageFurniture(
        pageHeader: Band(
          id: 'header',
          type: BandType.pageHeader,
          height: 30,
          elements: header ?? <ReportElement>[_text('brought', _brought)],
        ),
        pageFooter: Band(
          id: 'footer',
          type: BandType.pageFooter,
          height: 30,
          elements: footer ??
              <ReportElement>[
                _text('page', _sum),
                _text('carried', _carried, y: 10),
              ],
        ),
      ),
      body: ReportBody(title: title, summary: summary, root: root),
    );

DetailScope _flat({Band? detail, List<GroupLevel>? groups}) => DetailScope(
      id: 'root',
      groups: groups ?? const <GroupLevel>[],
      children: <ScopeNode>[BandNode(detail ?? _detail('d', 'v'))],
    );

List<Map<String, Object?>> _rows(List<num> values) => <Map<String, Object?>>[
      for (final num v in values) <String, Object?>{'v': v},
    ];

/// The printed text of each element id, per page; an element that printed
/// nothing is absent.
({List<Map<String, String>> pages, List<Diagnostic> diagnostics}) _print(
  ReportDefinition def,
  List<Map<String, Object?>> rows, {
  List<FieldDef> fields = const <FieldDef>[
    FieldDef('v', type: JetFieldType.double),
    FieldDef('g', type: JetFieldType.string),
  ],
  bool backwards = false,
}) {
  final Map<int, Map<String, String>> out = <int, Map<String, String>>{};
  final RenderedReport report = const JetReportEngine().renderDefinition(
    def,
    JetInMemoryDataSource(rows, fields: fields),
    options: RenderOptions(
      onElementPrint: (ReportElement e, ElementPrintContext c) {
        if (e is TextElement) {
          (out[c.pageNumber] ??= <String, String>{})[e.id] = e.text;
        }
        return e;
      },
    ),
  );
  for (int p = 0; p < report.pageCount; p++) {
    report.pageAt(backwards ? report.pageCount - 1 - p : p);
  }
  return (
    pages: <Map<String, String>>[
      for (int p = 1; p <= report.pageCount; p++)
        out[p] ?? const <String, String>{},
    ],
    diagnostics: report.diagnostics.entries.toList(),
  );
}

List<double?> _numbers(List<Map<String, String>> pages, String id) => <double?>[
      for (final Map<String, String> p in pages)
        p[id] == null ? null : double.tryParse(p[id]!),
    ];

Iterable<String> _problems(List<Diagnostic> all) => all
    .where((Diagnostic d) => d.severity != DiagnosticSeverity.info)
    .map((Diagnostic d) => d.message);

void main() {
  group('flat rows', () {
    test('page, brought and carried totals', () {
      final result =
          _print(_report(root: _flat()), _rows(<num>[1.5, 2, 3, 4, 5, 6, 7]));
      expect(_numbers(result.pages, 'page'), <double>[6.5, 15, 7]);
      expect(_numbers(result.pages, 'brought'), <double>[0, 6.5, 21.5]);
      expect(_numbers(result.pages, 'carried'), <double>[6.5, 21.5, 28.5]);
      expect(_problems(result.diagnostics), isEmpty);
    });

    test('the last carried total is the summary total, to the last bit', () {
      final List<num> values = <num>[
        for (int i = 0; i < 50; i++) 0.1 * (i % 7) + 0.01,
      ];
      final result = _print(
        _report(
          root: _flat(),
          summary: Band(
            id: 'summary',
            type: BandType.summary,
            height: 40,
            elements: <ReportElement>[_text('total', _sum)],
          ),
        ),
        _rows(values),
      );
      expect(result.pages.last['carried'], result.pages.last['total']);
    });

    test('every aggregate works, also inside arithmetic and FORMAT', () {
      final result = _print(
        _report(
          root: _flat(),
          header: <ReportElement>[
            _text('avg', r'CARRIED(AVG($F{v}))'),
            _text('min', r'MIN($F{v})'),
            _text('max', r'BROUGHT(MAX($F{v}))'),
          ],
          footer: <ReportElement>[
            _text('count', r'COUNT($F{v})'),
            _text('net', r'CARRIED(SUM($F{v})) - SUM($F{v}) * 2'),
            _text('fmt', r'FORMAT(CARRIED(SUM($F{v})), "0.00")'),
            _text('formatted', _carried, format: '0.000'),
            _text('expr', r'SUM($F{v} * 2 + 0.5)'),
          ],
        ),
        _rows(<num>[1.5, 2.5, 3.5, 4.5]),
      );
      expect(_numbers(result.pages, 'avg'), <double>[2.5, 3]);
      expect(_numbers(result.pages, 'min'), <double>[1.5, 4.5]);
      // Nothing came before page one, so there is no largest value.
      expect(result.pages[0]['max'], '');
      expect(_numbers(result.pages, 'max')[1], 3.5);
      expect(_numbers(result.pages, 'count'), <double>[3, 1]);
      expect(_numbers(result.pages, 'net'), <double>[-7.5, 3]);
      expect(result.pages.map((Map<String, String> p) => p['fmt']),
          <String>['7.50', '12.00']);
      expect(result.pages.map((Map<String, String> p) => p['formatted']),
          <String>['7.500', '12.000']);
      expect(_numbers(result.pages, 'expr'), <double>[16.5, 9.5]);
      expect(_problems(result.diagnostics), isEmpty);
    });

    test('a row that prints nothing counts on the page before it', () {
      final result = _print(
        _report(
          root: _flat(
              detail: _detail('d', 'v',
                  visible: const BoolProperty(expression: r'$F{v} < 100'))),
        ),
        // The fourth row is hidden and follows a full page.
        _rows(<num>[1, 2, 3, 100.5, 4]),
      );
      expect(_numbers(result.pages, 'page'), <double>[106.5, 4]);
      expect(_numbers(result.pages, 'carried'), <double>[106.5, 110.5]);
    });

    test('rows that all print nothing still reach the total', () {
      final result = _print(
        _report(
          root: _flat(
              detail:
                  _detail('d', 'v', visible: const BoolProperty(value: false))),
        ),
        _rows(<num>[1.5, 2]),
      );
      expect(_numbers(result.pages, 'carried'), <double>[3.5]);
    });

    test('no rows print zero', () {
      final result = _print(_report(root: _flat()), _rows(const <num>[]));
      expect(_numbers(result.pages, 'page'), <double>[0]);
      expect(_numbers(result.pages, 'carried'), <double>[0]);
    });

    test('pages built backwards print the same', () {
      final List<Map<String, Object?>> rows =
          _rows(<num>[1.5, 2, 3, 4, 5, 6, 7]);
      expect(_print(_report(root: _flat()), rows, backwards: true).pages,
          _print(_report(root: _flat()), rows).pages);
    });

    test('a value of the wrong type is skipped with one warning', () {
      final result = _print(
        _report(root: _flat()),
        <Map<String, Object?>>[
          <String, Object?>{'v': 1.5},
          <String, Object?>{'v': 'x'},
          <String, Object?>{'v': null},
        ],
        fields: const <FieldDef>[FieldDef('v')],
      );
      expect(_numbers(result.pages, 'carried'), <double>[1.5]);
      expect(
          _problems(result.diagnostics).where((String m) => m.contains('skip')),
          hasLength(1));
    });
  });

  group('nested rows', () {
    const List<FieldDef> fields = <FieldDef>[
      FieldDef('total', type: JetFieldType.double),
      FieldDef('lines', type: JetFieldType.collection, fields: <FieldDef>[
        FieldDef('v', type: JetFieldType.double),
      ]),
    ];
    Map<String, Object?> invoice(num total, List<num> lines) =>
        <String, Object?>{'total': total, 'lines': _rows(lines)};

    test('the lines of one invoice carry from page to page', () {
      final result = _print(
        _report(
          root: DetailScope(id: 'root', children: <ScopeNode>[
            NestedScope(DetailScope(
              id: 'lines',
              collectionField: 'lines',
              children: <ScopeNode>[BandNode(_detail('line', 'v'))],
            )),
          ]),
        ),
        <Map<String, Object?>>[
          invoice(10, <num>[1.5, 2, 3, 4, 5]),
        ],
        fields: fields,
      );
      expect(_numbers(result.pages, 'page'), <double>[6.5, 9]);
      expect(_numbers(result.pages, 'brought'), <double>[0, 6.5]);
      expect(_numbers(result.pages, 'carried'), <double>[6.5, 15.5]);
      expect(_problems(result.diagnostics), isEmpty);
    });

    test('a main row counts on the page of its first band', () {
      final result = _print(
        _report(
          root: DetailScope(id: 'root', children: <ScopeNode>[
            BandNode(_detail('head', 'total')),
            NestedScope(DetailScope(
              id: 'lines',
              collectionField: 'lines',
              children: <ScopeNode>[BandNode(_detail('line', 'v'))],
            )),
          ]),
          footer: <ReportElement>[_text('carried', r'CARRIED(SUM($F{total}))')],
        ),
        <Map<String, Object?>>[
          invoice(10.5, <num>[1, 2, 3]),
          invoice(20, <num>[4]),
        ],
        fields: fields,
      );
      expect(_numbers(result.pages, 'carried'), <double>[10.5, 30.5]);
    });

    test('a list the report does not print counts with its main row', () {
      final result = _print(
        _report(
          root: DetailScope(id: 'root', children: <ScopeNode>[
            BandNode(_detail('head', 'total', height: 120)),
          ]),
        ),
        <Map<String, Object?>>[
          invoice(1, <num>[1.5, 2]),
          invoice(2, <num>[3]),
        ],
        fields: fields,
      );
      expect(_numbers(result.pages, 'page'), <double>[3.5, 3]);
    });

    test('a list printed twice counts once', () {
      DetailScope lines(String id) => DetailScope(
            id: id,
            collectionField: 'lines',
            children: <ScopeNode>[BandNode(_detail('$id.line', 'v'))],
          );
      final result = _print(
        _report(
          root: DetailScope(id: 'root', children: <ScopeNode>[
            NestedScope(lines('first')),
            NestedScope(lines('second')),
          ]),
        ),
        <Map<String, Object?>>[
          invoice(1, <num>[1.5, 2, 3]),
        ],
        fields: fields,
      );
      expect(_numbers(result.pages, 'carried'), <double>[6.5, 6.5]);
    });

    test('a name in two lists is an error, not a guess', () {
      const List<FieldDef> two = <FieldDef>[
        FieldDef('a', type: JetFieldType.collection, fields: <FieldDef>[
          FieldDef('v', type: JetFieldType.double),
        ]),
        FieldDef('b', type: JetFieldType.collection, fields: <FieldDef>[
          FieldDef('v', type: JetFieldType.double),
        ]),
      ];
      final ReportDefinition def =
          _report(root: const DetailScope(id: 'root', children: <ScopeNode>[]));
      expect(
          validate(def, schema: const JetDataSchema(name: 's', fields: two))
              .where((Diagnostic d) => d.message.contains('ambiguous')),
          hasLength(3));
      final result = _print(
          def,
          <Map<String, Object?>>[
            <String, Object?>{
              'a': _rows(<num>[1]),
              'b': _rows(<num>[2])
            },
          ],
          fields: two);
      expect(double.tryParse(result.pages.single['carried']!), isNull);
    });
  });

  group('sections', () {
    GroupLevel group({bool startNewPage = true, bool reprint = false}) =>
        GroupLevel(
          id: 'g',
          name: 'Customer',
          key: r'$F{g}',
          startNewPage: startNewPage,
          reprintHeaderOnEachPage: reprint,
          header: Band(
            id: 'gh',
            type: BandType.groupHeader,
            height: 40,
            elements: <ReportElement>[_text('gh.text', r'$F{g}')],
          ),
        );
    final List<Map<String, Object?>> rows = <Map<String, Object?>>[
      for (final num v in <num>[1.5, 2, 3, 4])
        <String, Object?>{'g': 'A', 'v': v},
      for (final num v in <num>[10, 20.5]) <String, Object?>{'g': 'B', 'v': v},
    ];

    test('carrying starts over where a group starts a new page', () {
      final result = _print(
        _report(
          root: _flat(groups: <GroupLevel>[group()]),
          footer: <ReportElement>[
            _text('carried', _carried),
            _text('where',
                r'$V{SECTION_PAGE_NUMBER} + "/" + $V{SECTION_PAGE_COUNT}'),
            _text('last', '"carry"',
                visible: const BoolProperty(
                    expression:
                        r'$V{SECTION_PAGE_NUMBER} != $V{SECTION_PAGE_COUNT}')),
          ],
        ),
        rows,
      );
      expect(_numbers(result.pages, 'carried'), <double>[3.5, 10.5, 30.5]);
      expect(_numbers(result.pages, 'brought'), <double>[0, 3.5, 0]);
      expect(result.pages.map((Map<String, String> p) => p['where']),
          <String>['1/2', '2/2', '1/1']);
      expect(result.pages.map((Map<String, String> p) => p['last']),
          <String?>['carry', null, null]);
      expect(_problems(result.diagnostics), isEmpty);
    });

    test('an inner group that starts a page opens the section with its outer',
        () {
      GroupLevel level(String id, {bool start = false}) => GroupLevel(
            id: id,
            name: id,
            key: '\$F{$id}',
            startNewPage: start,
            header: Band(
              id: '${id}h',
              type: BandType.groupHeader,
              height: 20,
              elements: <ReportElement>[_text('$id.text', '\$F{$id}')],
            ),
          );
      final result = _print(
        _report(
          root:
              _flat(groups: <GroupLevel>[level('r'), level('c', start: true)]),
          footer: <ReportElement>[
            _text('carried', _carried),
            _text('where',
                r'$V{SECTION_PAGE_NUMBER} + "/" + $V{SECTION_PAGE_COUNT}'),
          ],
        ),
        <Map<String, Object?>>[
          for (final (String r, String c, num v) in <(String, String, num)>[
            ('A', 'x', 1.5),
            ('A', 'y', 2.5),
            ('B', 'z', 4.5),
          ])
            <String, Object?>{'r': r, 'c': c, 'v': v},
        ],
        fields: const <FieldDef>[
          FieldDef('r'),
          FieldDef('c'),
          FieldDef('v', type: JetFieldType.double),
        ],
      );
      expect(result.pages.map((Map<String, String> p) => p['r.text']),
          <String?>['A', null, 'B']);
      expect(_numbers(result.pages, 'carried'), <double>[1.5, 2.5, 4.5]);
      expect(_numbers(result.pages, 'brought'), <double>[0, 0, 0]);
      expect(result.pages.map((Map<String, String> p) => p['where']),
          <String>['1/1', '1/1', '1/1']);
    });

    test('a group that flows on does not start over', () {
      final result = _print(
          _report(
              root: _flat(groups: <GroupLevel>[group(startNewPage: false)])),
          rows);
      expect(_numbers(result.pages, 'carried').last, 41);
    });

    test('a reprinted header adds nothing', () {
      final result = _print(
          _report(root: _flat(groups: <GroupLevel>[group(reprint: true)])),
          rows);
      expect(_numbers(result.pages, 'carried'), <double>[3.5, 10.5, 30.5]);
    });

    test('a hidden last row stays with its own group', () {
      final result = _print(
        _report(
          root: _flat(
            groups: <GroupLevel>[group()],
            detail: _detail('d', 'v',
                visible: const BoolProperty(expression: r'$F{v} != 4')),
          ),
        ),
        rows,
      );
      expect(_numbers(result.pages, 'carried').last, 30.5);
      expect(_numbers(result.pages, 'carried')[result.pages.length - 2], 10.5);
    });
  });

  group('other layouts', () {
    test('a title does not shift the totals', () {
      final result = _print(
        _report(
          root: _flat(),
          title: Band(
              id: 'title',
              type: BandType.title,
              height: 40,
              elements: <ReportElement>[_text('t', '"Title"')]),
        ),
        _rows(<num>[1.5, 2, 3]),
      );
      expect(_numbers(result.pages, 'page'), <double>[3.5, 3]);
    });

    test('a label grid totals its cells', () {
      final result = _print(
        _report(
          root: _flat(
            detail: _detail('d', 'v').copyWith(
                columnLayout: () => const ColumnLayout(
                    columnCount: 2,
                    columnWidth: 200,
                    columnSpacing: 10,
                    rowSpacing: 0)),
          ),
        ),
        _rows(<num>[1.5, 1, 1, 1, 1, 1, 5]),
      );
      expect(_numbers(result.pages, 'page'), <double>[6.5, 5]);
    });

    test('roll paper keeps one total per ticket', () {
      final result = _print(
        _report(
          root: _flat(),
          page: const PageFormat(
              width: 200,
              height: 100,
              margins: JetEdgeInsets.all(10),
              continuous: true),
        ),
        _rows(<num>[1.5, 2, 3, 4, 5]),
      );
      expect(_numbers(result.pages, 'carried'), <double>[15.5]);
    });

    test('a crosstab above the rows moves no total', () {
      const Crosstab crosstab = Crosstab(
        id: 'x',
        name: 'x',
        rowGroups: <CrosstabGroup>[
          CrosstabGroup(id: 'xr', name: 'r', expression: r'$F{g}'),
        ],
        columnGroups: <CrosstabGroup>[
          CrosstabGroup(id: 'xc', name: 'c', expression: r'$F{g}'),
        ],
        measures: <CrosstabMeasure>[
          CrosstabMeasure(
              id: 'xm',
              name: 'm',
              expression: r'$F{v}',
              aggregate: JetCalculation.sum),
        ],
      );
      final List<Map<String, Object?>> rows = <Map<String, Object?>>[
        for (final num v in <num>[1.5, 2, 3, 4, 5, 6, 7])
          <String, Object?>{'g': 'A', 'v': v},
      ];
      final result = _print(
        _report(
          root: DetailScope(id: 'root', children: <ScopeNode>[
            const CrosstabNode(crosstab),
            BandNode(_detail('d', 'v')),
          ]),
        ),
        rows,
      );
      // What each page shows is the sum of the rows printed on it.
      final List<double> printed = <double>[];
      final RenderedReport report = const JetReportEngine().renderDefinition(
        _report(
          root: DetailScope(id: 'root', children: <ScopeNode>[
            const CrosstabNode(crosstab),
            BandNode(_detail('d', 'v')),
          ]),
        ),
        JetInMemoryDataSource(rows),
        options: RenderOptions(
            onElementPrint: (ReportElement e, ElementPrintContext c) {
          if (e.id == 'd.text') {
            printed[c.pageNumber - 1] += double.parse((e as TextElement).text);
          }
          return e;
        }),
      );
      printed.addAll(List<double>.filled(report.pageCount, 0));
      for (int p = 0; p < report.pageCount; p++) {
        report.pageAt(p);
      }
      expect(printed.length, greaterThan(1));
      expect(_numbers(result.pages, 'page'), printed);
      expect(_numbers(result.pages, 'carried').last, 28.5);
    });
  });

  group('what stays as it was', () {
    test('MAX over a parameter keeps its scalar meaning', () {
      final result = _print(
        _report(root: _flat(), footer: <ReportElement>[
          _text('m', r'ROUND(MAX(2.25), 1) + 0.25'),
        ]),
        _rows(<num>[1]),
      );
      expect(result.pages.single['m'], isNot('!ERR'));
    });

    test('a carried total outside page furniture is an error', () {
      final ReportDefinition def = _report(
        root: _flat(),
        header: const <ReportElement>[],
        footer: const <ReportElement>[],
        summary: Band(
          id: 'summary',
          type: BandType.summary,
          height: 40,
          elements: <ReportElement>[_text('bad', _carried)],
        ),
      );
      final Iterable<Diagnostic> errors = validate(def)
          .where((Diagnostic d) => d.severity == DiagnosticSeverity.error);
      expect(errors.single.elementId, 'bad');
      expect(errors.single.message, contains('CARRIED'));
      final result = _print(def, _rows(<num>[1]));
      expect(result.pages.last['bad'], '!ERR');
      expect(_problems(result.diagnostics).join(), contains('CARRIED'));
    });

    test('CARRIED without an aggregate is an error', () {
      final ReportDefinition def = _report(
          root: _flat(),
          header: const <ReportElement>[],
          footer: <ReportElement>[_text('bad', r'CARRIED($F{v})')]);
      expect(
          validate(def)
              .where((Diagnostic d) => d.severity == DiagnosticSeverity.error)
              .single
              .message,
          contains('CARRIED'));
      expect(_print(def, _rows(<num>[1])).pages.single['bad'], '!ERR');
    });

    test('validate accepts page totals, and checks their fields', () {
      final ReportDefinition def = _report(root: _flat());
      expect(validate(def), isEmpty);
      final Iterable<Diagnostic> found = validate(def,
          schema: const JetDataSchema(name: 's', fields: <FieldDef>[
            FieldDef('other', type: JetFieldType.double)
          ]));
      expect(
          found.where((Diagnostic d) =>
              <String>['brought', 'page', 'carried'].contains(d.elementId)),
          hasLength(3));
    });
  });

  test('a visibility condition can read a carried total', () {
    final result = _print(
      _report(root: _flat(), header: <ReportElement>[
        _text('brought', _brought,
            visible:
                const BoolProperty(expression: r'BROUGHT(COUNT($F{v})) > 0')),
      ]),
      _rows(<num>[1.5, 2, 3, 4]),
    );
    expect(_numbers(result.pages, 'brought'), <double?>[null, 6.5]);
    expect(_problems(result.diagnostics), isEmpty);
  });
}
