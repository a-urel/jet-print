// The subsidiary ledger prints totals that equal the sums of the same rows, at
// every level and on every page.
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:jet_print/jet_print.dart';
import 'package:jet_print_playground/rendered_account_ledger_example.dart';

typedef _Row = Map<String, Object?>;

List<_Row> _movements(_Row account) =>
    (account['hareketler']! as List<Object?>).cast<_Row>();

/// The sum of [field] in kuruş, so that it is exact; an empty one adds nothing.
int _sum(Iterable<_Row> movements, String field) => movements.fold(
    0, (int s, _Row m) => s + (((m[field] as num?) ?? 0) * 100).round());

String _money(int kurus) => NumberFormat('#,##0.00', 'tr').format(kurus / 100);
String _balance(int kurus) => kurus < 0 ? '(${_money(-kurus)})' : _money(kurus);

/// What a printed amount says, in kuruş.
int _read(String text) =>
    text.isEmpty ? 0 : int.parse(text.replaceAll('.', '').replaceAll(',', ''));

void main() {
  // The app's localization delegates do this for the app.
  setUpAll(initializeDateFormatting);

  final Map<String, List<(int, String)>> printed =
      <String, List<(int, String)>>{};
  late RenderedReport report;
  setUpAll(() {
    report = renderAccountLedgerDefinition(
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

  /// What each header says, by its name: one that a page repeats says the same.
  Map<String, List<String>> headers(String id, String nameId) {
    final List<(int, String)> names = printed[nameId]!;
    final Map<String, List<String>> result = <String, List<String>>{};
    for (int i = 0; i < names.length; i++) {
      final List<String> totals = <String>[
        for (final String column in <String>['Borc', 'Alacak', 'Bakiye'])
          printed['$id$column']![i].$2,
      ];
      expect(result[names[i].$2] ?? totals, totals, reason: names[i].$2);
      result[names[i].$2] = totals;
    }
    return result;
  }

  List<String> totalsOf(Iterable<_Row> movements) {
    final int debit = _sum(movements, 'borc');
    final int credit = _sum(movements, 'alacak');
    return <String>[
      _money(debit),
      _money(credit),
      _balance(debit - credit),
    ];
  }

  test('renders without diagnostics, over several pages', () {
    expect(report.diagnostics.entries, isEmpty);
    expect(report.pageCount, 5);
  });

  test('a main account totals all its accounts, above them', () {
    expect(headers('main', 'mainName'), <String, List<String>>{
      for (final String main in <String>{
        for (final _Row a in kSampleLedgerAccounts) a['anaHesap']! as String,
      })
        '$main  ${kSampleLedgerAccounts.firstWhere((_Row a) => a['anaHesap'] == main)['anaHesapAdi']}':
            totalsOf(<_Row>[
          for (final _Row a in kSampleLedgerAccounts)
            if (a['anaHesap'] == main) ..._movements(a),
        ]),
    });
  });

  test('an account totals its movements, and ends on the same balance', () {
    final Map<String, List<String>> accounts =
        headers('account', 'accountName');
    expect(accounts, <String, List<String>>{
      for (final _Row a in kSampleLedgerAccounts)
        '${a['hesap']}  ${a['hesapAdi']}': totalsOf(_movements(a)),
    });
    for (final _Row a in kSampleLedgerAccounts) {
      expect(accounts['${a['hesap']}  ${a['hesapAdi']}']!.last,
          _balance(((_movements(a).last['bakiye']! as num) * 100).round()));
    }
  });

  test('a month of an account totals its own movements', () {
    final List<(String, String, String)> expected =
        <(String, String, String)>[];
    for (final _Row a in kSampleLedgerAccounts) {
      for (final (int month, String name) in const <(int, String)>[
        (10, 'Ekim 2026'),
        (11, 'Kasım 2026'),
        (12, 'Aralık 2026'),
      ]) {
        final Iterable<_Row> run = _movements(a)
            .where((_Row m) => (m['tarih']! as DateTime).month == month);
        if (run.isEmpty) continue;
        expected.add(
            (name, _money(_sum(run, 'borc')), _money(_sum(run, 'alacak'))));
      }
    }
    expect(<(String, String, String)>[
      for (int i = 0; i < printed['monthName']!.length; i++)
        (
          printed['monthName']![i].$2,
          printed['monthBorc']![i].$2,
          printed['monthAlacak']![i].$2,
        ),
    ], expected);
  });

  test('a page carries what it and the pages before it printed', () {
    for (final (String lines, String column) in <(String, String)>[
      ('borc', 'Borc'),
      ('alacak', 'Alacak'),
    ]) {
      int soFar = 0;
      final Map<int, String> carried = <int, String>{};
      final Map<int, String> brought = <int, String>{};
      for (int page = 1; page <= report.pageCount; page++) {
        if (page > 1) brought[page] = _money(soFar);
        for (final (int p, String text) in printed[lines]!) {
          if (p == page) soFar += _read(text);
        }
        if (page < report.pageCount) carried[page] = _money(soFar);
      }
      Map<int, String> at(String id) => <int, String>{
            for (final (int p, String text) in printed[id]!) p: text,
          };
      expect(at('carried$column'), carried);
      expect(at('brought$column'), brought);
      expect(
          at('grand$column'), <int, String>{report.pageCount: _money(soFar)});
    }
  });

  test('the books balance: debits equal credits', () {
    expect(printed['grandBorc']!.single.$2, '950.163,20');
    expect(printed['grandAlacak']!.single.$2, '950.163,20');
    expect(printed['grandBakiye']!.single.$2, '0,00');
  });
}
