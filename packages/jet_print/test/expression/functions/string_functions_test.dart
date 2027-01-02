// Built-in string functions. No Flutter UI.
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:jet_print/src/expression/eval_context.dart';
import 'package:jet_print/src/expression/expression.dart';
import 'package:jet_print/src/expression/function_registry.dart';
import 'package:jet_print/src/expression/functions/string_functions.dart';
import 'package:jet_print/src/expression/value.dart';

JetValue _eval(String src) {
  final JetFunctionRegistry r = JetFunctionRegistry();
  registerStringFunctions(r);
  return Expression.parse(src).evaluate(RowEvalContext(functions: r));
}

void main() {
  test('UPPER / LOWER / TRIM', () {
    expect(_eval("UPPER('aB')"), const JetString('AB'));
    expect(_eval("LOWER('aB')"), const JetString('ab'));
    expect(_eval("TRIM('  hi  ')"), const JetString('hi'));
  });

  group('UPPER / LOWER follow the current Intl locale', () {
    JetValue evalIn(String locale, String src) =>
        Intl.withLocale<JetValue>(locale, () => _eval(src)) as JetValue;

    test('Turkish maps the dotted and dotless i', () {
      expect(
          evalIn('tr', "UPPER('Kısa Vadeli')"), const JetString('KISA VADELİ'));
      expect(evalIn('tr', "UPPER('iıİI')"), const JetString('İIİI'));
      expect(
          evalIn('tr', "LOWER('KISA VADELİ')"), const JetString('kısa vadeli'));
      expect(evalIn('tr', "LOWER('iıİI')"), const JetString('iıiı'));
    });

    test('a region tag and Azerbaijani case the same way', () {
      expect(evalIn('tr_TR', "UPPER('bilgi')"), const JetString('BİLGİ'));
      expect(evalIn('az', "UPPER('bilgi')"), const JetString('BİLGİ'));
      expect(evalIn('az', "LOWER('BILGI')"), const JetString('bılgı'));
    });

    test('other locales keep the default mapping', () {
      expect(evalIn('en', "UPPER('bilgi')"), const JetString('BILGI'));
      expect(evalIn('en', "LOWER('BILGI')"), const JetString('bilgi'));
    });
  });

  test('LENGTH returns a number', () {
    expect(_eval("LENGTH('abc')"), const JetNumber(3));
  });

  test('CONCAT stringifies and joins any args', () {
    expect(_eval("CONCAT('a', 'b', 'c')"), const JetString('abc'));
    expect(_eval("CONCAT('x', null)"), const JetString('x'));
  });

  test('CONCAT writes a whole number without a decimal part', () {
    expect(_eval("CONCAT('n=', 5)"), const JetString('n=5'));
    expect(
        _eval("CONCAT('n=', 1000000, '/', 0)"), const JetString('n=1000000/0'));
    expect(_eval("CONCAT('n=', -3)"), const JetString('n=-3'));
    expect(_eval("CONCAT('n=', 0 * -1)"), const JetString('n=0'));
    expect(_eval("CONCAT('n=', 2.5)"), const JetString('n=2.5'));
  });

  test('SUBSTRING with start and optional length, clamped', () {
    expect(_eval("SUBSTRING('abcdef', 1, 3)"), const JetString('bcd'));
    expect(_eval("SUBSTRING('abcdef', 4)"), const JetString('ef'));
    expect(_eval("SUBSTRING('abc', 1, 99)"), const JetString('bc')); // clamped
  });

  test('type errors', () {
    expect(_eval('UPPER(5)'), isA<JetError>());
    expect(_eval("LENGTH(5)"), isA<JetError>());
    expect(_eval("SUBSTRING('abc', 'x')"), isA<JetError>());
  });
}
