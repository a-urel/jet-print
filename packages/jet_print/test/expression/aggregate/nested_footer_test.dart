library;

import 'package:flutter_test/flutter_test.dart';
import 'package:jet_print/src/data/data_row.dart';
import 'package:jet_print/src/data/field_def.dart';
import 'package:jet_print/src/domain/band.dart';
import 'package:jet_print/src/domain/elements/text_element.dart';
import 'package:jet_print/src/domain/geometry.dart';
import 'package:jet_print/src/domain/report_band.dart';
import 'package:jet_print/src/domain/report_element.dart';
import 'package:jet_print/src/domain/report_variable.dart';
import 'package:jet_print/src/expression/aggregate/nested_footer.dart';
import 'package:jet_print/src/expression/eval_context.dart';
import 'package:jet_print/src/expression/function_registry.dart';
import 'package:jet_print/src/expression/value.dart';

TextElement _el(String id, String expr) => TextElement(
      id: id,
      bounds: const JetRect(x: 0, y: 0, width: 80, height: 12),
      text: id,
      expression: expr,
    );

void main() {
  test('rewrites an aggregate element to a synth var and returns its spec', () {
    final band = const Band(id: 'f', type: BandType.groupFooter, height: 12)
        .copyWith(elements: <ReportElement>[
      _el('label', r'$F{label}'),
      _el('total', r'SUM($F{lineTotal})'),
    ]);
    final prepared = prepareNestedFooter(band);
    expect(prepared.aggs, hasLength(1));
    expect(prepared.aggs.single.calculation, JetCalculation.sum);
    final total = prepared.band.elements.firstWhere((e) => e.id == 'total')
        as TextElement;
    expect(total.expression, '\$V{${prepared.aggs.single.name}}');
    final label = prepared.band.elements.firstWhere((e) => e.id == 'label')
        as TextElement;
    expect(label.expression, r'$F{label}', reason: 'non-aggregate untouched');
  });

  test('a footer with no aggregate returns the band unchanged and no specs',
      () {
    final band = const Band(id: 'f', type: BandType.groupFooter, height: 12)
        .copyWith(elements: <ReportElement>[_el('x', r'$F{x}')]);
    final prepared = prepareNestedFooter(band);
    expect(prepared.aggs, isEmpty);
    expect(identical(prepared.band, band), isTrue);
  });

  test(
      'the expression-argument inner is a parsed expression that evaluates per row',
      () {
    final band = const Band(id: 'f', type: BandType.groupFooter, height: 12)
        .copyWith(
            elements: <ReportElement>[_el('t', r'SUM($F{qty} * $F{price})')]);
    final agg = prepareNestedFooter(band).aggs.single;
    expect(agg.calculation, JetCalculation.sum);
    // Evaluate the stored inner (qty * price) against a row → proves it's evaluable.
    final ctx = RowEvalContext(
      row: DataRow(
        fields: const <FieldDef>[
          FieldDef('qty', type: JetFieldType.integer),
          FieldDef('price', type: JetFieldType.double),
        ],
        values: <String, Object?>{'qty': 2, 'price': 3.0},
      ),
      functions: JetFunctionRegistry(),
    );
    final value = agg.argument.evaluate(ctx);
    expect((value as JetNumber).value, 6.0);
  });

  test('two aggregate elements get distinct synth names', () {
    final band = const Band(id: 'f', type: BandType.groupFooter, height: 12)
        .copyWith(elements: <ReportElement>[
      _el('a', r'SUM($F{x})'),
      _el('b', r'AVG($F{y})'),
    ]);
    final prepared = prepareNestedFooter(band);
    expect(prepared.aggs.map((a) => a.name).toSet(), hasLength(2));
  });

  // Regression: see scope_totals_test — the same first-'(' / last-')' slice
  // turned a parenthesized footer total into a nested aggregate call.
  test('a parenthesized aggregate keeps its real argument', () {
    final band = const Band(id: 'f', type: BandType.groupFooter, height: 12)
        .copyWith(elements: <ReportElement>[_el('t', r'(SUM($F{qty}))')]);
    final agg = prepareNestedFooter(band).aggs.single;
    final ctx = RowEvalContext(
      row: DataRow(
        fields: const <FieldDef>[FieldDef('qty', type: JetFieldType.double)],
        values: <String, Object?>{'qty': 3.0},
      ),
      functions: JetFunctionRegistry(),
    );
    expect(agg.argument.evaluate(ctx), const JetNumber(3.0));
  });

  // Regression: the rewrite rebuilt the element field by field and dropped its
  // name.
  test('the rewritten element keeps every other field', () {
    final band = const Band(id: 'f', type: BandType.groupFooter, height: 12)
        .copyWith(elements: <ReportElement>[
      const TextElement(
        id: 't',
        bounds: JetRect(x: 0, y: 0, width: 80, height: 12),
        text: 't',
        expression: r'SUM($F{qty})',
        format: '#,##0',
        name: 'Total qty',
      ),
    ]);
    final TextElement t =
        prepareNestedFooter(band).band.elements.single as TextElement;
    expect(t.name, 'Total qty');
    expect(t.format, '#,##0');
  });

  test('an aggregate inside a larger expression is rewritten in place', () {
    final band = const Band(id: 'f', type: BandType.groupFooter, height: 12)
        .copyWith(elements: <ReportElement>[
      _el('a', r'SUM($F{x}) + 500'),
      _el('b', r'ROUND(MAX($F{x}), 2)'),
      _el('c', r'SUM($F{x})'),
      _el('d', r'MAX($F{x}, 2)'),
    ]);
    final prepared = prepareNestedFooter(band);
    expect(
        prepared.band.elements.map((e) => (e as TextElement).expression),
        <String>[
          r'$V{__nagg0} + 500',
          r'ROUND($V{__nagg1}, 2)',
          r'$V{__nagg0}',
          r'MAX($F{x}, 2)',
        ],
        reason: 'the same total has one name');
    expect(prepared.aggs.map((a) => a.calculation),
        <JetCalculation>[JetCalculation.sum, JetCalculation.max]);
  });
}
