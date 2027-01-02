// RenderOptions.functions (#135, decision 0009): a host's own expression
// functions, from the options of one render to the text on the page.
//
// Written against the public barrel only for everything a host does; the frame
// helper is the one white-box import, to read the printed text.
import 'package:flutter_test/flutter_test.dart';
import 'package:jet_print/jet_print.dart';
import 'package:jet_print/src/rendering/engine/rendered_report.dart'
    show frameOf;
import 'package:jet_print/src/rendering/frame/primitive.dart';
import 'package:jet_print/src/rendering/text/text_measurer.dart';

const List<Map<String, Object?>> _rows = <Map<String, Object?>>[
  <String, Object?>{'amount': 2, 'note': null},
  <String, Object?>{'amount': 3, 'note': null},
];

TextElement _text(String id, String expression, {BoolProperty? visible}) =>
    TextElement(
      id: id,
      bounds: const JetRect(x: 0, y: 0, width: 360, height: 18),
      text: '',
      expression: expression,
      visible: visible ?? const BoolProperty(),
    );

ReportDefinition _def({
  String detail = '"row"',
  String summary = '"end"',
  String footer = '"page"',
  BoolProperty? visible,
}) =>
    ReportDefinition(
      name: 'functions',
      page: const PageFormat(
          width: 400, height: 300, margins: JetEdgeInsets.all(10)),
      furniture: PageFurniture(
        pageFooter: Band(
            id: 'pf',
            type: BandType.pageFooter,
            height: 20,
            elements: <ReportElement>[_text('footer', footer)]),
      ),
      body: ReportBody(
        summary: Band(
            id: 'sum',
            type: BandType.summary,
            height: 20,
            elements: <ReportElement>[_text('summary', summary)]),
        root: DetailScope(id: 'root', children: <ScopeNode>[
          BandNode(Band(
              id: 'd',
              type: BandType.detail,
              height: 20,
              elements: <ReportElement>[
                _text('detail', detail, visible: visible)
              ])),
        ]),
      ),
    );

RenderedReport _render(ReportDefinition def, List<JetFunction> functions) {
  final RenderedReport report = const JetReportEngine().renderDefinition(
    def,
    JetInMemoryDataSource(_rows),
    options: RenderOptions(functions: functions),
  );
  report.pageAt(0);
  return report;
}

List<String> _printed(RenderedReport report, String id) => <String>[
      for (final FramePrimitive p in frameOf(report.pageAt(0)).primitives)
        if (p is TextRunPrimitive && p.elementId == id)
          p.lines.map((TextLine l) => l.text).join(' '),
    ];

List<String> _messages(RenderedReport report) =>
    report.diagnostics.entries.map((Diagnostic d) => d.message).toList();

const List<String> _words = <String>[
  'zero',
  'one',
  'two',
  'three',
  'four',
  'five',
];

JetValue _inWords(List<JetValue> args) => switch (args.single) {
      JetNumber(:final double value) => JetString(_words[value.round()]),
      JetNull() => const JetString(''),
      _ => const JetError('INWORDS expects a number'),
    };

const JetFunction _inWordsFunction =
    JetFunction(name: 'INWORDS', minArgs: 1, maxArgs: 1, evaluate: _inWords);

JetFunction _named(String name, {int minArgs = 0, int? maxArgs}) => JetFunction(
      name: name,
      minArgs: minArgs,
      maxArgs: maxArgs,
      evaluate: (_) => const JetString('host'),
    );

