// What fill tells layout about the groups of a nested list: where each begins
// and ends in the band list, and where a page starts (decision 0015, point 6).
import 'package:flutter_test/flutter_test.dart';
import 'package:jet_print/jet_print.dart';
import 'package:jet_print/src/rendering/fill/filled_report.dart';
import 'package:jet_print/src/rendering/fill/report_filler.dart';

import '../../support/nested_list_report.dart';

final List<ReportElement> _text = <ReportElement>[cell('t', '"-"')];

GroupLevel _vat({bool startNewPage = false, bool header = true}) =>
    groupBy('vat', r'$F{vat}',
        header: header ? _text : null,
        footer: _text,
        startNewPage: startNewPage);

GroupLevel _kind({bool startNewPage = false}) =>
    groupBy('kind', r'$F{kind}', header: _text, startNewPage: startNewPage);

final List<Map<String, Object?>> _orders = <Map<String, Object?>>[
  order('1', <Map<String, Object?>>[
    line('a', '10', 1, kind: 'x'),
    line('b', '10', 1, kind: 'y'),
    line('c', '20', 1, kind: 'y'),
  ]),
  order('2', <Map<String, Object?>>[line('d', '20', 1, kind: 'y')]),
];

/// Each span as `group start-end`, with `*` and the band its page starts at.
List<String> _spans(List<ScopeNode> children) {
  final FilledReport report = ReportFiller()
      .fillDefinition(ordersReport(children),
          JetInMemoryDataSource(_orders, fields: orderFields))
      .report;
  for (final NestedGroupSpan s in report.nestedGroups) {
    expect(report.bands[s.start].type, BandType.groupHeader);
    expect(report.bands[s.start].group, s.level.id);
  }
  return <String>[
    for (final NestedGroupSpan s in report.nestedGroups)
      '${s.level.id} ${s.start}-${s.end}${s.pageStart == null ? '' : '*${s.pageStart}'}',
  ];
}

void main() {
  test('a span runs from the header to the last band of the group', () {
    // hv hk a hk b fv | hv hk c fv || hv hk d fv
    expect(
        _spans(<ScopeNode>[
          linesOf(groups: <GroupLevel>[_vat(), _kind()]),
        ]),
        <String>[
          'vat 0-6', 'kind 1-3', 'kind 3-5', //
          'vat 6-10', 'kind 7-9',
          'vat 10-14', 'kind 11-13',
        ]);
  });

  test('each group that starts a page names the outermost header', () {
    expect(
        _spans(<ScopeNode>[
          linesOf(groups: <GroupLevel>[
            _vat(startNewPage: true),
            _kind(startNewPage: true),
          ]),
        ]),
        <String>[
          'vat 0-6', 'kind 1-3', 'kind 3-5*3', //
          'vat 6-10*6', 'kind 7-9*6',
          // The first group of the next order stays under that order's heading.
          'vat 10-14', 'kind 11-13',
        ]);
  });

  test('an inner group moves the outer header with it', () {
    expect(
        _spans(<ScopeNode>[
          linesOf(groups: <GroupLevel>[_vat(), _kind(startNewPage: true)]),
        ]),
        containsAll(<String>['kind 3-5*3', 'vat 6-10', 'kind 7-9*6']));
  });

  test('a group without a header has no span', () {
    expect(
        _spans(<ScopeNode>[
          linesOf(groups: <GroupLevel>[
            _vat(header: false, startNewPage: true),
            _kind(),
          ]),
        ]),
        <String>['kind 0-2', 'kind 2-4', 'kind 5-7', 'kind 8-10']);
  });

  test('a crosstab printed before the rows moves every span', () {
    final List<ScopeNode> lines = <ScopeNode>[
      linesOf(groups: <GroupLevel>[_vat()]),
    ];
    const CrosstabNode crosstab = CrosstabNode(Crosstab(
      id: 'x',
      name: 'x',
      rowGroups: <CrosstabGroup>[
        CrosstabGroup(id: 'xr', name: 'r', expression: r'$F{no}'),
      ],
      columnGroups: <CrosstabGroup>[
        CrosstabGroup(id: 'xc', name: 'c', expression: '"c"'),
      ],
      measures: <CrosstabMeasure>[
        CrosstabMeasure(
            id: 'xm',
            name: 'm',
            expression: r'$F{amt}',
            aggregate: JetCalculation.sum),
      ],
    ));
    expect(_spans(lines), <String>['vat 0-4', 'vat 4-7', 'vat 7-10']);
    final List<String> moved = _spans(<ScopeNode>[crosstab, ...lines]);
    final int by = int.parse(moved.first.split(' ').last.split('-').first);
    expect(by, greaterThan(0));
    expect(moved, <String>[
      'vat $by-${by + 4}', 'vat ${by + 4}-${by + 7}', //
      'vat ${by + 7}-${by + 10}',
    ]);
  });
}
