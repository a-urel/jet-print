// The background band on the canvas (decision 0014): it lies behind the other
// bands, so its caption tab and the current selection decide when it is meant.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jet_print/jet_print.dart';

import '../support/designer_harness.dart';

Finder _caption(String bandId) =>
    find.byKey(ValueKey<String>('jet_print.designer.bandBadge.$bandId'));

Future<void> _dropText(WidgetTester tester, Offset at) async {
  final TestGesture drag = await tester.startGesture(tester.getCenter(
      find.byKey(const ValueKey<String>('jet_print.designer.tool.text'))));
  await tester.pump(const Duration(milliseconds: 50));
  await drag.moveTo(at - const Offset(20, 20));
  await tester.pump();
  await drag.moveTo(at);
  await tester.pump();
  await drag.up();
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('its caption stands above the others and selects it',
      (WidgetTester tester) async {
    final JetReportDesignerController c = await pumpDesignerWith(tester);
    c.addBand(BandType.background);
    final String id = c.definition.furniture.background!.id;
    c.selectReport();
    await tester.pumpAndSettle();

    final Rect tab = tester.getRect(_caption(id));
    expect(tab.bottom,
        lessThanOrEqualTo(tester.getRect(_caption('pageHeader')).top));
    await tester.tapAt(tab.center);
    await tester.pumpAndSettle();
    expect(c.selection.bandId, id);

    await tester.tapAt(tester.getRect(_caption('pageHeader')).center);
    await tester.pumpAndSettle();
    expect(c.selection.bandId, 'pageHeader');
  });

  testWidgets('a drop lands in it only while it is selected',
      (WidgetTester tester) async {
    final JetReportDesignerController c = await pumpDesignerWith(tester);
    c.addBand(BandType.background);
    await tester.pumpAndSettle();
    List<ReportElement> background() =>
        c.definition.furniture.background!.elements;
    List<ReportElement> header() => c.definition.furniture.pageHeader!.elements;

    // Over the page header, with the background selected.
    final Rect page = tester.getRect(find.byKey(kDesignPageKey));
    final Offset onHeader = Offset(
        page.left + 150, tester.getRect(_caption('pageHeader')).bottom + 30);
    await _dropText(tester, onHeader);
    expect((background().length, header().length), (1, 0));

    // The dropped element is selected now, so the next one joins it.
    await _dropText(tester, onHeader + const Offset(120, 0));
    expect((background().length, header().length), (2, 0));

    c.selectBand('detail');
    await tester.pumpAndSettle();
    await _dropText(tester, onHeader + const Offset(240, 0));
    expect((background().length, header().length), (2, 1));
  });
}
