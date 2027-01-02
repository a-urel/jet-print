// The VAT invoice prints one block per rate, with totals that equal the sums of
// the same sample rows.
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:jet_print/jet_print.dart';
import 'package:jet_print_playground/rendered_vat_invoice_example.dart';

typedef _Line = Map<String, Object?>;

List<List<_Line>> _invoices() => <List<_Line>>[
      for (final Map<String, Object?> i in kSampleVatInvoices)
        (i['lines']! as List<Object?>).cast<_Line>(),
    ];

num _net(_Line l) => (l['quantity']! as num) * (l['unitPrice']! as num);
num _vat(_Line l) => _net(l) * (l['vatRate']! as num);

String _sum(Iterable<_Line> lines, num Function(_Line) value) =>
    NumberFormat('#,##0.00', 'en')
        .format(lines.fold<num>(0, (num s, _Line l) => s + value(l)));

void main() {
  final Map<String, List<(int, String)>> printed =
      <String, List<(int, String)>>{};
  late RenderedReport report;
  setUpAll(() {
    report = renderVatInvoiceDefinition(
      onElementPrint: (ReportElement e, ElementPrintContext c) {
        if (e is TextElement) {
          (printed[e.id] ??= <(int, String)>[]).add((c.pageNumber, e.text));
        }
        return e;
      },
    );
    for (int p = 0; p < report.pageCount; p++) {
      report.pageAt(p);
    }
  });
  List<String> texts(String id) =>
      <String>[for (final (_, String t) in printed[id]!) t];

  test('each invoice is a page, and nothing is reported', () {
    expect(report.pageCount, 2);
    expect(report.diagnostics.entries, isEmpty);
  });

  test('every rate of an invoice prints once, above its lines', () {
    expect(printed['rateTitle'], <(int, String)>[
      (1, 'Goods at 1% VAT'),
      (1, 'Goods at 10% VAT'),
      (1, 'Goods at 20% VAT'),
      (2, 'Goods at 20% VAT'),
    ]);
  });

  test('the totals equal the sums of the same rows', () {
    final List<List<_Line>> runs = <List<_Line>>[
      for (final List<_Line> lines in _invoices())
        for (final Object? rate in <Object?>{
          for (final _Line l in lines) l['vatRate']
        })
          <_Line>[
            for (final _Line l in lines)
              if (l['vatRate'] == rate) l,
          ],
    ];
    expect(texts('rateNet'),
        <String>[for (final List<_Line> r in runs) _sum(r, _net)]);
    expect(texts('rateVat'),
        <String>[for (final List<_Line> r in runs) _sum(r, _vat)]);
    expect(texts('gross'), <String>[
      for (final List<_Line> lines in _invoices())
        _sum(lines, (_Line l) => _net(l) + _vat(l)),
    ]);
  });
}
