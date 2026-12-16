// validate(functions:) — a call to a name that is neither built in nor in the
// host's list (#135, decision 0009 point 8).
import 'package:flutter_test/flutter_test.dart';
import 'package:jet_print/jet_print.dart';

const JetRect _r = JetRect(x: 0, y: 0, width: 100, height: 16);

JetValue _blank(List<JetValue> _) => const JetString('');

const JetFunction _known =
    JetFunction(name: 'KNOWN', minArgs: 0, maxArgs: null, evaluate: _blank);

ReportDefinition _def({
  String text = '"x"',
  List<ReportElement> more = const <ReportElement>[],
  BoolProperty bandVisible = const BoolProperty(),
  List<ReportVariable> variables = const <ReportVariable>[],
  List<GroupLevel> groups = const <GroupLevel>[],
  List<ScopeNode> nodes = const <ScopeNode>[],
}) =>
    ReportDefinition(
      name: 'v',
      page: PageFormat.a4Portrait,
      variables: variables,
      body: ReportBody(
        root: DetailScope(id: 'root', groups: groups, children: <ScopeNode>[
          BandNode(Band(
            id: 'd',
            type: BandType.detail,
            height: 200,
            visible: bandVisible,
            elements: <ReportElement>[
              TextElement(id: 't', bounds: _r, text: '', expression: text),
              ...more,
            ],
          )),
          ...nodes,
        ]),
      ),
    );

List<Diagnostic> _unknown(ReportDefinition def,
        {List<JetFunction>? functions}) =>
    validate(def, functions: functions)
        .where((Diagnostic d) => d.message.contains('unknown function'))
        .toList();

void main() {
  test('without a list validate says nothing about names', () {
    expect(_unknown(_def(text: 'NOPE(1)')), isEmpty);
  });

  test('with a list an unknown name is an error on its element', () {
    final Diagnostic d =
        _unknown(_def(text: 'NOPE(1)'), functions: const <JetFunction>[])
            .single;
    expect(d.severity, DiagnosticSeverity.error);
    expect(d.elementId, 't');
    expect(d.message, 'element "t" calls unknown function "NOPE"');
  });

  test('built-ins, aggregates and the listed functions are known', () {
    expect(
        _unknown(_def(text: r'KNOWN(ROUND(SUM($F{a}), 2), COUNT($F{a}))'),
            functions: const <JetFunction>[_known]),
        isEmpty);
  });

  test('each name is reported once per owner, wherever it sits', () {
    expect(
        _unknown(_def(text: r'IF(A(1) > 0, B(A(2)), -C($P{x}))'),
            functions: const <JetFunction>[]).map((Diagnostic d) => d.message),
        <String>[
          'element "t" calls unknown function "A"',
          'element "t" calls unknown function "B"',
          'element "t" calls unknown function "C"',
        ]);
  });

  test('every place an expression can sit is read', () {
    final List<Diagnostic> found = _unknown(
      _def(
        more: const <ReportElement>[
          TextElement(
              id: 'v',
              bounds: _r,
              text: 'x',
              visible: BoolProperty(expression: 'F1()')),
          ChartElement(
              id: 'c',
              bounds: _r,
              chartType: ChartType.bar,
              collectionField: 'rows',
              valueExpression: 'F2()',
              categoryExpression: 'F3()'),
        ],
        bandVisible: const BoolProperty(expression: 'F4()'),
        variables: const <ReportVariable>[
          ReportVariable(
              name: 'w', expression: 'F5()', calculation: JetCalculation.sum),
        ],
        groups: const <GroupLevel>[
          GroupLevel(id: 'g', name: 'g', key: 'F6()'),
        ],
        nodes: const <ScopeNode>[
          NestedScope(DetailScope(
              id: 'n',
              collectionField: 'lines',
              totals: <ScopeTotal>[
                ScopeTotal('tot', 'SUM(F7())'),
              ])),
          CrosstabNode(Crosstab(
            id: 'x',
            visible: BoolProperty(expression: 'F8()'),
            rowGroups: <CrosstabGroup>[
              CrosstabGroup(id: 'r', name: 'r', expression: 'F9()'),
            ],
            columnGroups: <CrosstabGroup>[
              CrosstabGroup(id: 'k', name: 'k', expression: 'F10()'),
            ],
            measures: <CrosstabMeasure>[
              CrosstabMeasure(
                  id: 'm',
                  name: 'm',
                  expression: 'F11()',
                  aggregate: JetCalculation.sum),
            ],
          )),
        ],
      ),
      functions: const <JetFunction>[],
    );
    expect(
        found.map((Diagnostic d) =>
            RegExp(r'"(F\d+)"').firstMatch(d.message)!.group(1)),
        unorderedEquals(<String>[for (int i = 1; i <= 11; i++) 'F$i']));
  });

  test('an expression that does not parse is left to the other checks', () {
    expect(_unknown(_def(text: 'NOPE('), functions: const <JetFunction>[]),
        isEmpty);
  });
}
