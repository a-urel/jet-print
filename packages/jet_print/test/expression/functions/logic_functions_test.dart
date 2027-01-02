// Built-in logic functions. No Flutter UI.
import 'package:flutter_test/flutter_test.dart';
import 'package:jet_print/src/expression/eval_context.dart';
import 'package:jet_print/src/expression/expression.dart';
import 'package:jet_print/src/expression/function_registry.dart';
import 'package:jet_print/src/expression/functions/logic_functions.dart';
import 'package:jet_print/src/expression/value.dart';

JetValue _eval(String src) {
  final JetFunctionRegistry r = JetFunctionRegistry();
  registerLogicFunctions(r);
  return Expression.parse(src).evaluate(RowEvalContext(functions: r));
}

void main() {
  test('IF returns the chosen branch', () {
    expect(_eval("IF(true, 'a', 'b')"), const JetString('a'));
    expect(_eval("IF(false, 'a', 'b')"), const JetString('b'));
  });

  test('IF with a non-boolean condition is an error', () {
    expect(_eval("IF(1, 'a', 'b')"), isA<JetError>());
    expect(_eval("IF(true, 'a')"), isA<JetError>());
  });

  test('COALESCE returns the first non-null argument', () {
    expect(_eval('COALESCE(null, null, 3)'), const JetNumber(3));
    expect(_eval("COALESCE('x', 'y')"), const JetString('x'));
    expect(_eval('COALESCE(null, null)'), const JetNull());
  });

  test('ISNULL tests for null', () {
    expect(_eval('ISNULL(null)'), const JetBool(true));
    expect(_eval('ISNULL(0)'), const JetBool(false));
  });

  test('IIF takes the value of the first true condition', () {
    expect(_eval("IIF(true, 'a', 'z')"), const JetString('a'));
    expect(_eval("IIF(false, 'a', 'z')"), const JetString('z'));
    expect(_eval("IIF(false, 'a', true, 'b', true, 'c', 'z')"),
        const JetString('b'));
    expect(_eval("IIF(1, 'a', 'z')"), isA<JetError>());
    expect(_eval("IIF(true, 'a')"), isA<JetError>());
    expect(_eval("IIF(true, 'a', true, 'b')"), isA<JetError>());
  });

  test('INRANGE includes the start and not the end', () {
    expect(_eval('INRANGE(10, 10, 20)'), const JetBool(true));
    expect(_eval('INRANGE(20, 10, 20)'), const JetBool(false));
    expect(_eval('INRANGE(9, 10, 20)'), const JetBool(false));
    expect(_eval("INRANGE('b', 'a', 'c')"), const JetBool(true));
    expect(_eval("INRANGE(1, 'a', 'c')"), isA<JetError>());
    expect(_eval('INRANGE(1, 2)'), isA<JetError>());
  });
}
