// `setElementPrintable` (#139, decision 0013).
import 'package:flutter_test/flutter_test.dart';
import 'package:jet_print/jet_print.dart';

import '../../support/report_builders.dart';

void main() {
  test('sets the element, is undoable, and repeats as a no-op', () {
    final JetReportDesignerController c = JetReportDesignerController();
    addTearDown(c.dispose);
    c.createElement(DesignerToolType.image,
        bandId: 'detail', at: const JetOffset(10, 10));
    final String id = c.selection.singleOrNull!;
    bool printable() => bandById(c, 'detail')
        .elements
        .firstWhere((ReportElement e) => e.id == id)
        .printable;
    expect(printable(), isTrue);

    c.setElementPrintable(id, false);
    expect(printable(), isFalse);
    c.setElementPrintable(id, false);
    c.undo();
    expect(printable(), isTrue);
  });

  test('a duplicate keeps it', () {
    final JetReportDesignerController c = JetReportDesignerController();
    addTearDown(c.dispose);
    c.createElement(DesignerToolType.text,
        bandId: 'detail', at: const JetOffset(10, 10));
    final int before = bandById(c, 'detail').elements.length;
    c.setElementPrintable(c.selection.singleOrNull!, false);
    c.duplicate();
    final List<ReportElement> elements = bandById(c, 'detail').elements;
    expect(elements, hasLength(before + 1));
    expect(elements.last.printable, isFalse);
  });
}
