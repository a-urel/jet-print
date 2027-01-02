// The groups of a nested list print like the report's own (decision 0015).
//
// Every case renders through the public engine and reads what each page printed.
// Values carry a fractional part on purpose: on the web a whole double has no
// `.0`.
import 'package:flutter_test/flutter_test.dart';
import 'package:jet_print/jet_print.dart';

import '../../support/nested_list_report.dart';

const String _sum = r'SUM($F{amt})';

GroupLevel _byVat({
  List<ReportElement>? header,
  List<ReportElement>? footer,
  BoolProperty headerVisible = const BoolProperty(),
}) =>
    groupBy('vat', r'$F{vat}',
        header: header, footer: footer, headerVisible: headerVisible);

final List<Map<String, Object?>> _orders = <Map<String, Object?>>[
  order('1', <Map<String, Object?>>[
    line('a', '10', 1.25),
    line('b', '10', 2.5),
    line('c', '20', 4.75),
  ]),
  order('2', <Map<String, Object?>>[line('d', '20', 8.5)]),
  order('3', const <Map<String, Object?>>[]),
];

void main() {
  test('each run prints its header, its records and its footer', () {
    final Printed printed = printOrders(
      ordersReport(<ScopeNode>[
        BandNode(band(
            'order', BandType.detail, <ReportElement>[cell('no', r'$F{no}')])),
        linesOf(
          groups: <GroupLevel>[
            _byVat(
              header: <ReportElement>[cell('h', r'$F{vat}')],
              footer: <ReportElement>[cell('f', r'$F{n}')],
            ),
          ],
          footer: <ReportElement>[cell('end', r'$F{no}')],
        ),
      ]),
      _orders,
    );
    expect(printed.lines, <String>[
      // The header reads the run's first record, the footer its last, and the
      // list's own footer the order.
      'no:1 h:10 line:a line:b f:b h:20 line:c f:c end:1 '
          'no:2 h:20 line:d f:d end:2 '
          'no:3',
    ]);
    // 20 returns in the second order, which is no repeat.
    expect(printed.problems, isEmpty);
  });

  test('every aggregate is the same number in the header and the footer', () {
    const Map<String, String> texts = <String, String>{
      'sum': _sum,
      'avg': r'AVG($F{amt})',
      'count': r'COUNT($F{amt})',
      'min': r'MIN($F{amt})',
      'max': r'MAX($F{amt})',
      'plus': r'SUM($F{amt}) + 500.5',
      'rounded': r'ROUND(MAX($F{amt}), 2)',
      'formatted': r'FORMAT(SUM($F{amt}), "0.00")',
      'product': r'SUM($F{amt} * 2)',
    };
    List<ReportElement> cells(String prefix) => <ReportElement>[
          for (final MapEntry<String, String> e in texts.entries)
            cell('$prefix.${e.key}', e.value),
        ];
    final Printed printed = printOrders(
      ordersReport(<ScopeNode>[
        linesOf(groups: <GroupLevel>[
          _byVat(header: cells('h'), footer: cells('f')),
        ], footer: cells('list')),
      ]),
      _orders,
    );
    for (final String name in texts.keys) {
      expect(printed.texts('h.$name'), printed.texts('f.$name'), reason: name);
      expect(printed.texts('h.$name'), isNot(contains('!ERR')), reason: name);
    }
    expect(printed.numbers('h.sum'), <double>[3.75, 4.75, 8.5]);
    expect(printed.numbers('h.avg'), <double>[1.875, 4.75, 8.5]);
    expect(printed.numbers('h.min'), <double>[1.25, 4.75, 8.5]);
    expect(printed.numbers('h.max'), <double>[2.5, 4.75, 8.5]);
    expect(printed.numbers('h.plus'), <double>[504.25, 505.25, 509]);
    expect(printed.numbers('list.sum'), <double>[8.5, 8.5]);
    expect(printed.problems, isEmpty);
  });

  test('levels nest: an outer break ends the inner group', () {
    final Printed printed = printOrders(
      ordersReport(<ScopeNode>[
        linesOf(groups: <GroupLevel>[
          _byVat(
              header: <ReportElement>[cell('hv', _sum)],
              footer: <ReportElement>[cell('fv', _sum)]),
          groupBy('kind', r'$F{kind}',
              header: <ReportElement>[cell('hk', _sum)],
              footer: <ReportElement>[cell('fk', _sum)]),
        ]),
      ]),
      <Map<String, Object?>>[
        order('1', <Map<String, Object?>>[
          line('a', '10', 1.25, kind: 'x'),
          line('b', '10', 2.5, kind: 'y'),
          line('c', '20', 4.75, kind: 'y'),
        ]),
      ],
    );
    expect(printed.lines, <String>[
      'hv:3.75 hk:1.25 line:a fk:1.25 hk:2.5 line:b fk:2.5 fv:3.75 '
          'hv:4.75 hk:4.75 line:c fk:4.75 fv:4.75',
    ]);
    expect(printed.problems, isEmpty);
  });

  test('a list inside a list has groups of its own', () {
    final Printed printed = printOrders(
      ordersReport(<ScopeNode>[
        linesOf(
          groups: <GroupLevel>[
            _byVat(footer: <ReportElement>[
              cell('f', r'SUM($F{w})'),
              cell('fa', r'AVG($F{w})'),
            ]),
          ],
          children: <ScopeNode>[
            linesOf(
              id: 'parts',
              field: 'parts',
              groups: <GroupLevel>[
                groupBy('p', r'$F{p}',
                    header: <ReportElement>[cell('hp', r'SUM($F{w})')]),
              ],
              children: <ScopeNode>[
                BandNode(band('part', BandType.detail,
                    <ReportElement>[cell('part', r'$F{p}')])),
              ],
            ),
          ],
        ),
      ]),
      <Map<String, Object?>>[
        order('1', <Map<String, Object?>>[
          line('a', '10', 1,
              parts: <(String, num)>[('p', 0.25), ('p', 0.5), ('q', 1.5)]),
          line('b', '10', 1, parts: <(String, num)>[('p', 4.25)]),
          line('c', '20', 1, parts: <(String, num)>[('p', 8.5)]),
        ]),
      ],
    );
    expect(printed.lines, <String>[
      'hp:0.75 part:p part:p hp:1.5 part:q '
          'hp:4.25 part:p f:6.5 fa:1.625 '
          'hp:8.5 part:p f:8.5 fa:8.5',
    ]);
    expect(printed.problems, isEmpty);
  });

  test('a field of two lists is not guessed, and the nearest list wins', () {
    final Printed printed = printOrders(
      ordersReport(<ScopeNode>[
        linesOf(groups: <GroupLevel>[
          _byVat(header: <ReportElement>[
            cell('unclear', r'SUM($F{q})'),
            cell('near', r'SUM($F{x})'),
          ]),
        ]),
      ]),
      _orders.take(1).toList(),
    );
    expect(printed.texts('unclear'), <String>['#ERROR', '#ERROR']);
    expect(printed.numbers('near'), <double>[3.75, 4.75]);
  });

  test('a skipped value is reported once for the group, and for its list', () {
    final Printed printed = printOrders(
      ordersReport(<ScopeNode>[
        linesOf(groups: <GroupLevel>[
          _byVat(
              header: <ReportElement>[cell('h', _sum)],
              footer: <ReportElement>[cell('f', _sum)]),
        ]),
      ]),
      <Map<String, Object?>>[
        order('1', <Map<String, Object?>>[
          line('a', '10', 1.25),
          line('b', '10', 'text'),
          line('c', '20', 'text'),
        ]),
      ],
    );
    expect(printed.numbers('f').first, 1.25);
    // One for each of the two groups, not one for each of the four bands.
    expect(
        printed.problems.where((String m) =>
            m.contains('1 non-numeric value(s)') && m.contains('Group vat')),
        hasLength(2));
  });

  test('a hidden header leaves the rest of its group in place', () {
    final Printed printed = printOrders(
      ordersReport(<ScopeNode>[
        linesOf(groups: <GroupLevel>[
          _byVat(
            header: <ReportElement>[cell('h', _sum)],
            headerVisible: const BoolProperty(expression: r'$F{vat} == "20"'),
            footer: <ReportElement>[cell('f', _sum)],
          ),
        ]),
      ]),
      _orders.take(1).toList(),
    );
    expect(
        printed.lines, <String>['line:a line:b f:3.75 h:4.75 line:c f:4.75']);
  });

  test('a key and a total can read a total the lists below published', () {
    final Printed printed = printOrders(
      ordersReport(<ScopeNode>[
        linesOf(
          groups: <GroupLevel>[
            groupBy('weight', r'$F{weight} > 2',
                header: <ReportElement>[cell('h', r'SUM($F{weight})')]),
          ],
          children: <ScopeNode>[
            BandNode(band('line', BandType.detail,
                <ReportElement>[cell('line', r'$F{n}')])),
            const NestedScope(DetailScope(
              id: 'parts',
              collectionField: 'parts',
              totals: <ScopeTotal>[ScopeTotal('weight', r'SUM($F{w})')],
            )),
          ],
        ),
      ]),
      <Map<String, Object?>>[
        order('1', <Map<String, Object?>>[
          line('a', '10', 1, parts: <(String, num)>[('p', 0.5), ('q', 0.75)]),
          line('b', '10', 1, parts: <(String, num)>[('p', 1.5)]),
          line('c', '10', 1, parts: <(String, num)>[('p', 4.5)]),
        ]),
      ],
    );
    expect(printed.lines, <String>['h:2.75 line:a line:b h:4.5 line:c']);
    expect(printed.problems, isEmpty);
  });

  test('unsorted records print each run with its own total and one warning',
      () {
    final Printed printed = printOrders(
      ordersReport(<ScopeNode>[
        linesOf(groups: <GroupLevel>[
          _byVat(header: <ReportElement>[cell('h', _sum)]),
        ]),
      ]),
      <Map<String, Object?>>[
        for (final String no in <String>['1', '2'])
          order(no, <Map<String, Object?>>[
            line('a', '10', 1.25),
            line('b', '20', 2.5),
            line('c', '10', 4.75),
          ]),
      ],
    );
    expect(printed.numbers('h'), <double>[1.25, 2.5, 4.75, 1.25, 2.5, 4.75]);
    expect(printed.problems, <String>[
      'group "Group vat" saw key "10" again after a different key: the data '
          "source is not sorted by this group's key, so the group prints more "
          'than once',
    ]);
  });

  test('a group without a band is no group: no warning either', () {
    final Printed printed = printOrders(
      ordersReport(<ScopeNode>[
        linesOf(groups: <GroupLevel>[_byVat()]),
      ]),
      <Map<String, Object?>>[
        order('1', <Map<String, Object?>>[
          line('a', '10', 1),
          line('b', '20', 1),
          line('c', '10', 1),
        ]),
      ],
    );
    expect(printed.lines, <String>['line:a line:b line:c']);
    expect(printed.problems, isEmpty);
  });

  test('a key that does not parse is reported once and never breaks', () {
    final Printed printed = printOrders(
      ordersReport(<ScopeNode>[
        linesOf(groups: <GroupLevel>[
          groupBy('bad', r'$F{vat', header: <ReportElement>[cell('h', _sum)]),
        ]),
      ]),
      _orders,
    );
    expect(printed.numbers('h'), <double>[8.5, 8.5]);
    expect(printed.problems, hasLength(1));
    expect(printed.problems.single,
        startsWith('group "Group bad" failed to parse'));
  });

  test('a page variable in a key is an error, as at the root', () {
    final Printed printed = printOrders(
      ordersReport(<ScopeNode>[
        linesOf(groups: <GroupLevel>[
          groupBy('page', r'$V{PAGE_NUMBER}',
              header: <ReportElement>[cell('h', _sum)]),
        ]),
      ]),
      _orders,
    );
    expect(
        printed.problems,
        contains('Page-scoped variable(s) PAGE_NUMBER are not allowed in '
            'group "Group page"'));
  });

  test('a page total counts a record once, whatever its group prints', () {
    final Printed printed = printOrders(
      ordersReport(
        <ScopeNode>[
          linesOf(groups: <GroupLevel>[
            _byVat(
                header: <ReportElement>[cell('h', _sum)],
                footer: <ReportElement>[cell('f', _sum)]),
          ]),
        ],
        furniture: PageFurniture(
          pageFooter: band('pf', BandType.pageFooter, <ReportElement>[
            cell('page', r'SUM($F{w})'),
          ]),
        ),
      ),
      <Map<String, Object?>>[
        order('1', <Map<String, Object?>>[
          line('a', '10', 1, parts: <(String, num)>[('p', 0.5)]),
          line('b', '20', 1, parts: <(String, num)>[('p', 1.75)]),
        ]),
      ],
    );
    expect(printed.numbers('page'), <double>[2.25]);
  });

  test('every band of a record prints, in order', () {
    final Printed printed = printOrders(
      ordersReport(<ScopeNode>[
        linesOf(children: <ScopeNode>[
          for (final String id in <String>['x', 'y'])
            BandNode(
                band(id, BandType.detail, <ReportElement>[cell(id, r'$F{n}')])),
        ]),
      ]),
      _orders.take(1).toList(),
    );
    expect(printed.lines, <String>['x:a y:a x:b y:b x:c y:c']);
  });

  group('file format', () {
    int version(GroupLevel group) =>
        JetReportFormat.encodeDefinition(ordersReport(<ScopeNode>[
          linesOf(groups: <GroupLevel>[group]),
        ]))['schemaVersion']! as int;

    test('a nested group with a band stamps version 4', () {
      expect(version(_byVat(header: <ReportElement>[cell('h', '"-"')])), 4);
      expect(version(_byVat(footer: <ReportElement>[cell('f', '"-"')])), 4);
    });

    test('a nested group without one prints nothing, so it does not', () {
      expect(version(_byVat()), 2);
    });

    test('an older file with one opens, and prints the group', () {
      final ReportDefinition def = ordersReport(<ScopeNode>[
        linesOf(groups: <GroupLevel>[
          _byVat(header: <ReportElement>[cell('h', _sum)]),
        ]),
      ]);
      final ReportDefinition opened =
          JetReportFormat.decodeDefinition(<String, Object?>{
        ...JetReportFormat.encodeDefinition(def),
        'schemaVersion': 2,
      });
      expect(opened, def);
      expect(
          printOrders(opened, _orders).numbers('h'), <double>[3.75, 4.75, 8.5]);
    });
  });
}
