// `Watermark.expression` (#136, decision 0010): a watermark whose text is
// computed once per render, from the report's parameters.
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:jet_print/jet_print.dart';
import 'package:jet_print/src/rendering/engine/rendered_report.dart'
    show frameOf;
import 'package:jet_print/src/rendering/frame/primitive.dart';
import 'package:jet_print/src/rendering/text/text_measurer.dart';

/// Two pages long, so "the same on every page" can be seen.
RenderedReport _render(
  Watermark watermark, {
  Map<String, Object?> params = const <String, Object?>{},
  Object? defaultValue,
  List<JetFunction> functions = const <JetFunction>[],
}) {
  final RenderedReport report = const JetReportEngine().renderDefinition(
    ReportDefinition(
      name: 'watermark',
      page: const PageFormat(
          width: 300, height: 100, margins: JetEdgeInsets.all(10)),
      parameters: <ReportParameter>[
        ReportParameter(
            name: 'status',
            type: JetFieldType.string,
            defaultValue: defaultValue),
      ],
      furniture: PageFurniture(watermark: watermark),
      body: const ReportBody(
        root: DetailScope(id: 'root', children: <ScopeNode>[
          BandNode(Band(id: 'd', type: BandType.detail, height: 60)),
        ]),
      ),
    ),
    JetInMemoryDataSource(const <Map<String, Object?>>[
      <String, Object?>{'a': 1},
      <String, Object?>{'a': 2},
    ]),
    options: RenderOptions(parameters: params, functions: functions),
  );
  expect(report.pageCount, 2);
  return report;
}

/// The watermark text of each page; null where a page has none.
List<String?> _marks(RenderedReport report) => <String?>[
      for (int i = 0; i < report.pageCount; i++)
        frameOf(report.pageAt(i))
            .primitives
            .whereType<TextRunPrimitive>()
            .where((TextRunPrimitive p) => p.rotation != 0)
            .map((TextRunPrimitive p) =>
                p.lines.map((TextLine l) => l.text).join(' '))
            .firstOrNull,
    ];

List<String> _messages(RenderedReport report) =>
    report.diagnostics.entries.map((Diagnostic d) => d.message).toList();

const Watermark _status = Watermark(expression: r'$P{status}');

void main() {
  test('prints the parameter of this render on every page', () {
    final RenderedReport report =
        _render(_status, params: <String, Object?>{'status': 'CANCELLED'});
    expect(_marks(report), <String>['CANCELLED', 'CANCELLED']);
    expect(report.diagnostics.entries, isEmpty);
  });

  test('a parameter the host leaves out uses its default', () {
    expect(_marks(_render(_status, defaultValue: 'DRAFT')),
        <String>['DRAFT', 'DRAFT']);
  });

  test('an empty result prints no watermark, not even the image', () {
    for (final Object? value in <Object?>[null, '', '  ']) {
      final RenderedReport report = _render(
          _status.copyWith(
              imageBytes: Uint8List.fromList(<int>[1, 2, 3]), text: 'unused'),
          params: <String, Object?>{'status': value});
      expect(_marks(report), <String?>[null, null]);
      expect(frameOf(report.pageAt(0)).primitives.whereType<ImagePrimitive>(),
          isEmpty);
    }
  });

  test('operators, built-in and host functions work', () {
    const JetFunction local = JetFunction(
        name: 'LOCAL', minArgs: 1, maxArgs: 1, evaluate: _localized);
    expect(
        _marks(_render(
            const Watermark(expression: r'UPPER(LOCAL($P{status})) + "!"'),
            params: <String, Object?>{'status': 'copy'},
            functions: const <JetFunction>[local])),
        <String>['X-COPY!', 'X-COPY!']);
  });

  test('a fixed text that looks like an expression prints as it did', () {
    for (final String text in <String>[r'$P{status}', r'{$P{status}}']) {
      expect(
          _marks(_render(Watermark(text: text),
              params: <String, Object?>{'status': 'CANCELLED'})),
          <String>[text, text]);
    }
  });

  test('a parameter nobody declares or passes is named, not just left out', () {
    const Watermark typo = Watermark(expression: r'$P{stauts}');
    final RenderedReport report =
        _render(typo, params: <String, Object?>{'status': 'CANCELLED'});
    expect(_marks(report), <String?>[null, null]);
    expect(_messages(report), <String>[
      'watermark reads parameter "stauts", which is neither declared nor passed'
    ]);
    expect(
        _marks(_render(typo, params: <String, Object?>{
          'status': '',
          'stauts': 'CANCELLED',
        })),
        <String>['CANCELLED', 'CANCELLED'],
        reason: 'an undeclared parameter the host passes works, as in a text');
  });

  group('a failure prints !ERR and is diagnosed once', () {
    void expectFailure(String expression, String message) {
      final RenderedReport report = _render(Watermark(expression: expression),
          params: <String, Object?>{'status': 'x'});
      expect(_marks(report), <String>['!ERR', '!ERR']);
      expect(_messages(report), <String>[message]);
    }

    test('does not parse', () {
      final RenderedReport report = _render(
          const Watermark(expression: r'$P{status} +'),
          params: <String, Object?>{'status': 'x'});
      expect(_marks(report), <String>['!ERR', '!ERR']);
      expect(
          _messages(report).single, startsWith('watermark failed to parse: '));
    });

    test('does not evaluate', () {
      expectFailure(
          'NOPE(1)', 'watermark failed to evaluate: Unknown function "NOPE"');
    });

    test('reads a field or a variable', () {
      expectFailure(
          r'$F{a} + $V{PAGE_NUMBER}',
          'watermark reads a, PAGE_NUMBER, but only parameters are available '
              'to a watermark');
    });
  });

  group('validate', () {
    List<String> errors(String expression, {List<JetFunction>? functions}) =>
        validate(
                ReportDefinition(
                  name: 'v',
                  page: PageFormat.a4Portrait,
                  furniture: PageFurniture(
                      watermark: Watermark(expression: expression)),
                  body: const ReportBody(root: DetailScope(id: 'root')),
                ),
                functions: functions)
            .where((Diagnostic d) => d.severity == DiagnosticSeverity.error)
            .map((Diagnostic d) => d.message)
            .toList();

    test('accepts parameters', () {
      expect(errors(r'UPPER($P{status})', functions: const <JetFunction>[]),
          isEmpty);
    });
    test('warns about a parameter the report does not declare', () {
      expect(
          validate(const ReportDefinition(
            name: 'v',
            page: PageFormat.a4Portrait,
            furniture:
                PageFurniture(watermark: Watermark(expression: r'$P{typo}')),
            body: ReportBody(root: DetailScope(id: 'root')),
          )).map((Diagnostic d) => (d.severity, d.message)),
          <(DiagnosticSeverity, String)>[
            (
              DiagnosticSeverity.warning,
              'watermark reads parameter "typo", which the report does not '
                  'declare'
            )
          ]);
    });
    test('reports what would print !ERR', () {
      expect(errors(r'$P{status} +').single,
          startsWith('watermark failed to parse: '));
      expect(errors(r'$F{a}'), <String>[
        'watermark reads a, but only parameters are available to a watermark'
      ]);
      expect(errors('NOPE()', functions: const <JetFunction>[]),
          <String>['watermark calls unknown function "NOPE"']);
    });
  });
}

JetValue _localized(List<JetValue> args) =>
    JetString('x-${(args.single as JetString).value}');