void main() {
  test('a detail row prints the result of a host function', () {
    final RenderedReport report = _render(_def(detail: r'INWORDS($F{amount})'),
        const <JetFunction>[_inWordsFunction]);
    expect(_printed(report, 'detail'), <String>['two', 'three']);
    expect(report.diagnostics.entries, isEmpty);
  });

  test('the total a report sums itself prints in words', () {
    final RenderedReport report = _render(
        _def(summary: r'INWORDS(SUM($F{amount}))'),
        const <JetFunction>[_inWordsFunction]);
    expect(_printed(report, 'summary'), <String>['five']);
  });

  test('page furniture, evaluated when a page is built, has it too', () {
    final RenderedReport report = _render(
        _def(footer: 'INWORDS(1)'), const <JetFunction>[_inWordsFunction]);
    expect(_printed(report, 'footer'), <String>['one']);
  });

  test('a visible expression may call one', () {
    final RenderedReport report = _render(
        _def(visible: const BoolProperty(expression: r'ISBIG($F{amount})')),
        <JetFunction>[
          JetFunction(
            name: 'ISBIG',
            minArgs: 1,
            maxArgs: 1,
            evaluate: (List<JetValue> a) =>
                JetBool((a.single as JetNumber).value > 2),
          ),
        ]);
    expect(_printed(report, 'detail'), hasLength(1));
  });

  test('an empty field arrives as JetNull', () {
    final RenderedReport report = _render(
        _def(detail: r'INWORDS($F{note}) + "."'),
        const <JetFunction>[_inWordsFunction]);
    expect(_printed(report, 'detail'), <String>['.', '.']);
  });

  group('a failing call prints !ERR and names the function', () {
    void expectFailure(RenderedReport report, String message) {
      expect(_printed(report, 'detail'), <String>['!ERR', '!ERR']);
      expect(_messages(report), <String>['Expression error: $message']);
      expect(_printed(report, 'summary'), <String>['end'],
          reason: 'the rest of the report still prints');
    }

    test('too few and too many arguments never reach the function', () {
      expectFailure(
          _render(
              _def(detail: 'INWORDS()'), const <JetFunction>[_inWordsFunction]),
          'INWORDS expects 1 argument');
      expectFailure(
          _render(_def(detail: 'INWORDS(1, 2)'),
              const <JetFunction>[_inWordsFunction]),
          'INWORDS expects 1 argument');
    });

    test('the message states a range and an open end', () {
      expectFailure(
          _render(_def(detail: 'PAD()'),
              <JetFunction>[_named('PAD', minArgs: 1, maxArgs: 3)]),
          'PAD expects 1 to 3 arguments');
      expectFailure(
          _render(
              _def(detail: 'PAD(1)'), <JetFunction>[_named('PAD', minArgs: 2)]),
          'PAD expects at least 2 arguments');
      expectFailure(
          _render(
              _def(detail: 'PAD(1)'), <JetFunction>[_named('PAD', maxArgs: 0)]),
          'PAD expects 0 arguments');
    });

    test('an error the function returns', () {
      expectFailure(
          _render(_def(detail: '  INWORDS("x")'),
              const <JetFunction>[_inWordsFunction]),
          'INWORDS expects a number');
    });

    test('an error the function returns without its own name', () {
      expectFailure(
          _render(_def(detail: 'PAD()'), <JetFunction>[
            JetFunction(
                name: 'PAD',
                minArgs: 0,
                maxArgs: 0,
                evaluate: (_) => const JetError('expects a number')),
          ]),
          'PAD: expects a number');
    });

    test('an exception and an error it throws', () {
      for (final Object thrown in <Object>[
        const FormatException('bad'),
        StateError('bad'),
      ]) {
        expectFailure(
            _render(_def(detail: 'BOOM()'), <JetFunction>[
              JetFunction(
                  name: 'BOOM',
                  minArgs: 0,
                  maxArgs: 0,
                  evaluate: (_) => throw thrown),
            ]),
            'BOOM threw: $thrown');
      }
    });

    test('a function the host did not pass', () {
      expectFailure(_render(_def(detail: 'INWORDS(1)'), const <JetFunction>[]),
          'Unknown function "INWORDS"');
    });
  });

  group('a list the host got wrong throws when the render starts', () {
    Matcher refuses(String part) => throwsA(isA<ArgumentError>().having(
        (ArgumentError e) => '${e.message}', 'message', contains(part)));

    test('a reserved name', () {
      for (final String name in <String>['ROUND', 'MIN', 'SUM', 'COUNT']) {
        expect(() => _render(_def(), <JetFunction>[_named(name)]),
            refuses('"$name"'));
      }
    });

    test('a name the designer could not call', () {
      for (final String name in <String>['', 'inWords', '1ST', 'A-B', 'ÖZET']) {
        expect(() => _render(_def(), <JetFunction>[_named(name)]),
            refuses('"$name"'),
            reason: name);
      }
    });

    test('the same name twice', () {
      expect(() => _render(_def(), <JetFunction>[_named('A'), _named('A')]),
          refuses('"A"'));
    });

    test('an argument range nothing can satisfy', () {
      expect(
          () => _render(
              _def(), <JetFunction>[_named('A', minArgs: 2, maxArgs: 1)]),
          refuses('"A"'));
      expect(() => _render(_def(), <JetFunction>[_named('A', minArgs: -1)]),
          refuses('"A"'));
    });
  });

  test('a report keeps the call when saved, and nothing of the function', () {
    final ReportDefinition def = _def(detail: r'INWORDS($F{amount})');
    final String json = JetReportFormat.encodeDefinitionJson(def);
    expect(json, contains('INWORDS'));
    expect(JetReportFormat.decodeDefinitionJson(json), def);
  });

  test('a group header prints a label looked up from the group key', () {
    // api-friction entry 13: the class name is not a field of any row, and no
    // expression reads GroupLevel.name, which names the level, not the group.
    const Map<String, String> classes = <String, String>{
      '1': 'Dönen Varlıklar',
      '3': 'Kısa Vadeli Yabancı Kaynaklar',
    };
    final RenderedReport report = const JetReportEngine().renderDefinition(
      ReportDefinition(
        name: 'labels',
        page: const PageFormat(
            width: 400, height: 300, margins: JetEdgeInsets.all(10)),
        body: ReportBody(
          root: DetailScope(
            id: 'root',
            groups: <GroupLevel>[
              GroupLevel(
                id: 'class',
                name: 'Class',
                key: r'$F{class}',
                header: Band(
                    id: 'gh',
                    type: BandType.groupHeader,
                    height: 20,
                    elements: <ReportElement>[
                      _text(
                          'label', r'$F{class} + " — " + CLASSNAME($F{class})'),
                    ]),
              ),
            ],
            children: <ScopeNode>[
              BandNode(Band(
                  id: 'd',
                  type: BandType.detail,
                  height: 20,
                  elements: <ReportElement>[_text('row', r'$F{account}')])),
            ],
          ),
        ),
      ),
      JetInMemoryDataSource(const <Map<String, Object?>>[
        <String, Object?>{'class': '1', 'account': '100'},
        <String, Object?>{'class': '1', 'account': '102'},
        <String, Object?>{'class': '3', 'account': '320'},
      ]),
      options: RenderOptions(functions: <JetFunction>[
        JetFunction(
            name: 'CLASSNAME',
            minArgs: 1,
            maxArgs: 1,
            evaluate: (List<JetValue> args) => switch (args.single) {
                  JetString(:final String value) =>
                    JetString(classes[value] ?? ''),
                  _ => const JetError('CLASSNAME expects a class code'),
                }),
      ]),
    );
    expect(_printed(report, 'label'), <String>[
      '1 — Dönen Varlıklar',
      '3 — Kısa Vadeli Yabancı Kaynaklar',
    ]);
    expect(_messages(report), isEmpty);
  });
}
