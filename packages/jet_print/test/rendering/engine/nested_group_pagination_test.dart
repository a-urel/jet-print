// The three pagination switches on a group of a nested list, page by page
// (decision 0015, points 6 and 7).
import 'package:flutter_test/flutter_test.dart';
import 'package:jet_print/jet_print.dart';

import '../../support/nested_list_report.dart';

// Every band is 20 high, so a page holds exactly five.
const PageFormat _five =
    PageFormat(width: 500, height: 120, margins: JetEdgeInsets.all(10));

List<ReportElement> _t(String id, String expression) =>
    <ReportElement>[cell(id, expression)];

// Formatted, since a whole double has no `.0` on the web.
const String _sum = r'FORMAT(SUM($F{amt}), "0.0")';

GroupLevel _vat({
  bool keep = false,
  bool reprint = false,
  bool newPage = false,
  bool footer = false,
}) =>
    groupBy('vat', r'$F{vat}',
        header: _t('h', _sum),
        footer: footer ? _t('f', _sum) : null,
        keepTogether: keep,
        reprint: reprint,
        startNewPage: newPage);

GroupLevel _kind({bool keep = false, bool newPage = false}) =>
    groupBy('kind', r'$F{kind}',
        header: _t('k', r'$F{kind}'),
        keepTogether: keep,
        startNewPage: newPage);

final BandNode _heading =
    BandNode(band('no', BandType.detail, _t('no', r'$F{no}')));

/// Lines named a, b, c … of one order, one per letter of [vats], each worth
/// 0.5. [kinds] gives their second key.
Map<String, Object?> _order(String no, String vats, {String? kinds}) =>
    order(no, <Map<String, Object?>>[
      for (int i = 0; i < vats.length; i++)
        line(String.fromCharCode(0x61 + i), vats[i], 0.5,
            kind: kinds == null ? 'k' : kinds[i]),
    ]);

List<String> _pages(
  List<GroupLevel> groups,
  List<Map<String, Object?>> orders, {
  List<GroupLevel> root = const <GroupLevel>[],
  List<ScopeNode>? children,
  List<ReportElement>? listFooter,
  PageFormat page = _five,
}) {
  final Printed printed = printOrders(
    ordersReport(
      children ??
          <ScopeNode>[_heading, linesOf(groups: groups, footer: listFooter)],
      groups: root,
      page: page,
    ),
    orders,
  );
  expect(printed.problems, isEmpty);
  return printed.lines;
}

