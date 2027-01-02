/// Real data for the VAT invoice, plus the one-call render through the public
/// engine — all through `package:jet_print/jet_print.dart` only.
///
/// Two invoices. Both have lines at 20 %, so the second one's group starts over
/// with its own total.
library;

import 'package:flutter/widgets.dart' show Locale;
import 'package:jet_print/jet_print.dart';

import 'vat_invoice_sample.dart';

/// The sample invoices, each one's lines ordered by rate: what the data source
/// and the tests both read.
const List<Map<String, Object?>> kSampleVatInvoices = <Map<String, Object?>>[
  <String, Object?>{
    'invoiceNo': 'INV-3101',
    'customerName': 'Café Lumière',
    'lines': <Map<String, Object?>>[
      <String, Object?>{
        'description': 'Flour, 25 kg',
        'vatRate': 0.01,
        'quantity': 4,
        'unitPrice': 18.5,
      },
      <String, Object?>{
        'description': 'Coffee beans, 1 kg',
        'vatRate': 0.1,
        'quantity': 12,
        'unitPrice': 21.25,
      },
      <String, Object?>{
        'description': 'Oat milk, 1 l',
        'vatRate': 0.1,
        'quantity': 24,
        'unitPrice': 1.95,
      },
      <String, Object?>{
        'description': 'Paper cups, box of 1000',
        'vatRate': 0.2,
        'quantity': 2,
        'unitPrice': 46.4,
      },
      <String, Object?>{
        'description': 'Milk jug',
        'vatRate': 0.2,
        'quantity': 3,
        'unitPrice': 27.9,
      },
    ],
  },
  <String, Object?>{
    'invoiceNo': 'INV-3102',
    'customerName': 'Hotel Meridian',
    'lines': <Map<String, Object?>>[
      <String, Object?>{
        'description': 'Espresso cups, set of 6',
        'vatRate': 0.2,
        'quantity': 10,
        'unitPrice': 34.75,
      },
    ],
  },
];

/// The sample invoices as an in-memory data source matching [vatInvoiceSchema].
JetDataSource vatInvoiceDataSource() =>
    JetInMemoryDataSource(kSampleVatInvoices, fields: vatInvoiceSchema.fields);

/// Renders [vatInvoiceDefinition] over [vatInvoiceDataSource]. [definition]
/// defaults to the bundled sample so the designer can pass its LIVE edits;
/// [source] defaults to the sample data.
RenderedReport renderVatInvoiceDefinition({
  ReportDefinition? definition,
  JetDataSource? source,
  List<JetFontFamily> fonts = const <JetFontFamily>[],
  JetElementPrintCallback? onElementPrint,
}) =>
    const JetReportEngine().renderDefinition(
      definition ?? vatInvoiceDefinition(),
      source ?? vatInvoiceDataSource(),
      options: RenderOptions(
        locale: const Locale('en'),
        knownFields: _schemaFieldNames(vatInvoiceSchema.fields),
        fonts: fonts,
        onElementPrint: onElementPrint,
      ),
    );

/// Every field name the schema declares, top-level and nested.
Set<String> _schemaFieldNames(List<FieldDef> fields) => <String>{
      for (final FieldDef f in fields) ...<String>{
        f.name,
        ..._schemaFieldNames(f.fields),
      },
    };
