// What `validate` says about a nested list: its groups and several bands per
// record are ordinary, and a total is checked against the list's fields
// (decision 0015, point 9).
import 'package:flutter_test/flutter_test.dart';
import 'package:jet_print/jet_print.dart';

import '../support/nested_list_report.dart';

const JetDataSchema _schema = JetDataSchema(name: 's', fields: orderFields);

List<Diagnostic> _check(
  List<ScopeNode> children, {
  List<ReportVariable> variables = const <ReportVariable>[],
}) =>
    validate(ordersReport(children, variables: variables), schema: _schema);

List<Diagnostic> _totals(String header, [String? footer]) => _check(<ScopeNode>[
      linesOf(groups: <GroupLevel>[
        groupBy('vat', r'$F{vat}',
            header: <ReportElement>[cell('h', header)],
            footer: footer == null ? null : <ReportElement>[cell('f', footer)]),
      ]),
    ]);

void main() {
  test('a list with groups and two bands per record has nothing to report', () {
    expect(
        _check(<ScopeNode>[
          linesOf(
            groups: <GroupLevel>[
              groupBy('vat', r'$F{vat}',
                  header: <ReportElement>[cell('h', r'$F{vat}')]),
            ],
            children: <ScopeNode>[
              for (final String id in <String>['a', 'b'])
                BandNode(band(id, BandType.detail,
                    <ReportElement>[cell('$id.t', r'$F{n}')])),
            ],
          ),
        ]),
        isEmpty);
  });

  test('several bands per main row have nothing to report either', () {
    expect(
        _check(<ScopeNode>[
          for (final String id in <String>['a', 'b'])
            BandNode(band(id, BandType.detail, const <ReportElement>[])),
        ]),
        isEmpty);
  });

  test('accepts a total of the list or of a list below it, in both bands', () {
    for (final String e in <String>[
      r'SUM($F{amt})',
      r'ROUND(MAX($F{w}), 2)',
      r'SUM($F{amt}) + 1',
    ]) {
      expect(_totals(e, e), isEmpty, reason: e);
      // Without a schema too.
      expect(
          validate(ordersReport(<ScopeNode>[
            linesOf(groups: <GroupLevel>[
              groupBy('vat', r'$F{vat}', header: <ReportElement>[cell('h', e)]),
            ]),
          ])),
          isEmpty,
          reason: e);
    }
  });

  test('reports an unknown field, one of the order and an ambiguous one', () {
    for (final String e in <String>[
      r'SUM($F{gone})',
      r'SUM($F{no})',
      r'SUM($F{q}) + 1',
    ]) {
      final List<Diagnostic> found = _totals(e, e);
      expect(found.map((Diagnostic d) => d.elementId), <String>['h', 'f'],
          reason: e);
      expect(
          found.every((Diagnostic d) => d.severity == DiagnosticSeverity.error),
          isTrue);
    }
  });

  test('a variable cannot reset on a nested group, and is told why', () {
    final List<Diagnostic> found = _check(
      <ScopeNode>[
        linesOf(groups: <GroupLevel>[
          groupBy('vat', r'$F{vat}',
              header: <ReportElement>[cell('h', r'$F{vat}')]),
        ]),
      ],
      variables: const <ReportVariable>[
        ReportVariable(
          name: 'v',
          expression: r'$F{amt}',
          calculation: JetCalculation.sum,
          resetScope: VariableResetScope.group,
          resetGroup: 'vat',
        ),
      ],
    );
    expect(found, hasLength(1));
    expect(found.single.severity, DiagnosticSeverity.error);
    expect(
        found.single.message,
        'variable "v" resets on group "vat", which groups the nested list '
        '"lines"; a variable follows the main rows, so write the total into '
        "the group's header or footer instead");
  });

  test('a nested key that does not parse is an error', () {
    final List<Diagnostic> found = _check(<ScopeNode>[
      linesOf(groups: <GroupLevel>[groupBy('vat', r'$F{vat')]),
    ]);
    expect(found.single.message, startsWith('group "vat" key failed to parse'));
  });
}