void main() {
  group('keepTogether', () {
    test('moves a group that fits a page, and only the group', () {
      final List<Map<String, Object?>> orders = <Map<String, Object?>>[
        _order('1', 'xxyy'),
      ];
      expect(_pages(<GroupLevel>[_vat()], orders), <String>[
        'no:1 h:1.0 line:a line:b h:1.0',
        'line:c line:d',
      ]);
      expect(_pages(<GroupLevel>[_vat(keep: true)], orders), <String>[
        'no:1 h:1.0 line:a line:b',
        'h:1.0 line:c line:d',
      ]);
    });

    test('counts the footer', () {
      expect(
          _pages(<GroupLevel>[
            _vat(keep: true, footer: true)
          ], <Map<String, Object?>>[
            _order('1', 'x'),
            _order('2', 'x'),
          ]),
          <String>[
            // The order's own heading stays where it is.
            'no:1 h:0.5 line:a f:0.5 no:2',
            'h:0.5 line:a f:0.5',
          ]);
    });

    test('splits a group taller than a page, where it stands', () {
      expect(
          _pages(<GroupLevel>[
            _vat(keep: true)
          ], <Map<String, Object?>>[
            _order('1', 'xxxxx'),
          ]),
          <String>[
            'no:1 h:2.5 line:a line:b line:c',
            'line:d line:e',
          ]);
    });

    test('takes the repeated headers above it into account', () {
      // Header and three lines fit a page, but not below the order's own header.
      final List<GroupLevel> root = <GroupLevel>[
        groupBy('order', r'$F{no}', header: _t('o', r'$F{no}'), reprint: true),
      ];
      expect(
          _pages(<GroupLevel>[_vat(keep: true)],
              <Map<String, Object?>>[_order('1', 'xxyyyy')],
              root: root,
              children: <ScopeNode>[
                linesOf(groups: <GroupLevel>[_vat(keep: true)]),
              ]),
          <String>[
            'o:1 h:1.0 line:a line:b h:2.0',
            'o:1 line:c line:d line:e line:f',
          ]);
      expect(
          _pages(const <GroupLevel>[],
              <Map<String, Object?>>[_order('1', 'xxyyy')],
              root: root,
              children: <ScopeNode>[
                linesOf(groups: <GroupLevel>[_vat(keep: true)]),
              ]),
          <String>[
            'o:1 h:1.0 line:a line:b',
            'o:1 h:1.5 line:c line:d line:e',
          ]);
    });

    test('a group that fills a page exactly is not split by rounding', () {
      // Three bands of a third of 100.7 add up to a hair more than that.
      const double body = 100.7;
      const double third = body / 3;
      expect(third + third + third, greaterThan(body));
      expect(
          _pages(
            const <GroupLevel>[],
            <Map<String, Object?>>[_order('1', 'xxyy')],
            page: const PageFormat(
                width: 500, height: body, margins: JetEdgeInsets.all(0)),
            children: <ScopeNode>[
              linesOf(
                groups: <GroupLevel>[
                  groupBy('vat', r'$F{vat}',
                      header: _t('h', _sum),
                      headerHeight: third,
                      keepTogether: true),
                ],
                children: <ScopeNode>[
                  BandNode(band('line', BandType.detail, _t('line', r'$F{n}'),
                      height: third)),
                ],
              ),
            ],
          ),
          <String>['h:1.0 line:a line:b', 'h:1.0 line:c line:d']);
    });
  });

  group('reprintHeaderOnEachPage', () {
    test('repeats the header with the whole total', () {
      expect(
          _pages(<GroupLevel>[
            _vat(reprint: true)
          ], <Map<String, Object?>>[
            _order('1', 'xxxxxyy'),
          ]),
          <String>[
            'no:1 h:2.5 line:a line:b line:c',
            'h:2.5 line:d line:e h:1.0 line:f',
            'h:1.0 line:g',
          ]);
    });

    test('never after the group ended, with or without a footer', () {
      for (final bool footer in <bool>[false, true]) {
        final List<String> pages = _pages(
          <GroupLevel>[_vat(reprint: true, footer: footer)],
          <Map<String, Object?>>[
            _order('1', footer ? 'xx' : 'xxx'),
            _order('2', 'x'),
          ],
        );
        expect(pages.last, startsWith('no:2 h:0.5 line:a'),
            reason: 'footer: $footer');
        expect(pages, hasLength(2));
      }
    });

    test('nor above the footer of its own list', () {
      expect(
          _pages(
            <GroupLevel>[_vat(reprint: true)],
            <Map<String, Object?>>[_order('1', 'xxx')],
            listFooter: _t('end', _sum),
          ),
          <String>['no:1 h:1.5 line:a line:b line:c', 'end:1.5']);
    });

    test('below the headers that repeat around it', () {
      expect(
          _pages(
            const <GroupLevel>[],
            <Map<String, Object?>>[
              order('1', <Map<String, Object?>>[
                line('a', 'x', 0.5, parts: <(String, num)>[
                  for (int i = 0; i < 4; i++) ('p', 0.25),
                ]),
              ]),
            ],
            root: <GroupLevel>[
              groupBy('order', r'$F{no}',
                  header: _t('o', r'$F{no}'), reprint: true),
            ],
            children: <ScopeNode>[
              linesOf(
                groups: <GroupLevel>[_vat(reprint: true)],
                children: <ScopeNode>[
                  linesOf(
                    id: 'parts',
                    field: 'parts',
                    groups: <GroupLevel>[
                      groupBy('part', r'$F{p}',
                          header: _t('p', r'FORMAT(SUM($F{w}), "0.0")'),
                          reprint: true),
                    ],
                    children: <ScopeNode>[
                      BandNode(band('w', BandType.detail, _t('w', r'$F{p}'))),
                    ],
                  ),
                ],
              ),
            ],
          ),
          <String>[
            'o:1 h:0.5 p:1.0 w:p w:p',
            'o:1 h:0.5 p:1.0 w:p w:p',
          ]);
    });
  });

  group('startNewPage', () {
    test('starts a page for every group of a list but its first', () {
      for (final bool footer in <bool>[false, true]) {
        final String f = footer ? ' f:0.5' : '';
        expect(
            _pages(
              <GroupLevel>[_vat(newPage: true, footer: footer)],
              <Map<String, Object?>>[_order('1', 'xy'), _order('2', 'y')],
              page: const PageFormat(
                  width: 500, height: 800, margins: JetEdgeInsets.all(10)),
              listFooter: _t('end', '"-"'),
            ),
            <String>[
              'no:1 h:0.5 line:a$f',
              'h:0.5 line:b$f end:- no:2 h:0.5 line:a$f end:-',
            ]);
      }
    });

    test('takes the outer header along, and repeats only open ones', () {
      expect(
          _pages(
            <GroupLevel>[_vat(reprint: true), _kind(newPage: true)],
            <Map<String, Object?>>[_order('1', 'xxy', kinds: 'pqq')],
          ),
          <String>[
            'no:1 h:1.0 k:p line:a',
            'h:1.0 k:q line:b',
            'h:0.5 k:q line:c',
          ]);
    });

    test('leaves an outer header that has no room above a kept group', () {
      // Above the break, the outer header would be alone on its page.
      expect(
          _pages(
            <GroupLevel>[_vat(), _kind(keep: true, newPage: true)],
            <Map<String, Object?>>[_order('1', 'xyyyy', kinds: 'ppppp')],
          ),
          <String>[
            'no:1 h:0.5 k:p line:a h:2.0',
            'k:p line:b line:c line:d line:e',
          ]);
    });

    test('once, when both levels ask for a page', () {
      expect(
          _pages(
            <GroupLevel>[_vat(newPage: true), _kind(newPage: true)],
            <Map<String, Object?>>[_order('1', 'xy', kinds: 'pp')],
          ),
          <String>['no:1 h:0.5 k:p line:a', 'h:0.5 k:p line:b']);
    });

    test('does nothing without a header that prints', () {
      expect(
          _pages(<GroupLevel>[
            groupBy('vat', r'$F{vat}',
                footer: _t('f', '"-"'), startNewPage: true),
          ], <Map<String, Object?>>[
            _order('1', 'xy'),
          ]),
          <String>['no:1 line:a f:- line:b f:-']);
    });
  });

  group('two levels', () {
    test('an outer header is not left alone below a page of others', () {
      expect(
          _pages(
            <GroupLevel>[_vat(), _kind()],
            <Map<String, Object?>>[_order('1', 'xy', kinds: 'pp')],
          ),
          <String>['no:1 h:0.5 k:p line:a', 'h:0.5 k:p line:b']);
    });

    test('nor when the inner group moves to stay whole', () {
      expect(
          _pages(
            <GroupLevel>[_vat(), _kind(keep: true)],
            <Map<String, Object?>>[_order('1', 'xyy', kinds: 'ppp')],
            children: <ScopeNode>[
              linesOf(groups: <GroupLevel>[_vat(), _kind(keep: true)]),
            ],
          ),
          <String>['h:0.5 k:p line:a', 'h:1.0 k:p line:b line:c']);
    });

    test('the innermost header may be the last band of a page, as at the root',
        () {
      expect(
          _pages(
            <GroupLevel>[_vat()],
            <Map<String, Object?>>[_order('1', 'xxy')],
          ),
          <String>['no:1 h:1.0 line:a line:b h:0.5', 'line:c']);
    });

    test('the last header of the main rows stays above the list, as before',
        () {
      expect(
          _pages(
            const <GroupLevel>[],
            <Map<String, Object?>>[_order('1', 'xxx'), _order('2', 'y')],
            root: <GroupLevel>[
              groupBy('order', r'$F{no}', header: _t('o', r'$F{no}')),
            ],
            children: <ScopeNode>[
              linesOf(groups: <GroupLevel>[_vat(keep: true)]),
            ],
            page: const PageFormat(
                width: 500, height: 140, margins: JetEdgeInsets.all(10)),
          ),
          <String>['o:1 h:1.5 line:a line:b line:c o:2', 'h:0.5 line:a']);
    });
  });

  test('roll paper breaks only where a group asks for a page', () {
    const PageFormat roll = PageFormat(
        width: 500,
        height: 60,
        margins: JetEdgeInsets.all(10),
        continuous: true);
    final List<Map<String, Object?>> orders = <Map<String, Object?>>[
      _order('1', 'xxxxyyyy'),
    ];
    expect(
        _pages(<GroupLevel>[_vat(keep: true, reprint: true)], orders,
            page: roll),
        hasLength(1));
    expect(
        _pages(<GroupLevel>[_vat(newPage: true)], orders, page: roll), <String>[
      'no:1 h:2.0 line:a line:b line:c line:d',
      'h:2.0 line:e line:f line:g line:h',
    ]);
  });

  test('an invoice with a page per VAT rate carries its total through', () {
    final Printed printed = printOrders(
      ordersReport(
        <ScopeNode>[
          linesOf(groups: <GroupLevel>[_vat(newPage: true)]),
        ],
        groups: <GroupLevel>[
          groupBy('invoice', r'$F{no}',
              header: _t('no', r'$F{no}'), startNewPage: true),
        ],
        furniture: PageFurniture(
          pageHeader: band(
              'ph', BandType.pageHeader, _t('brought', r'BROUGHT(SUM($F{w}))')),
          pageFooter: band('pf', BandType.pageFooter, <ReportElement>[
            cell('carried', r'CARRIED(SUM($F{w}))'),
            cell('page', r'SUM($F{w})'),
            cell('of',
                r'$V{SECTION_PAGE_NUMBER} + " of " + $V{SECTION_PAGE_COUNT}'),
          ]),
        ),
      ),
      <Map<String, Object?>>[
        order('1', <Map<String, Object?>>[
          line('a', 'x', 0.5, parts: <(String, num)>[('p', 1.25)]),
          line('b', 'y', 0.5, parts: <(String, num)>[('p', 2.5)]),
          line('c', 'z', 0.5, parts: <(String, num)>[('p', 4.5)]),
        ]),
        order('2', <Map<String, Object?>>[
          line('d', 'z', 0.5, parts: <(String, num)>[('p', 8.25)]),
        ]),
      ],
    );
    expect(printed.pages, hasLength(4));
    expect(printed.numbers('page'), <double>[1.25, 2.5, 4.5, 8.25]);
    expect(printed.numbers('carried'), <double>[1.25, 3.75, 8.25, 8.25]);
    expect(printed.numbers('brought').skip(1).take(2), <double>[1.25, 3.75]);
    expect(
        printed.texts('of'), <String>['1 of 3', '2 of 3', '3 of 3', '1 of 1']);
  });

  test('a switch without a header band is reported as having no effect', () {
    final Printed printed = printOrders(
      ordersReport(<ScopeNode>[
        linesOf(groups: <GroupLevel>[
          groupBy('vat', r'$F{vat}',
              footer: _t('f', '"-"'), keepTogether: true),
        ]),
      ]),
      <Map<String, Object?>>[_order('1', 'x')],
    );
    expect(printed.diagnostics.single.message,
        contains('group "Group vat" sets keepTogether'));
  });

  test('a print callback sees the name of a nested group', () {
    final Set<String?> names = <String?>{};
    const JetReportEngine().renderDefinition(
      ordersReport(<ScopeNode>[
        linesOf(groups: <GroupLevel>[_vat(footer: true)]),
      ]),
      JetInMemoryDataSource(<Map<String, Object?>>[_order('1', 'x')],
          fields: orderFields),
      options: RenderOptions(
        onElementPrint: (ReportElement e, ElementPrintContext c) {
          names.add('${e.id} ${c.bandName}');
          return e;
        },
      ),
    ).pageAt(0);
    expect(names, containsAll(<String>['h Group vat', 'f Group vat']));
  });
}
