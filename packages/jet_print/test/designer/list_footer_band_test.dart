// Widget tests: the footer of a nested list (`DetailScope.footer`) is a band
// like any other in the designer. It has an Outline row, its place on the
// canvas and a way to add and remove it; it used to print without appearing.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jet_print/jet_print.dart';

import 'support/designer_harness.dart';

const JetDataSchema _schema = JetDataSchema(
  name: 'Invoice',
  fields: <FieldDef>[
    FieldDef('lines', type: JetFieldType.collection, fields: <FieldDef>[
      FieldDef('amount', type: JetFieldType.double),
    ]),
  ],
);

const String _outline = 'jet_print.designer.outline';

Band _band(String id, BandType type) => Band(
      id: id,
      type: type,
      height: 30,
      elements: <ReportElement>[
        TextElement(
          id: '$id.text',
          bounds: const JetRect(x: 0, y: 0, width: 100, height: 20),
          text: id,
        ),
      ],
    );

ReportDefinition _definition({bool footer = true}) => ReportDefinition(
      name: 'r',
      page: PageFormat.a4Portrait,
      body: ReportBody(
        root: DetailScope(
          id: 'root',
          children: <ScopeNode>[
            NestedScope(DetailScope(
              id: 'lines',
              collectionField: 'lines',
              groups: <GroupLevel>[
                GroupLevel(
                  id: 'g',
                  name: 'g',
                  key: r'$F{amount}',
                  footer: _band('groupFoot', BandType.groupFooter),
                ),
              ],
              children: <ScopeNode>[
                BandNode(_band('row', BandType.detail)),
              ],
              footer: footer ? _band('listFoot', BandType.groupFooter) : null,
            )),
          ],
        ),
      ),
    );

Finder _key(String key) => find.byKey(ValueKey<String>(key));

Future<JetReportDesignerController> _open(
    WidgetTester tester, ReportDefinition definition) async {
  final JetReportDesignerController c =
      await pumpDesignerWith(tester, dataSchema: _schema);
  c.open(definition);
  await tester.pumpAndSettle();
  await tester.tap(find.text('Outline').first);
  await tester.pumpAndSettle();
  return c;
}

Band? _footer(JetReportDesignerController c) =>
    (c.definition.body.root.children.single as NestedScope).scope.footer;

void main() {
  testWidgets('a list footer has an Outline row below its group footer',
      (WidgetTester tester) async {
    final JetReportDesignerController c = await _open(tester, _definition());

    expect(_key('$_outline.band.listFoot'), findsOneWidget);
    expect(_key('$_outline.element.listFoot.text'), findsOneWidget);
    expect(
        tester.getTopLeft(_key('$_outline.band.listFoot')).dy,
        greaterThan(
            tester.getTopLeft(_key('$_outline.element.groupFoot.text')).dy));

    await tester.tap(_key('$_outline.band.listFoot'));
    await tester.pumpAndSettle();
    expect(c.selection.bandId, 'listFoot');
  });

  testWidgets('it is called a list footer, unlike the footer of a group',
      (WidgetTester tester) async {
    await _open(tester, _definition());
    // One in the Outline and one on the canvas badge.
    expect(find.text('List Footer'), findsNWidgets(2));
    expect(find.text('Group Footer'), findsNWidgets(2));
  });

  testWidgets('the "+" menu adds a missing list footer, undoably',
      (WidgetTester tester) async {
    final JetReportDesignerController c =
        await _open(tester, _definition(footer: false));

    await tester.tap(_key('$_outline.scope.lines.add'));
    await tester.pumpAndSettle();
    await tester.tap(_key('$_outline.scope.lines.add.listFooter'));
    await tester.pumpAndSettle();

    final Band footer = _footer(c)!;
    expect(footer.type, BandType.groupFooter);
    expect(c.selection.bandId, footer.id);
    expect(find.text('List Footer'), findsWidgets);

    c.undo();
    expect(_footer(c), isNull);
  });

  testWidgets('the "+" menu offers no second footer, and none on the root',
      (WidgetTester tester) async {
    final JetReportDesignerController c = await _open(tester, _definition());

    await tester.tap(_key('$_outline.scope.lines.add'));
    await tester.pumpAndSettle();
    expect(_key('$_outline.scope.lines.add.listFooter'), findsNothing);

    c.addListFooter('root');
    c.addListFooter('lines');
    c.addListFooter('nothing');
    expect(c.canUndo, isFalse);
    expect(c.definition.body.root.footer, isNull);
  });

  testWidgets('the Outline removes a list footer', (WidgetTester tester) async {
    final JetReportDesignerController c = await _open(tester, _definition());
    final Finder remove = _key('$_outline.band.listFoot.remove');
    await tester.ensureVisible(remove);
    await tester.tap(remove);
    await tester.pumpAndSettle();
    expect(_footer(c), isNull);
  });
}
