// The subsidiary ledger totals above the rows: two group levels of the report,
// and one of the nested list of movements.
import 'package:flutter_test/flutter_test.dart';
import 'package:jet_print/jet_print.dart';
import 'package:jet_print_playground/account_ledger_sample.dart';

void main() {
  test('is pristine under the library validator, with its schema too', () {
    expect(validate(accountLedgerDefinition()), isEmpty);
    expect(validate(accountLedgerDefinition(), schema: accountLedgerSchema),
        isEmpty);
  });

  test('every level has its totals in the header, and none in a footer', () {
    final DetailScope root = accountLedgerDefinition().body.root;
    final DetailScope movements = (root.children.single as NestedScope).scope;
    expect(movements.collectionField, 'hareketler');
    for (final GroupLevel g in <GroupLevel>[
      ...root.groups,
      ...movements.groups,
    ]) {
      expect(g.footer, isNull, reason: g.id);
      expect(
          g.header!.elements.whereType<TextElement>().where(
              (TextElement e) => e.expression?.contains('SUM(') ?? false),
          isNotEmpty,
          reason: g.id);
    }
  });
}
