// The footer of a nested list totals its list wherever the aggregate stands in
// the expression, as every other total band does (decision 0015).
import 'package:flutter_test/flutter_test.dart';
import 'package:jet_print/jet_print.dart';

import '../../support/nested_list_report.dart';

ReportDefinition _footer(Map<String, String> texts, {String? format}) =>
    ordersReport(<ScopeNode>[
      linesOf(footer: <ReportElement>[
        for (final MapEntry<String, String> e in texts.entries)
          cell(e.key, e.value, format: format),
      ]),
    ]);

final List<Map<String, Object?>> _orders = <Map<String, Object?>>[
  order('1', <Map<String, Object?>>[
    line('a', '10', 1.25, parts: <(String, num)>[('p', 0.5), ('q', 1)]),
    line('b', '20', 2.5, parts: <(String, num)>[('r', 2)]),
  ]),
  order('2', <Map<String, Object?>>[line('c', '10', 4.75)]),
];

int _version(ReportDefinition def) =>
    JetReportFormat.encodeDefinition(def)['schemaVersion']! as int;

void main() {
  test('an aggregate inside arithmetic or a function totals the list', () {
    final Printed printed = printOrders(
      _footer(<String, String>{
        'whole': r'SUM($F{amt})',
        'plus': r'SUM($F{amt}) + 500.5',
        'max': r'ROUND(MAX($F{amt}), 2)',
        'two': r'MAX($F{amt}) - MIN($F{amt}) + 0.5',
        'formatted': r'FORMAT(SUM($F{amt}), "0.00")',
        'deep': r'SUM($F{w}) * 1.5',
        'none': r'"SUM($F{amt})"',
      }),
      _orders,
    );
    expect(printed.numbers('whole'), <double>[3.75, 4.75]);
    expect(printed.numbers('plus'), <double>[504.25, 505.25]);
    // The order has an `amt` of its own, 99.5, which 1.1.0 printed here.
    expect(printed.numbers('max'), <double>[2.5, 4.75]);
    expect(printed.numbers('two'), <double>[1.75, 0.5]);
    expect(printed.texts('formatted'), <String>['3.75', '4.75']);
    expect(printed.numbers('deep').first, 5.25);
    expect(printed.texts('none').first, r'SUM($F{amt})');
    expect(printed.problems, isEmpty);
  });

  test('the rest of the expression still reads the order', () {
    final Printed printed = printOrders(
        _footer(<String, String>{'t': r'$F{amt} - SUM($F{amt})'}), _orders);
    expect(printed.numbers('t'), <double>[95.75, 94.75]);
  });

  test('a total used twice is reported as short once', () {
    final Printed printed = printOrders(
      _footer(<String, String>{
        'a': r'SUM($F{amt})',
        'b': r'SUM($F{amt}) + 0.5',
      }),
      <Map<String, Object?>>[
        order('1', <Map<String, Object?>>[
          line('a', '10', 1.25),
          line('b', '10', 'text'),
        ]),
      ],
    );
    expect(printed.numbers('b'), <double>[1.75]);
    expect(printed.problems, hasLength(1));
    expect(printed.problems.single, contains('1 non-numeric value(s)'));
  });

  group('file format', () {
    test('a total inside a larger expression stamps version 4', () {
      expect(_version(_footer(<String, String>{'t': r'SUM($F{amt}) + 1'})), 4);
      final ReportDefinition deep = ordersReport(<ScopeNode>[
        linesOf(children: <ScopeNode>[
          linesOf(
              id: 'parts',
              field: 'parts',
              footer: <ReportElement>[cell('t', r'ROUND(MAX($F{w}), 2)')]),
        ]),
      ]);
      expect(_version(deep), 4);
    });

    test('what 1.x prints the same stays at version 2', () {
      for (final String e in <String>[
        r'SUM($F{amt})',
        r'(SUM($F{amt}))',
        r'MAX($F{amt}, 3)',
        r'$F{no}',
        'SUM(',
      ]) {
        expect(_version(_footer(<String, String>{'t': e})), 2, reason: e);
      }
    });
  });
}
