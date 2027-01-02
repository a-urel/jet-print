// The "Print this element" switch (#139, decision 0013). See
// properties_visible_test.dart for why it taps near the switch's left edge.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jet_print/jet_print.dart';

import 'support/designer_harness.dart';

void main() {
  testWidgets('the switch makes an element design-only, as one undo step',
      (WidgetTester tester) async {
    final JetReportDesignerController c = await pumpDesignerWith(tester);
    await openPropertiesTab(tester);
    c.createElement(DesignerToolType.text,
        bandId: firstDetailBandId(c), at: const JetOffset(20, 30));
    final String id = c.selection.singleOrNull!;
    await tester.pumpAndSettle();
    bool printable() => c.definition.body.root.children
        .whereType<BandNode>()
        .first
        .band
        .elements
        .firstWhere((ReportElement e) => e.id == id)
        .printable;
    expect(printable(), isTrue);
    expect(find.text('Print this element'), findsOneWidget);

    final Finder toggle = find.byKey(const ValueKey<String>(
        'jet_print.designer.properties.field.printable'));
    await tester.ensureVisible(toggle);
    await tester.pumpAndSettle();
    final Rect r = tester.getRect(toggle);
    await tester.tapAt(Offset(r.left + 22, r.center.dy));
    await tester.pumpAndSettle();
    expect(printable(), isFalse);

    c.undo();
    await tester.pumpAndSettle();
    expect(printable(), isTrue);
  });
}
