/// Tests for the fx expression editor dialog (032): seeding, palette insertion,
/// live status (valid / syntax error / unresolved), and commit/cancel.
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jet_print/jet_print.dart'
    show FieldDef, JetFieldType, JetFunction, JetString, JetValue;
import 'package:jet_print/src/designer/l10n/jet_print_localizations.dart';
import 'package:jet_print/src/designer/layout/panels/expression_editor_dialog.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

JetValue _blank(List<JetValue> _) => const JetString('');

const JetFunction _inWords =
    JetFunction(name: 'INWORDS', minArgs: 1, maxArgs: 1, evaluate: _blank);

const Key _editorKey = ValueKey<String>('jet_print.designer.exprEditor.input');
const Key _statusKey = ValueKey<String>('jet_print.designer.exprEditor.status');
const Key _insertKey = ValueKey<String>('jet_print.designer.exprEditor.insert');
const Key _cancelKey = ValueKey<String>('jet_print.designer.exprEditor.cancel');
Finder _fieldChip(String n) =>
    find.byKey(ValueKey<String>('jet_print.designer.exprEditor.field.$n'));

Finder _fn(String name, String group) => find
    .byKey(ValueKey<String>('jet_print.designer.exprEditor.fn.$name.$group'));
const Key _searchKey = ValueKey<String>('jet_print.designer.exprEditor.search');
const Key _noMatchesKey =
    ValueKey<String>('jet_print.designer.exprEditor.noMatches');

Future<void> _search(WidgetTester tester, String query) async {
  await tester.enterText(
      find.descendant(
          of: find.byKey(_searchKey), matching: find.byType(EditableText)),
      query);
  await tester.pumpAndSettle();
}

String _editorText(WidgetTester tester) => tester
    .widget<EditableText>(
      find.descendant(
          of: find.byKey(_editorKey), matching: find.byType(EditableText)),
    )
    .controller
    .text;

Future<void> _open(
  WidgetTester tester, {
  required String initial,
  Set<String> names = const <String>{'qty', 'price'},
  List<FieldDef> fields = const <FieldDef>[
    FieldDef('qty', type: JetFieldType.integer),
    FieldDef('price', type: JetFieldType.double),
  ],
  Locale? locale,
}) async {
  await tester.pumpWidget(ShadApp(
    locale: locale,
    localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
      JetPrintLocalizations.delegate,
    ],
    supportedLocales: JetPrintLocalizations.supportedLocales,
    home: Builder(builder: (BuildContext context) {
      return Center(
        child: ShadButton(
          child: const Text('open'),
          onPressed: () => showExpressionEditor(context,
              initialText: initial, resolvableNames: names, fields: fields),
        ),
      );
    }),
  ));
  await tester.pumpAndSettle();
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

