// The invoice for a pre-printed form: what the paper already carries is in the
// background and design-only, what the report prints is not.
import 'package:flutter_test/flutter_test.dart';
import 'package:jet_print/jet_print.dart';
import 'package:jet_print_playground/form_invoice_sample.dart';

Iterable<Band> _printedBands(ReportDefinition d) sync* {
  yield d.furniture.pageHeader!;
  yield d.furniture.columnFooter!;
  yield d.furniture.pageFooter!;
  yield d.body.root.groups.single.header!;
  final DetailScope lines = (d.body.root.children.single as NestedScope).scope;
  yield (lines.children.single as BandNode).band;
}

void main() {
  test('is pristine under the library validator, with its schema too', () {
    expect(validate(formInvoiceDefinition()), isEmpty);
    expect(
        validate(formInvoiceDefinition(), schema: formInvoiceSchema), isEmpty);
  });

  test('the form is never printed, and everything else is', () {
    final ReportDefinition d = formInvoiceDefinition();
    final Band form = d.furniture.background!;
    expect(form.elements, isNotEmpty);
    expect(form.elements.where((ReportElement e) => e.printable), isEmpty);
    for (final Band band in _printedBands(d)) {
      expect(band.elements.where((ReportElement e) => !e.printable), isEmpty,
          reason: band.id);
    }
  });

  test('the form covers the sheet, which has no margins', () {
    final ReportDefinition d = formInvoiceDefinition();
    expect(d.page.margins, const JetEdgeInsets.all(0));
    expect(d.furniture.background!.height, d.page.height);
  });

  test('saving and opening keeps the form design-only', () {
    final ReportDefinition d = formInvoiceDefinition();
    expect(
        JetReportFormat.decodeDefinitionJson(
            JetReportFormat.encodeDefinitionJson(d)),
        d);
  });
}
