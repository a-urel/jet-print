// A nested list's group made in the designer, from the "+" menu to the printed
// total: what the designer offers for it is what prints (decision 0015).
// Consumer-style: public API + the shared helpers only.
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jet_print/jet_print.dart';

import '../support/nested_list_report.dart';
import 'support/designer_harness.dart';

const JetDataSchema _schema = JetDataSchema(name: 's', fields: orderFields);

Finder _key(String key) => find.byKey(ValueKey<String>(key));

Future<void> _tap(WidgetTester tester, String key) async {
  await tester.ensureVisible(_key(key));
  await tester.pumpAndSettle();
  await tester.tap(_key(key));
  await tester.pumpAndSettle();
}

// shadcn submenus open on hover, after a 100 ms delay.
Future<void> _hover(WidgetTester tester, String key) async {
  final TestGesture g =
      await tester.createGesture(kind: PointerDeviceKind.mouse);
  await g.addPointer(location: Offset.zero);
  addTearDown(g.removePointer);
  await g.moveTo(tester.getCenter(_key(key)));
  await tester.pump(const Duration(milliseconds: 200));
  await tester.pumpAndSettle();
}

DetailScope _list(JetReportDesignerController c) =>
    c.definition.body.root.children.whereType<NestedScope>().single.scope;

GroupLevel _group(JetReportDesignerController c) => _list(c).groups.single;

void main() {
  testWidgets('the "+" menu of a list makes a group that prints its totals',
      (WidgetTester tester) async {
    final JetReportDesignerController c = JetReportDesignerController(
        definition: ordersReport(<ScopeNode>[linesOf()]));
    await pumpDesignerWith(tester, controller: c, dataSchema: _schema);
    await tester.tap(find.text('Outline').first);
    await tester.pumpAndSettle();

    const String add = 'jet_print.designer.outline.scope.lines.add';
    await _tap(tester, add);
    await _hover(tester, '$add.group');
    await _tap(tester, '$add.group.field.vat');
    expect(_group(c).key, r'$F{vat}');
    expect(_group(c).header, isNotNull);

    await _tap(tester, add);
    await _tap(tester, '$add.groupFooter.${_group(c).id}');
    expect(_group(c).footer, isNotNull);

    // A total in each band, typed as an author types it.
    String addTotal(String bandId) {
      c.createElement(DesignerToolType.text,
          bandId: bandId, at: const JetOffset(0, 0));
      final GroupLevel g = _group(c);
      final String id =
          (g.header!.id == bandId ? g.header! : g.footer!).elements.last.id;
      c.setValue(id, '{SUM([amt])}');
      return id;
    }

    final String header = addTotal(_group(c).header!.id);
    final String footer = addTotal(_group(c).footer!.id);
    expect(c.diagnostics, isEmpty);

    final Printed printed = printOrders(c.definition, <Map<String, Object?>>[
      order('1', <Map<String, Object?>>[
        line('a', '10', 1.25),
        line('b', '10', 2.5),
        line('c', '20', 4.75),
      ]),
    ]);
    expect(printed.numbers(header), <double>[3.75, 4.75]);
    expect(printed.numbers(footer), <double>[3.75, 4.75]);
    expect(printed.problems, isEmpty);
  });

  testWidgets('the group settings write to the nested group',
      (WidgetTester tester) async {
    final JetReportDesignerController c = JetReportDesignerController(
      definition: ordersReport(<ScopeNode>[
        linesOf(groups: <GroupLevel>[
          groupBy('vat', r'$F{vat}',
              header: <ReportElement>[cell('h', r'$F{vat}')]),
        ]),
      ]),
    );
    await pumpDesignerWith(tester, controller: c, dataSchema: _schema);
    await openPropertiesTab(tester);
    c.selectBand('vat.h');
    await tester.pumpAndSettle();

    const String field = 'jet_print.designer.properties.field';
    expect(_key('$field.groupKey'), findsOneWidget);
    for (final (String name, bool Function(GroupLevel) read)
        in <(String, bool Function(GroupLevel))>[
      ('groupNewPage', (GroupLevel g) => g.startNewPage),
      ('groupKeepTogether', (GroupLevel g) => g.keepTogether),
      ('groupReprintHeader', (GroupLevel g) => g.reprintHeaderOnEachPage),
    ]) {
      expect(read(_group(c)), isFalse, reason: name);
      await _tap(tester, '$field.$name');
      expect(read(_group(c)), isTrue, reason: name);
    }
  });
}
