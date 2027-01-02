/// Every function the expression editor offers says in one line what it gives,
/// in each language the designer speaks.
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jet_print/src/designer/l10n/expression_function_description.dart';
import 'package:jet_print/src/designer/l10n/jet_print_localizations.dart';
import 'package:jet_print/src/designer/template/expression_function_catalog.dart';
import 'package:jet_print/src/expression/host_functions.dart';
import 'package:jet_print/src/expression/value.dart';

JetValue _blank(List<JetValue> _) => const JetString('');

Map<String, String?> _descriptions(Locale locale) {
  final JetPrintLocalizations l10n = lookupJetPrintLocalizations(locale);
  return <String, String?>{
    for (final ExpressionFunction f in expressionFunctionCatalog)
      '${f.group.name}.${f.name}': expressionFunctionDescription(f, l10n),
  };
}

void main() {
  for (final Locale locale in JetPrintLocalizations.supportedLocales) {
    test('every function has its own description in $locale', () {
      final Map<String, String?> all = _descriptions(locale);
      expect(all, hasLength(expressionFunctionCatalog.length));
      all.forEach((String name, String? text) {
        expect(text, isNotNull,
            reason: '$name needs an exprFn… string in the three ARB files and '
                'an arm in expressionFunctionDescription.');
        expect(text!.trim(), isNotEmpty, reason: name);
        expect(text, isNot(contains('\n')), reason: name);
      });
      expect(all.values.toSet(), hasLength(all.length),
          reason: 'two functions say the same');
    });
  }

  // gen-l10n fills a key missing from one language with the English text, so
  // only a comparison shows the gap.
  for (final String language in <String>['de', 'tr']) {
    test('no description in $language is the English one', () {
      final Map<String, String?> english = _descriptions(const Locale('en'));
      _descriptions(Locale(language)).forEach((String name, String? text) {
        expect(text, isNot(english[name]), reason: name);
      });
    });
  }

  test('a host function has none, even under a name the library uses', () {
    final JetPrintLocalizations l10n =
        lookupJetPrintLocalizations(const Locale('en'));
    for (final ExpressionFunction f in hostFunctionEntries(const <JetFunction>[
      JetFunction(name: 'INWORDS', minArgs: 1, maxArgs: 1, evaluate: _blank),
      JetFunction(name: 'WORDS', minArgs: 1, maxArgs: 1, evaluate: _blank),
    ])) {
      expect(expressionFunctionDescription(f, l10n), isNull);
    }
  });
}
