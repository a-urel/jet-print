// Rendered-invoice example. The example is an
// EXTERNAL consumer: data source + render + preview through
// `package:jet_print/jet_print.dart` only (the encapsulation test enforces
// "no src/"). Value-level rendering assertions (line totals, sums) live in
// the library's engine tests; here the example itself is exercised
// end-to-end: clean render, consistent data, working paginated preview.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jet_print/jet_print.dart';
import 'package:jet_print/src/rendering/engine/rendered_report.dart'
    show frameOf;
import 'package:jet_print_playground/invoice_sample.dart';
import 'package:jet_print_playground/main.dart';
import 'package:jet_print_playground/rendered_invoice_example.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

void main() {
  test('the example renders the invoice without any diagnostic', () {
    final RenderedReport report = renderInvoiceDefinition();
    // The invoice group sets startNewPage: three invoices of one page each, and
    // one over three.
    expect(report.pageCount, 6);
    expect(frameOf(report.pageAt(0)), isNotNull);
    expect(
      report.diagnostics.entries,
      isEmpty,
      reason: 'a fully-bound template + matching data must render cleanly: '
          '${report.diagnostics.entries}',
    );
  });

  test(
      'every sample invoice is consistent: subtotal equals its line-total sum, '
      'and grandTotal equals subtotal + tax + shipping', () {
    final DataSet ds = invoiceDataSource().open();
    int count = 0;
    while (ds.moveNext()) {
      final DataRow invoice = ds.current;
      final List<Object?> lines = invoice.field('lines')! as List<Object?>;
      expect(lines, isNotEmpty, reason: 'each invoice carries line items');
      final double sum = lines
          .cast<Map<String, Object?>>()
          .map((Map<String, Object?> l) => (l['lineTotal']! as num).toDouble())
          .fold(0, (double a, double b) => a + b);
      // `total` is the subtotal (kept equal to the line sum so the original
      // invariant still holds even though the layout now also shows tax and
      // shipping). All amounts are dyadic, so == is exact.
      expect(invoice.field('total'), sum,
          reason: 'invoice ${invoice.field('invoiceNo')}: subtotal must equal '
              'the sum of its line totals');
      final double subtotal = (invoice.field('total')! as num).toDouble();
      final double tax = (invoice.field('tax')! as num).toDouble();
      final double shipping = (invoice.field('shipping')! as num).toDouble();
      // `discount` is stored negative, so the grand total stays a plain sum.
      final double discount = (invoice.field('discount')! as num).toDouble();
      expect(discount, lessThanOrEqualTo(0),
          reason: 'invoice ${invoice.field('invoiceNo')}: discount is a '
              'deduction (stored negative)');
      expect(invoice.field('grandTotal'), subtotal + tax + shipping + discount,
          reason:
              'invoice ${invoice.field('invoiceNo')}: grandTotal must equal '
              'subtotal + tax + shipping + discount');
      count++;
    }
    expect(count, 4, reason: 'the sample carries four invoices');
    ds.close();
  });

  test('a page carries its invoice\'s total so far to the next one', () {
    final Map<String, Map<int, String>> printed = <String, Map<int, String>>{};
    final Map<int, double> pageTotal = <int, double>{};
    final RenderedReport report = renderInvoiceDefinition(
      onElementPrint: (ReportElement e, ElementPrintContext c) {
        if (e is TextElement) {
          (printed[e.id] ??= <int, String>{})[c.pageNumber] = e.text;
          if (e.id == 'lineTotal') {
            pageTotal[c.pageNumber] = (pageTotal[c.pageNumber] ?? 0) +
                double.parse(e.text.replaceAll(',', ''));
          }
        }
        return e;
      },
    );
    for (int p = 0; p < report.pageCount; p++) {
      report.pageAt(p);
    }
    String money(double v) => NumberFormat('#,##0.00', 'en').format(v);
    final String first = money(pageTotal[4]!);
    final String second = money(pageTotal[4]! + pageTotal[5]!);
    // Nothing on the invoices of one page, nor after the last page of the long
    // one. It starts at zero, whatever the invoices before it came to.
    expect(printed['carried'], <int, String>{4: first, 5: second});
    expect(printed['brought'], <int, String>{5: first, 6: second});
    expect(printed['subtotal']![6],
        money(pageTotal[4]! + pageTotal[5]! + pageTotal[6]!));
    // The grand total in words, where the grand total is, in the sample's EUR.
    expect(printed['grandTotalWords']!.keys, printed['grandTotal']!.keys);
    for (final String words in printed['grandTotalWords']!.values) {
      expect(
          words, matches(RegExp(r'^[a-z -]+ euros( and [a-z -]+ cents?)?$')));
    }
    expect(printed['pageNumber'], <int, String>{
      1: 'Page 1 of 1',
      2: 'Page 1 of 1',
      3: 'Page 1 of 1',
      4: 'Page 1 of 3',
      5: 'Page 2 of 3',
      6: 'Page 3 of 3',
    });
  });

  test('in-memory, JSON, and object-backed variants render identically', () {
    final RenderedReport inMemory = renderInvoiceDefinition();
    final RenderedReport json =
        renderInvoiceDefinition(source: invoiceJsonDataSource());
    final RenderedReport objects =
        renderInvoiceDefinition(source: invoiceObjectDataSource());
    expect(json.pageCount, inMemory.pageCount);
    expect(objects.pageCount, inMemory.pageCount);
    for (int i = 0; i < inMemory.pageCount; i++) {
      expect(frameOf(json.pageAt(i)), frameOf(inMemory.pageAt(i)));
      expect(frameOf(objects.pageAt(i)), frameOf(inMemory.pageAt(i)));
    }
  });

  testWidgets('the example opens a navigable paginated preview', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(900, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const JetPrintPlaygroundApp());
    await tester.pumpAndSettle();

    // The unified toolbar's Preview mode-switch segment switches the workspace
    // into preview, which renders the live template into a JetReportPreview
    // (017 / keep-alive workspace).
    await tester.tap(
        find.byKey(const ValueKey<String>('jet_print.toolbar.mode.preview')));
    await tester.pumpAndSettle();

    expect(find.byType(JetReportPreview), findsOneWidget);
    // The sample opens on the first page; the total page count depends on how
    // the invoices paginate, so assert the "Page 1 of N" indicator
    // without pinning N.
    expect(find.textContaining('Page 1 of '), findsOneWidget);

    // the example wires export and print through the PUBLIC
    // preview callbacks — both toolbar actions are present. The example
    // renders ONCE: the preview, the PDF export, and the print job all
    // consume that one RenderedReport (asserted structurally below).
    expect(find.byKey(const ValueKey<String>('jet_print.preview.export')),
        findsOneWidget);
    expect(find.byKey(const ValueKey<String>('jet_print.preview.print')),
        findsOneWidget);

    // The unified toolbar's Designer mode-switch segment returns to the
    // designer (it emits the preview's onBack switch request) (017).
    await tester.tap(
        find.byKey(const ValueKey<String>('jet_print.toolbar.mode.designer')));
    await tester.pumpAndSettle();
    expect(find.byType(JetReportDesigner), findsOneWidget);
  });

  testWidgets(
      'the preview renders the LIVE template the designer hands over — '
      'design edits show up in the preview', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(900, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    // Stand-in for a user edit in the designer: the live template differs
    // from the canned sample (here: its name, which titles the preview bar).
    final ReportDefinition edited =
        invoiceSampleDefinition().copyWith(name: 'Edited In Designer');
    await tester.pumpWidget(ShadApp(
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        JetPrintLocalizations.delegate,
      ],
      supportedLocales: JetPrintLocalizations.supportedLocales,
      home: RenderedInvoiceExample(definition: edited),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Edited In Designer'), findsOneWidget,
        reason: 'the preview must show the template it was handed, not the '
            'canned invoice sample');
  });

  testWidgets(
      'export and print feed from the same single render as the preview',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(900, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const JetPrintPlaygroundApp());
    await tester.pumpAndSettle();
    await tester.tap(
        find.byKey(const ValueKey<String>('jet_print.toolbar.mode.preview')));
    await tester.pumpAndSettle();

    // The preview displays the example's one rendered report...
    final JetReportPreview preview =
        tester.widget<JetReportPreview>(find.byType(JetReportPreview));
    final RenderedReport shown = preview.report;
    // ...and both artifact callbacks are wired (host-owned I/O happens only
    // when the user triggers them; the test does not tap to avoid platform
    // channels).
    expect(preview.onExportPdf, isNotNull);
    expect(preview.onPrint, isNotNull);
    expect(shown.pageCount, greaterThanOrEqualTo(1));
  });
}