void main() {
  group('statusFor (pure)', () {
    const Set<String> names = <String>{'qty'};
    test('binding in scope is valid', () {
      expect(statusFor('{SUM([qty])}', names), isA<StatusValid>());
    });
    test('out-of-scope ref is unresolved and names the field', () {
      final EditorStatus s = statusFor('{SUM([bogus])}', names);
      expect(s, isA<StatusUnresolved>());
      expect((s as StatusUnresolved).name, 'bogus');
    });
    test('malformed template is a syntax error', () {
      expect(statusFor('{SUM([qty}', names), isA<StatusSyntaxError>());
    });
    test('a call to an unknown function is flagged and named', () {
      final EditorStatus s = statusFor('{INWORDS([qty])}', names);
      expect(s, isA<StatusUnknownFunction>());
      expect((s as StatusUnknownFunction).name, 'INWORDS');
    });
    test('a function the host passed is known, at any depth', () {
      expect(
          statusFor('{UPPER(INWORDS(SUM([qty])))}', names,
              functions: const <JetFunction>[_inWords]),
          isA<StatusValid>());
    });
    test('an out-of-scope field is reported before an unknown function', () {
      expect(statusFor('{NOPE([bogus])}', names), isA<StatusUnresolved>());
    });
    test('plain literal text is valid', () {
      expect(statusFor('hello', names), isA<StatusValid>());
    });
  });

  testWidgets('seeds the editor with the current display token',
      (WidgetTester tester) async {
    await _open(tester, initial: '{SUM([qty])}');
    expect(_editorText(tester), '{SUM([qty])}');
  });

  testWidgets('tapping a field chip inserts its [token] at the caret',
      (WidgetTester tester) async {
    await _open(tester, initial: '');
    await tester.tap(_fieldChip('qty'));
    await tester.pumpAndSettle();
    final EditableText e = tester.widget<EditableText>(find.descendant(
        of: find.byKey(_editorKey), matching: find.byType(EditableText)));
    expect(e.controller.text, '[qty]'); // appended to empty seed, not replaced
    expect(
        e.controller.selection.baseOffset, '[qty]'.length); // caret after token
  });

  testWidgets('valid in-scope expression shows the valid status',
      (WidgetTester tester) async {
    await _open(tester, initial: '{SUM([qty])}');
    expect(find.byKey(_statusKey), findsOneWidget);
    expect(find.text('Valid'), findsOneWidget);
  });

  testWidgets('out-of-scope reference shows an unresolved status naming it',
      (WidgetTester tester) async {
    await _open(tester, initial: '{SUM([bogus])}');
    // The status line names the offending field. (The seeded editor text also
    // contains "bogus", so assert on the keyed status widget directly.)
    expect(tester.widget<Text>(find.byKey(_statusKey)).data, contains('bogus'));
  });

  testWidgets('malformed template shows a syntax-error status',
      (WidgetTester tester) async {
    await _open(tester, initial: '{SUM([qty}');
    expect(find.text('Incomplete or invalid expression'), findsOneWidget);
  });

  testWidgets('Insert closes the dialog (status gone)',
      (WidgetTester tester) async {
    await _open(tester, initial: '{UPPER([qty])}');
    await tester.tap(find.byKey(_insertKey));
    await tester.pumpAndSettle();
    expect(find.byKey(_statusKey), findsNothing);
  });

  testWidgets('Cancel closes the dialog (status gone)',
      (WidgetTester tester) async {
    await _open(tester, initial: '{UPPER([qty])}');
    await tester.tap(find.byKey(_cancelKey));
    await tester.pumpAndSettle();
    expect(find.byKey(_statusKey), findsNothing);
  });

  group('the palette', () {
    testWidgets('shows a signature and a description for each function',
        (WidgetTester tester) async {
      await _open(tester, initial: '');
      expect(
          find.descendant(
              of: _fn('ROUND', 'math'),
              matching: find.text('ROUND(number, places)')),
          findsOneWidget);
      expect(
          find.descendant(
              of: _fn('ROUND', 'math'),
              matching: find.text('Rounded to a number of decimal places')),
          findsOneWidget);
    });

    testWidgets('filters by name, and hides the groups left empty',
        (WidgetTester tester) async {
      await _open(tester, initial: '');
      await _search(tester, 'rou');
      expect(_fn('ROUND', 'math'), findsOneWidget);
      // "brought" has it too.
      expect(_fn('BROUGHT', 'page'), findsOneWidget);
      expect(_fn('UPPER', 'string'), findsNothing);
      expect(
          find.byKey(const ValueKey<String>(
              'jet_print.designer.exprEditor.group.string')),
          findsNothing);
      expect(_fieldChip('qty'), findsNothing);
      await _search(tester, '');
      expect(_fn('UPPER', 'string'), findsOneWidget);
      expect(_fieldChip('qty'), findsOneWidget);
    });

    testWidgets('finds a function by what it does, in any word order',
        (WidgetTester tester) async {
      await _open(tester, initial: '');
      await _search(tester, 'later days');
      expect(_fn('ADDDAYS', 'date'), findsOneWidget);
      expect(_fn('ADDMONTHS', 'date'), findsNothing);
    });

    testWidgets('finds a field', (WidgetTester tester) async {
      await _open(tester, initial: '');
      await _search(tester, 'PRI');
      expect(_fieldChip('price'), findsOneWidget);
      expect(_fieldChip('qty'), findsNothing);
    });

    testWidgets('says when nothing matches', (WidgetTester tester) async {
      await _open(tester, initial: '');
      expect(find.byKey(_noMatchesKey), findsNothing);
      await _search(tester, 'zzz');
      expect(find.byKey(_noMatchesKey), findsOneWidget);
    });

    testWidgets('the search leaves the expression and its caret alone',
        (WidgetTester tester) async {
      await _open(tester, initial: '{}');
      tester
          .widget<EditableText>(find.descendant(
              of: find.byKey(_editorKey), matching: find.byType(EditableText)))
          .controller
          .selection = const TextSelection.collapsed(offset: 1);
      await _search(tester, 'upper');
      await tester.tap(_fn('UPPER', 'string'));
      await tester.pumpAndSettle();
      expect(_editorText(tester), '{UPPER()}');
    });

    test('a search finds İ, I, ı and i alike', () {
      for (final String query in <String>['İKİ TARİH', 'iki tarih', 'IKI']) {
        expect(paletteFilter(query)('İki tarih arasındaki gün sayısı'), isTrue,
            reason: query);
      }
      expect(paletteFilter('YIL')('Tarihin yılı'), isTrue);
      expect(paletteFilter('iki ay')('İki tarih'), isFalse);
    });

    // German, as its strings are the widest. The one locale besides English
    // in this file: see localization_test.dart.
    testWidgets('fits a phone', (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await _open(tester, initial: '', locale: const Locale('de'));
      expect(tester.takeException(), isNull);
      expect(
          tester.getRect(_fn('UPPER', 'string')).right, lessThanOrEqualTo(360));
    });
  });
}
