// The designer's side of host functions (#135): `JetReportDesigner.functions`
// and `JetReportWorkspace.functions` reach the expression editor.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jet_print/jet_print.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

const String _k = 'jet_print.designer.exprEditor';
const Key _fxButton =
    ValueKey<String>('jet_print.designer.properties.field.value.fx');
const Key _statusKey = ValueKey<String>('$_k.status');
const Key _hostButton = ValueKey<String>('$_k.fn.INWORDS.host');
const Key _hostGroup = ValueKey<String>('$_k.group.host');

JetValue _blank(List<JetValue> _) => const JetString('');

const JetDataSchema _schema = JetDataSchema(
    name: 'R', fields: <FieldDef>[FieldDef('qty', type: JetFieldType.integer)]);

const JetFunction _inWords =
    JetFunction(name: 'INWORDS', minArgs: 1, maxArgs: 1, evaluate: _blank);
const JetFunction _reserved =
    JetFunction(name: 'ROUND', minArgs: 1, maxArgs: 1, evaluate: _blank);

JetReportDesignerController _controller() => JetReportDesignerController(
      definition: const ReportDefinition(
        name: 'd',
        page: PageFormat.a4Portrait,
        body: ReportBody(
          root: DetailScope(id: 'root', children: <ScopeNode>[
            BandNode(Band(
                id: 'b',
                type: BandType.detail,
                height: 80,
                elements: <ReportElement>[
                  TextElement(
                      id: 't',
                      bounds: JetRect(x: 0, y: 0, width: 100, height: 18),
                      text: '',
                      expression: r'INWORDS($F{qty})'),
                ])),
          ]),
        ),
      ),
    );

Widget _app(Widget home) => ShadApp(
      localizationsDelegates: JetPrintLocalizations.localizationsDelegates,
      supportedLocales: JetPrintLocalizations.supportedLocales,
      home: home,
    );

Future<void> _openFx(WidgetTester tester, JetReportDesignerController c) async {
  tester.view.physicalSize = const Size(1400, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  c.select('t');
  await tester.pumpAndSettle();
  final Finder properties = find.text('Properties');
  await tester.ensureVisible(properties);
  await tester.pumpAndSettle();
  await tester.tap(properties);
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(_fxButton));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('the designer offers and accepts the functions it is given',
      (WidgetTester tester) async {
    final JetReportDesignerController c = _controller();
    addTearDown(c.dispose);
    await tester.pumpWidget(_app(JetReportDesigner(
        controller: c,
        dataSchema: _schema,
        functions: const <JetFunction>[_inWords])));
    await _openFx(tester, c);
    expect(find.byKey(_hostGroup), findsOneWidget);
    expect(find.byKey(_hostButton), findsOneWidget);
    expect(tester.widget<Text>(find.byKey(_statusKey)).data, 'Valid');
  });

  testWidgets('without functions there is no such group, and the call is named',
      (WidgetTester tester) async {
    final JetReportDesignerController c = _controller();
    addTearDown(c.dispose);
    await tester.pumpWidget(
        _app(JetReportDesigner(controller: c, dataSchema: _schema)));
    await _openFx(tester, c);
    expect(find.byKey(_hostGroup), findsNothing);
    expect(tester.widget<Text>(find.byKey(_statusKey)).data,
        'Unknown function: INWORDS');
  });

  testWidgets('a list passed on a rebuild replaces the old one',
      (WidgetTester tester) async {
    final JetReportDesignerController c = _controller();
    addTearDown(c.dispose);
    await tester.pumpWidget(
        _app(JetReportDesigner(controller: c, dataSchema: _schema)));
    await tester.pumpWidget(_app(JetReportDesigner(
        controller: c,
        dataSchema: _schema,
        functions: const <JetFunction>[_inWords])));
    await _openFx(tester, c);
    expect(find.byKey(_hostButton), findsOneWidget);
  });

  testWidgets('the workspace hands them to its designer',
      (WidgetTester tester) async {
    final JetReportDesignerController c = _controller();
    addTearDown(c.dispose);
    await tester.pumpWidget(_app(JetReportWorkspace(
      controller: c,
      dataSchema: _schema,
      functions: const <JetFunction>[_inWords],
      renderReport: (ReportDefinition d) => const JetReportEngine()
          .renderDefinition(
              d, JetInMemoryDataSource(const <Map<String, Object?>>[])),
    )));
    await _openFx(tester, c);
    expect(find.byKey(_hostButton), findsOneWidget);
  });

  testWidgets('a list the host got wrong throws when the designer is built',
      (WidgetTester tester) async {
    await tester.pumpWidget(
        _app(const JetReportDesigner(functions: <JetFunction>[_reserved])));
    expect(tester.takeException(), isA<ArgumentError>());
  });
}
