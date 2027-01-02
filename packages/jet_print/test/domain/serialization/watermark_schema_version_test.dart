// A report with a watermark expression is written at schema version 4 (#136,
// decision 0010). `1.x` reads up to 3 and ignores a watermark key it does not
// know, so at a lower version it would print the report without its mark.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:jet_print/jet_print.dart';

ReportDefinition _def(Watermark? watermark) => ReportDefinition(
      name: 'w',
      page: PageFormat.a4Portrait,
      furniture: PageFurniture(watermark: watermark),
      body: const ReportBody(root: DetailScope(id: 'root')),
    );

Map<String, Object?> _encoded(Watermark? watermark) =>
    JetReportFormat.encodeDefinition(_def(watermark));

void main() {
  test('an expression stamps version 4 and round-trips', () {
    const Watermark watermark = Watermark(expression: r'$P{status}');
    final Map<String, Object?> json = _encoded(watermark);
    expect(json['schemaVersion'], 4);
    expect(
        JetReportFormat.decodeDefinitionJson(jsonEncode(json))
            .furniture
            .watermark,
        watermark);
  });

  test('a fixed text stays at version 2 and writes no new key', () {
    for (final String text in <String>['DRAFT', r'$P{status}']) {
      final Map<String, Object?> json = _encoded(Watermark(text: text));
      expect(json['schemaVersion'], 2);
      expect((json['furniture']! as Map<String, Object?>)['watermark'],
          isNot(contains('expression')));
      expect(JetReportFormat.decodeDefinition(json).furniture.watermark!.text,
          text);
    }
  });

  test('copyWith sets, keeps and clears the expression', () {
    const Watermark w = Watermark(expression: 'A()');
    expect(w.copyWith(opacity: 0.5).expression, 'A()');
    expect(w.copyWith(expression: () => null).expression, isNull);
    expect(w.copyWith(expression: () => 'B()'), isNot(w));
  });
}
