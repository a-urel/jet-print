// The VAT invoice groups its LINES by rate: the groups belong to the nested
// list, and the definition is valid as it stands.
import 'package:flutter_test/flutter_test.dart';
import 'package:jet_print/jet_print.dart';
import 'package:jet_print_playground/vat_invoice_sample.dart';

void main() {
  test('the rate is a group of the lines, the invoice one of the report', () {
    final DetailScope root = vatInvoiceDefinition().body.root;
    expect(root.groups.single.key, r'$F{invoiceNo}');
    final DetailScope lines = (root.children.single as NestedScope).scope;
    expect(lines.collectionField, 'lines');
    expect(lines.groups.single.key, r'$F{vatRate}');
    expect(lines.groups.single.header, isNotNull);
    expect(lines.groups.single.footer, isNotNull);
  });

  test('is pristine under the library validator, with its schema too', () {
    expect(validate(vatInvoiceDefinition()), isEmpty);
    expect(validate(vatInvoiceDefinition(), schema: vatInvoiceSchema), isEmpty);
  });
}
