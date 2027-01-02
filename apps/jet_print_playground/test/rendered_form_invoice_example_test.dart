// The invoice on a pre-printed form prints every invoice once per copy, with
// totals that equal the sums of the same sample rows.
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:jet_print/jet_print.dart';
import 'package:jet_print_playground/rendered_form_invoice_example.dart';

typedef _Line = Map<String, Object?>;

List<_Line> _lines(int invoice) =>
    (kSampleFormInvoices[invoice]['satirlar']! as List<Object?>).cast<_Line>();

/// A line's amount and VAT in kuruş, so that the sums here are exact.
int _net(_Line l) => ((l['tutar']! as num) * 100).round();
int _vat(_Line l) => ((l['kdv']! as num) * 100).round();

int _sum(Iterable<_Line> lines, int Function(_Line) value) =>
    lines.fold(0, (int s, _Line l) => s + value(l));
String _money(int kurus) => NumberFormat('#,##0.00', 'tr').format(kurus / 100);

void main() {
  // The app's localization delegates do this for the app.
  setUpAll(initializeDateFormatting);

  // What each text printed, by page of the whole job: the page number that a
  // print callback gets starts again in each copy.
  final Map<String, Map<int, List<String>>> printed =
      <String, Map<int, List<String>>>{};
  late RenderedReport report;
  setUpAll(() {
    int page = 0;
    report = renderFormInvoiceDefinition(
      onElementPrint: (ReportElement e, ElementPrintContext c) {
        if (e is TextElement) {
          ((printed[e.id] ??= <int, List<String>>{})[page] ??= <String>[])
              .add(e.text);
        }
        return e;
      },
    );
    for (; page < report.pageCount; page++) {
      report.pageAt(page);
    }
  });

  Map<int, String> at(String id) => <int, String>{
        for (final MapEntry<int, List<String>> e in printed[id]!.entries)
          e.key: e.value.single,
      };

  test('renders without diagnostics', () {
    expect(report.diagnostics.entries, isEmpty);
  });

  test('each line adds up, to the kuruş, so the printed amounts do too', () {
    for (int i = 0; i < kSampleFormInvoices.length; i++) {
      for (final _Line l in _lines(i)) {
        final num net = (l['miktar']! as num) * (l['birimFiyat']! as num);
        expect(_net(l) / 100, closeTo(net, 1e-6), reason: '${l['aciklama']}');
        expect(_vat(l) * 100, _net(l) * (l['oran']! as int),
            reason: '${l['aciklama']}');
      }
    }
  });

  test('each copy has every page, its own label and its own page numbers', () {
    expect(report.pageCount, 6);
    expect(at('copyLabel'), <int, String>{
      for (int p = 0; p < 6; p++) p: kFormInvoiceCopies[p ~/ 3],
    });
    expect(at('pageNumber').values, <String>[
      for (int copy = 0; copy < 2; copy++) ...<String>[
        'Sayfa 1 / 1',
        'Sayfa 1 / 2',
        'Sayfa 2 / 2',
      ],
    ]);
    expect(at('unvan').values, <Object?>[
      for (int copy = 0; copy < 2; copy++)
        for (final int i in <int>[0, 1, 1]) kSampleFormInvoices[i]['unvan'],
    ]);
  });

  test('the due date is the term after the date', () {
    expect(at('sonOdeme').values.take(3),
        <String>['16.12.2026', '21.01.2027', '21.01.2027']);
  });

  test('a page totals its lines and carries them to the next one', () {
    final int full = printed['tutar']![1]!.length;
    expect(full, 17);
    final int first = _sum(_lines(1).take(full), _net);
    final int second = _sum(_lines(1).skip(full), _net);
    for (final int copy in <int>[0, 3]) {
      Map<int, String> of(String id) => <int, String>{
            for (int p = copy; p < copy + 3; p++)
              if (at(id)[p] case final String text) p - copy: text,
          };
      expect(of('pageTotal'), <int, String>{
        0: _money(_sum(_lines(0), _net)),
        1: _money(first),
        2: _money(second),
      });
      expect(of('carried'), <int, String>{1: _money(first)});
      expect(of('brought'), <int, String>{2: _money(first)});
    }
  });

  test('the totals equal the sums of the same rows, on the last page', () {
    int grand(int i) => _sum(_lines(i), (_Line l) => _net(l) + _vat(l));
    Map<int, String> onLastPages(int Function(int invoice) value) =>
        <int, String>{
          for (final int copy in <int>[0, 3]) ...<int, String>{
            copy: _money(value(0)),
            copy + 2: _money(value(1)),
          },
        };
    expect(at('netTotal'), onLastPages((int i) => _sum(_lines(i), _net)));
    expect(at('vatTotal'), onLastPages((int i) => _sum(_lines(i), _vat)));
    expect(at('grandTotal'), onLastPages(grand));
    // The digits themselves, so that the words below can be read against them.
    expect(grand(0), 1965600);
    expect(grand(1), 18138240);
  });

  test('the total in words is the total in digits', () {
    expect(at('totalWords').values.take(2), <String>[
      'Yalnız ondokuzbinaltıyüzellialtıtürklirası',
      'Yalnız yüzseksenbirbinüçyüzseksenikitürklirasıkırkkuruş',
    ]);
  });
}
