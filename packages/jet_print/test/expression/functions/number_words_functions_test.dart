// WORDS, MONEYWORDS and ROMAN. No Flutter UI.
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:jet_print/src/expression/eval_context.dart';
import 'package:jet_print/src/expression/expression.dart';
import 'package:jet_print/src/expression/format/currency_names.dart';
import 'package:jet_print/src/expression/format/number_words.dart';
import 'package:jet_print/src/expression/function_registry.dart';
import 'package:jet_print/src/expression/functions/number_words_functions.dart';
import 'package:jet_print/src/expression/value.dart';

JetValue _eval(String src) {
  final JetFunctionRegistry r = JetFunctionRegistry();
  registerNumberWordsFunctions(r);
  return Expression.parse(src).evaluate(RowEvalContext(functions: r));
}

void _expectText(Map<String, String> cases) =>
    cases.forEach((String src, String text) =>
        expect(_eval(src), JetString(text), reason: src));

void main() {
  test('WORDS in Turkish', () {
    _expectText(<String, String>{
      "WORDS(0, 'tr')": 'sıfır',
      "WORDS(42, 'tr')": 'kırk iki',
      "WORDS(100, 'tr')": 'yüz',
      "WORDS(1000, 'tr')": 'bin',
      "WORDS(1001, 'tr')": 'bin bir',
      "WORDS(21207, 'tr')": 'yirmi bir bin iki yüz yedi',
      "WORDS(101000, 'tr')": 'yüz bir bin',
      "WORDS(1001000, 'tr')": 'bir milyon bin',
      "WORDS(2000000000, 'tr')": 'iki milyar',
      "WORDS(-5, 'tr')": 'eksi beş',
    });
  });

  test('WORDS in English', () {
    _expectText(<String, String>{
      "WORDS(0, 'en')": 'zero',
      "WORDS(13, 'en')": 'thirteen',
      "WORDS(42, 'en')": 'forty-two',
      "WORDS(100, 'en')": 'one hundred',
      "WORDS(21207, 'en')": 'twenty-one thousand two hundred seven',
      "WORDS(1000001, 'en')": 'one million one',
      "WORDS(999999999999999, 'en')": 'nine hundred ninety-nine trillion '
          'nine hundred ninety-nine billion nine hundred ninety-nine million '
          'nine hundred ninety-nine thousand nine hundred ninety-nine',
      "WORDS(-5, 'en')": 'minus five',
    });
  });

  test('WORDS in German', () {
    _expectText(<String, String>{
      "WORDS(0, 'de')": 'null',
      "WORDS(1, 'de')": 'eins',
      "WORDS(16, 'de')": 'sechzehn',
      "WORDS(21, 'de')": 'einundzwanzig',
      "WORDS(30, 'de')": 'dreißig',
      "WORDS(101, 'de')": 'einhunderteins',
      "WORDS(1000, 'de')": 'eintausend',
      "WORDS(21207, 'de')": 'einundzwanzigtausendzweihundertsieben',
      "WORDS(1000000, 'de')": 'eine Million',
      "WORDS(2001001, 'de')": 'zwei Millionen eintausendeins',
      "WORDS(1000000000, 'de')": 'eine Milliarde',
      "WORDS(101000000, 'de')": 'einhunderteine Millionen',
    });
  });

  test('the language follows the locale unless it is given', () {
    JetValue evalIn(String locale, String src) =>
        Intl.withLocale<JetValue>(locale, () => _eval(src)) as JetValue;
    expect(evalIn('tr_TR', 'WORDS(3)'), const JetString('üç'));
    expect(evalIn('de', 'WORDS(3)'), const JetString('drei'));
    expect(evalIn('tr', "WORDS(3, 'en-GB')"), const JetString('three'));
    expect(evalIn('fr', 'WORDS(3)'), isA<JetError>());
    expect(evalIn('tr', "MONEYWORDS(1.5, 'try')"),
        const JetString('birtürklirasıellikuruş'));
  });

  test('MONEYWORDS with and without a subunit', () {
    _expectText(<String, String>{
      "MONEYWORDS(21207.5, 'TRY', 'tr')":
          'yirmibirbinikiyüzyeditürklirasıellikuruş',
      "MONEYWORDS(21207, 'TRY', 'tr')": 'yirmibirbinikiyüzyeditürklirası',
      "MONEYWORDS(0.5, 'TRY', 'tr')": 'ellikuruş',
      "MONEYWORDS(0, 'TRY', 'tr')": 'sıfırtürklirası',
      "MONEYWORDS(-3.25, 'USD', 'tr')": 'eksi üçabddolarıyirmibeşsent',
      "MONEYWORDS(1.01, 'USD', 'en')": 'one US dollar and one cent',
      "MONEYWORDS(2.02, 'GBP', 'en')": 'two British pounds and two pence',
      "MONEYWORDS(1.01, 'GBP', 'en')": 'one British pound and one penny',
      "MONEYWORDS(1, 'EUR', 'de')": 'ein Euro',
      "MONEYWORDS(101.21, 'EUR', 'de')":
          'einhundertein Euro und einundzwanzig Cent',
      "MONEYWORDS(1.01, 'TRY', 'de')": 'eine Türkische Lira und ein Kuruş',
      "MONEYWORDS(2, 'SEK', 'de')": 'zwei Schwedische Kronen',
      "MONEYWORDS(1.01, 'RUB', 'de')": 'ein Russischer Rubel und eine Kopeke',
    });
  });

  test('MONEYWORDS rounds to the decimals of the currency', () {
    _expectText(<String, String>{
      "MONEYWORDS(1.999, 'TRY', 'tr')": 'ikitürklirası',
      "MONEYWORDS(-0.001, 'EUR', 'en')": 'zero euros',
      "MONEYWORDS(150.6, 'JPY', 'en')": 'one hundred fifty-one Japanese yen',
      "MONEYWORDS(1.005, 'KWD', 'en')": 'one Kuwaiti dinar and five fils',
      "MONEYWORDS(1.25, 'KWD', 'en')":
          'one Kuwaiti dinar and two hundred fifty fils',
    });
  });

  test('a subunit that is no hundredth prints as a fraction', () {
    _expectText(<String, String>{
      "MONEYWORDS(2.5, 'MGA', 'en')": 'two Malagasy ariaries and 50/100',
      "MONEYWORDS(0.05, 'MGA', 'en')": 'zero Malagasy ariaries and 05/100',
    });
  });

  test('every currency has words in every language', () {
    expect(currencyNames.length, greaterThan(150));
    for (final MapEntry<String, CurrencyNames> e in currencyNames.entries) {
      expect(e.key, matches(r'^[A-Z]{3}$'));
      expect(e.value.digits, inInclusiveRange(0, 3), reason: e.key);
      for (final String language in numberWordLanguages) {
        final JetValue v = _eval("MONEYWORDS(1234.5, '${e.key}', '$language')");
        expect(v, isA<JetString>(), reason: '${e.key} $language');
        final String words = (v as JetString).value;
        expect(words, isNot(contains('(')), reason: words);
        if (language == 'tr') expect(words, isNot(contains(' ')));
      }
      if (e.value.digits == 0) expect(e.value.subunit, isNull, reason: e.key);
    }
  });

  test('MONEYWORDS refuses what it has no words for', () {
    for (final String src in <String>[
      "MONEYWORDS(1, 'XAU', 'en')",
      "MONEYWORDS(1, '₺', 'en')",
      "MONEYWORDS(1, 1, 'en')",
      "MONEYWORDS('1', 'TRY', 'en')",
      "MONEYWORDS(100000000000000, 'TRY', 'en')",
      "MONEYWORDS(1, 'TRY', 'fr')",
      "MONEYWORDS(1, 'TRY', 5)",
      'MONEYWORDS(1)',
      "WORDS(1.5, 'en')",
      "WORDS('x', 'en')",
      "WORDS(1000000000000000, 'en')",
      'WORDS()',
    ]) {
      expect(_eval(src), isA<JetError>(), reason: src);
    }
  });

  test('ROMAN', () {
    _expectText(<String, String>{
      'ROMAN(1)': 'I',
      'ROMAN(4)': 'IV',
      'ROMAN(14)': 'XIV',
      'ROMAN(1994)': 'MCMXCIV',
      'ROMAN(3999)': 'MMMCMXCIX',
      "ROMAN('12')": 'XII',
    });
    for (final String src in <String>[
      'ROMAN(0)', 'ROMAN(4000)', 'ROMAN(1.5)', "ROMAN('')", 'ROMAN()', //
    ]) {
      expect(_eval(src), isA<JetError>(), reason: src);
    }
  });
}
