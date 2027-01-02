/// Real data for the subsidiary ledger, plus the one-call render through the
/// public engine — all through `package:jet_print/jet_print.dart` only.
///
/// The data starts as balanced vouchers, as in any double-entry books, and
/// [kSampleLedgerAccounts] sorts their lines under the accounts. So the ledger's
/// debits equal its credits, which the tests check. The balance after each
/// movement is computed here too: a report variable adds up rows of the report,
/// not the rows of a nested list.
library;

import 'package:flutter/widgets.dart' show Locale;
import 'package:jet_print/jet_print.dart';

import 'account_ledger_sample.dart';

/// The accounts, by number. The names of companies are invented.
const Map<String, String> _mainAccounts = <String, String>{
  '100': 'KASA',
  '102': 'BANKALAR',
  '120': 'ALICILAR',
  '153': 'TİCARİ MALLAR',
  '191': 'İNDİRİLECEK KDV',
  '320': 'SATICILAR',
  '391': 'HESAPLANAN KDV',
  '500': 'SERMAYE',
  '600': 'YURT İÇİ SATIŞLAR',
  '770': 'GENEL YÖNETİM GİDERLERİ',
};
const Map<String, String> _accounts = <String, String>{
  '100.01': 'Merkez kasa',
  '102.01': 'Vadesiz TL hesabı',
  '120.01': 'Defneyaprağı Kitabevi',
  '120.02': 'Kuzey Işığı Anaokulu',
  '153.01': 'Kırtasiye malzemesi',
  '191.01': 'İndirilecek KDV % 20',
  '320.01': 'Poyraz Kâğıt Sanayi',
  '320.02': 'Çalıkuşu Ambalaj',
  '391.01': 'Hesaplanan KDV % 20',
  '500.01': 'Ödenmiş sermaye',
  '600.01': 'Kırtasiye satışları',
  '770.01': 'Kira gideri',
  '770.02': 'Elektrik gideri',
};

/// One voucher: a debit is positive, a credit negative, and together they are
/// zero.
typedef _Voucher = ({DateTime date, String text, Map<String, double> lines});

_Voucher _sale(int month, int day, String customer, double net) => (
      date: DateTime(2026, month, day),
      text: 'Satış faturası',
      lines: <String, double>{
        customer: net * 1.2,
        '600.01': -net,
        '391.01': -net * 0.2,
      },
    );

_Voucher _purchase(int month, int day, String supplier, double net) => (
      date: DateTime(2026, month, day),
      text: 'Alış faturası',
      lines: <String, double>{
        '153.01': net,
        '191.01': net * 0.2,
        supplier: -net * 1.2,
      },
    );

_Voucher _transfer(
        int month, int day, String text, String to, String from, double sum) =>
    (
      date: DateTime(2026, month, day),
      text: text,
      lines: <String, double>{to: sum, from: -sum},
    );

_Voucher _electricity(int month, int day, double net) => (
      date: DateTime(2026, month, day),
      text: 'Elektrik faturası',
      lines: <String, double>{
        '770.02': net,
        '191.01': net * 0.2,
        '100.01': -net * 1.2,
      },
    );

final List<_Voucher> _vouchers = <_Voucher>[
  (
    date: DateTime(2026, 10),
    text: 'Açılış fişi',
    lines: <String, double>{
      '100.01': 18500,
      '102.01': 240000,
      '120.01': 36000,
      '120.02': 12400,
      '153.01': 95000,
      '320.01': -61900,
      '500.01': -340000,
    },
  ),
  _transfer(10, 2, 'Ekim kirası', '770.01', '102.01', 22500),
  _sale(10, 6, '120.01', 18740),
  _purchase(10, 9, '320.01', 42350),
  _transfer(10, 14, 'Havale ile tahsilat', '102.01', '120.01', 36000),
  _electricity(10, 16, 2315),
  _sale(10, 21, '120.02', 9865.5),
  _transfer(10, 27, 'Havale ile ödeme', '320.01', '102.01', 61900),
  _transfer(11, 2, 'Kasım kirası', '770.01', '102.01', 22500),
  _purchase(11, 4, '320.02', 7480),
  _sale(11, 10, '120.01', 27310),
  _transfer(11, 12, 'Kasaya çekilen', '100.01', '102.01', 10000),
  _transfer(11, 13, 'Nakit tahsilat', '100.01', '120.02', 12400),
  _electricity(11, 17, 2648.5),
  _transfer(11, 20, 'Havale ile tahsilat', '102.01', '120.01', 22488),
  _sale(11, 25, '120.02', 6120),
  _transfer(12, 1, 'Aralık kirası', '770.01', '102.01', 22500),
  _transfer(12, 3, 'Havale ile ödeme', '320.01', '102.01', 50820),
  _sale(12, 8, '120.01', 31475),
  _purchase(12, 10, '320.01', 38900),
  _transfer(12, 15, 'Havale ile ödeme', '320.02', '102.01', 8976),
  _electricity(12, 16, 3072),
  _sale(12, 22, '120.02', 14230),
  _transfer(12, 29, 'Havale ile tahsilat', '102.01', '120.01', 32772),
];

/// The accounts with their movements in date order: what the data source and the
/// tests both read.
final List<Map<String, Object?>> kSampleLedgerAccounts = <Map<String, Object?>>[
  for (final MapEntry<String, String> account in _accounts.entries)
    <String, Object?>{
      'anaHesap': account.key.substring(0, 3),
      'anaHesapAdi': _mainAccounts[account.key.substring(0, 3)],
      'hesap': account.key,
      'hesapAdi': account.value,
      'hareketler': _movements(account.key),
    },
];

List<Map<String, Object?>> _movements(String account) {
  final List<Map<String, Object?>> movements = <Map<String, Object?>>[];
  double balance = 0;
  for (int i = 0; i < _vouchers.length; i++) {
    final double? amount = _vouchers[i].lines[account];
    if (amount == null) continue;
    balance += amount;
    movements.add(<String, Object?>{
      'tarih': _vouchers[i].date,
      'fisNo': 'F-${(i + 1).toString().padLeft(4, '0')}',
      'aciklama': _vouchers[i].text,
      'borc': amount > 0 ? amount : null,
      'alacak': amount < 0 ? -amount : null,
      'bakiye': balance,
    });
  }
  return movements;
}

/// The sample accounts as an in-memory data source matching
/// [accountLedgerSchema].
JetDataSource accountLedgerDataSource() =>
    JetInMemoryDataSource(kSampleLedgerAccounts,
        fields: accountLedgerSchema.fields);

/// Renders [accountLedgerDefinition] over [accountLedgerDataSource].
/// [definition] defaults to the bundled sample so the designer can pass its LIVE
/// edits; [source] defaults to the sample data.
RenderedReport renderAccountLedgerDefinition({
  ReportDefinition? definition,
  JetDataSource? source,
  List<JetFontFamily> fonts = const <JetFontFamily>[],
  JetElementPrintCallback? onElementPrint,
}) =>
    const JetReportEngine().renderDefinition(
      definition ?? accountLedgerDefinition(),
      source ?? accountLedgerDataSource(),
      options: RenderOptions(
        // Turkish separators and month names.
        locale: const Locale('tr'),
        parameters: const <String, Object?>{'donem': '01.10.2026 - 31.12.2026'},
        fonts: fonts,
        onElementPrint: onElementPrint,
      ),
    );
