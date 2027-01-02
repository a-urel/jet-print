/// Real data for the invoice on a pre-printed form, plus the one-call render
/// through the public engine — all through `package:jet_print/jet_print.dart`
/// only.
///
/// Two invoices: a short one, and one that runs over two sheets and carries its
/// total. Every line's VAT is a whole number of kuruş, so the printed amounts
/// add up.
library;

import 'package:flutter/widgets.dart' show Locale;
import 'package:jet_print/jet_print.dart';

import 'form_invoice_sample.dart';

Map<String, Object?> _line(String aciklama, int miktar, String birim,
        double birimFiyat, int oran) =>
    <String, Object?>{
      'aciklama': aciklama,
      'miktar': miktar,
      'birim': birim,
      'birimFiyat': birimFiyat,
      'oran': oran,
      'tutar': miktar * birimFiyat,
      'kdv': miktar * birimFiyat * oran / 100,
    };

/// The sample invoices: what the data source and the tests both read. The names
/// and numbers are invented.
final List<Map<String, Object?>> kSampleFormInvoices = <Map<String, Object?>>[
  <String, Object?>{
    'faturaNo': 'MF-000417',
    'tarih': DateTime(2026, 11, 16),
    'vade': 30,
    'unvan': 'Çınaraltı Kırtasiye Ltd. Şti.',
    'adres': 'Örnek Mah. Ihlamur Sok. No: 7/B\n00000 Örnekşehir',
    'vergiDairesi': 'Örnekşehir',
    'vergiNo': '000 000 0017',
    'satirlar': <Map<String, Object?>>[
      _line('Fotokopi kâğıdı A4, 80 g', 40, 'paket', 142.5, 20),
      _line('Telli defter, 120 yaprak', 60, 'adet', 68.25, 20),
      _line('Tükenmez kalem, mavi', 250, 'adet', 9.4, 20),
      _line('Okuma kitabı seti', 12, 'takım', 385, 10),
    ],
  },
  <String, Object?>{
    'faturaNo': 'MF-000418',
    'tarih': DateTime(2026, 12, 7),
    'vade': 45,
    'unvan': 'Gökkuşağı Özel Öğretim Kurumları İşletmesi A.Ş.',
    'adres': 'Örnek Mah. Yıldız Cad. No: 112 Kat: 3\n00000 Örnekşehir',
    'vergiDairesi': 'Örnekşehir',
    'vergiNo': '000 000 0025',
    'satirlar': <Map<String, Object?>>[
      _line('Öğrenci masası', 24, 'adet', 1850, 20),
      _line('Öğrenci sandalyesi', 48, 'adet', 920, 20),
      _line('Öğretmen masası', 2, 'adet', 3475.5, 20),
      _line('Yazı tahtası, 120 x 240 cm', 2, 'adet', 4260, 20),
      _line('Tahta kalemi, siyah', 60, 'adet', 21.75, 20),
      _line('Tahta kalemi, kırmızı', 40, 'adet', 21.75, 20),
      _line('Tahta silgisi', 10, 'adet', 46.5, 20),
      _line('Fen bilimleri kitabı, 7. sınıf', 30, 'adet', 164.5, 10),
      _line('Matematik kitabı, 7. sınıf', 30, 'adet', 172, 10),
      _line('Türkçe kitabı, 7. sınıf', 30, 'adet', 158.5, 10),
      _line('İngilizce kitabı, 7. sınıf', 30, 'adet', 211, 10),
      _line('Duvar haritası', 3, 'adet', 640, 20),
      _line('Yerküre, ışıklı', 2, 'adet', 1185, 20),
      _line('Dosya dolabı, dört çekmeceli', 1, 'adet', 7340, 20),
      _line('Klasör, geniş', 50, 'adet', 54.9, 20),
      _line('Zımba makinesi', 4, 'adet', 236.25, 20),
      _line('Zımba teli, 1000 adet', 40, 'kutu', 18.5, 20),
      _line('Yapışkanlı not kâğıdı', 36, 'blok', 27.25, 20),
      _line('Makas, yuvarlak uçlu', 30, 'adet', 38, 20),
      _line('Resim defteri, 35 x 50 cm', 30, 'adet', 74.5, 20),
      _line('Sulu boya, 12 renk', 30, 'kutu', 96.5, 20),
      _line('Boya fırçası takımı', 30, 'takım', 58.5, 20),
    ],
  },
];

/// The label of each copy, in the order they are printed.
const List<String> kFormInvoiceCopies = <String>[
  'ASIL - MÜŞTERİ NÜSHASI',
  'SURET - MUHASEBE NÜSHASI',
];

/// The sample invoices as an in-memory data source matching
/// [formInvoiceSchema].
JetDataSource formInvoiceDataSource() =>
    JetInMemoryDataSource(kSampleFormInvoices,
        fields: formInvoiceSchema.fields);

/// Renders [formInvoiceDefinition] over [formInvoiceDataSource], once for each
/// of [copies]. [definition] defaults to the bundled sample so the designer can
/// pass its LIVE edits; [source] defaults to the sample data.
RenderedReport renderFormInvoiceDefinition({
  ReportDefinition? definition,
  JetDataSource? source,
  List<String> copies = kFormInvoiceCopies,
  List<JetFontFamily> fonts = const <JetFontFamily>[],
  JetElementPrintCallback? onElementPrint,
}) =>
    const JetReportEngine().renderDefinition(
      definition ?? formInvoiceDefinition(),
      source ?? formInvoiceDataSource(),
      options: RenderOptions(
        // Turkish separators, and Turkish words in MONEYWORDS.
        locale: const Locale('tr'),
        copies: <Map<String, Object?>>[
          for (final String label in copies) <String, Object?>{'nusha': label},
        ],
        fonts: fonts,
        onElementPrint: onElementPrint,
      ),
    );
