// `ReportElement.printable` (#139, decision 0013): kept by every copy, saved
// only when false, and then at schema version 4.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:jet_print/jet_print.dart';

const JetRect _b = JetRect(x: 0, y: 0, width: 10, height: 10);

const List<ReportElement> _samples = <ReportElement>[
  TextElement(id: 'e', bounds: _b, text: 'x', printable: false),
  ShapeElement(
      id: 'e', bounds: _b, kind: ShapeKind.rectangle, printable: false),
  ImageElement(
      id: 'e', bounds: _b, source: FieldImageSource('f'), printable: false),
  BarcodeElement(
      id: 'e',
      bounds: _b,
      symbology: BarcodeSymbology.auto,
      data: '1',
      printable: false),
  ChartElement(
      id: 'e',
      bounds: _b,
      chartType: ChartType.bar,
      collectionField: 'c',
      valueExpression: r'$F{v}',
      printable: false),
];

ReportDefinition _def(ReportElement element) => ReportDefinition(
      name: 'd',
      page: PageFormat.a4Portrait,
      body: ReportBody(
        title: Band(
            id: 't',
            type: BandType.title,
            height: 20,
            elements: <ReportElement>[element]),
        root: const DetailScope(id: 'root'),
      ),
    );

Map<String, Object?> _elementJson(Map<String, Object?> report) =>
    (((report['body']! as Map<String, Object?>)['title']!
            as Map<String, Object?>)['elements']! as List<Object?>)
        .single! as Map<String, Object?>;

void main() {
  for (final ReportElement e in _samples) {
    group('${e.runtimeType}', () {
      test('every copy keeps it', () {
        expect(e.withName('n').printable, isFalse);
        expect(
            e.withVisible(const BoolProperty(value: false)).printable, isFalse);
        expect(
            e
                .withBounds(const JetRect(x: 1, y: 1, width: 2, height: 2))
                .printable,
            isFalse);
      });

      test('withPrintable replaces only it, and equality sees it', () {
        final ReportElement on = e.withPrintable(true);
        expect(on.runtimeType, e.runtimeType);
        expect(on.printable, isTrue);
        expect(on, isNot(e));
        expect(on.withPrintable(false), e);
      });

      test('false is saved at version 4 and read back', () {
        final Map<String, Object?> json =
            JetReportFormat.encodeDefinition(_def(e));
        expect(json['schemaVersion'], 4);
        expect(_elementJson(json)['printable'], isFalse);
        expect(JetReportFormat.decodeDefinitionJson(jsonEncode(json)), _def(e));
      });

      test('true writes no key and raises no version', () {
        final Map<String, Object?> json =
            JetReportFormat.encodeDefinition(_def(e.withPrintable(true)));
        expect(json['schemaVersion'], e is ChartElement ? 4 : 2);
        expect(_elementJson(json), isNot(contains('printable')));
      });
    });
  }

  test('an element of an unknown type keeps its own answer, verbatim', () {
    final Map<String, Object?> raw = <String, Object?>{
      'type': 'hologram',
      'id': 'h',
      'bounds': _b.toJson(),
      'printable': false,
      'later': <Object?>[1, 'two'],
    };
    final UnknownElement element =
        UnknownElement(typeKey: 'hologram', rawJson: raw);
    expect(element.printable, isFalse);
    expect(element.withPrintable(true), same(element));
    final Map<String, Object?> json =
        JetReportFormat.encodeDefinition(_def(element));
    expect(json['schemaVersion'], 4);
    expect(_elementJson(json), raw);
  });
}
