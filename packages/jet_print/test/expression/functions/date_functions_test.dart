// Built-in date functions. No Flutter UI.
import 'package:flutter_test/flutter_test.dart';
import 'package:jet_print/src/expression/eval_context.dart';
import 'package:jet_print/src/expression/expression.dart';
import 'package:jet_print/src/expression/function_registry.dart';
import 'package:jet_print/src/expression/functions/date_functions.dart';
import 'package:jet_print/src/expression/value.dart';

JetValue _eval(String src, [Map<String, Object?> params = const {}]) {
  final JetFunctionRegistry r = JetFunctionRegistry();
  registerDateFunctions(r);
  return Expression.parse(src)
      .evaluate(RowEvalContext(params: params, functions: r));
}

void _expectDate(String src, DateTime date,
        [Map<String, Object?> p = const {}]) =>
    expect(_eval(src, p), JetDate(date), reason: src);

void main() {
  test('ADDDAYS crosses months and keeps the time of day', () {
    _expectDate("ADDDAYS('2026-01-15', 30)", DateTime(2026, 2, 14));
    _expectDate("ADDDAYS('2026-03-01', -1)", DateTime(2026, 2, 28));
    _expectDate(
        "ADDDAYS('2026-03-01T09:30:00', 0.5)", DateTime(2026, 3, 1, 21, 30));
    // Over the change to summer time, where there is one.
    _expectDate(r'ADDDAYS($P{d}, 180)', DateTime(2026, 7, 14, 9, 30),
        <String, Object?>{'d': DateTime(2026, 1, 15, 9, 30)});
    _expectDate(r'ADDDAYS($P{d}, 1)', DateTime.utc(2026, 1, 16),
        <String, Object?>{'d': DateTime.utc(2026, 1, 15)});
  });

  test('ADDMONTHS and ADDYEARS stay in the month they reach', () {
    _expectDate("ADDMONTHS('2026-01-31', 1)", DateTime(2026, 2, 28));
    _expectDate("ADDMONTHS('2028-01-31', 1)", DateTime(2028, 2, 29));
    _expectDate("ADDMONTHS('2026-01-15', -1)", DateTime(2025, 12, 15));
    _expectDate("ADDMONTHS('2026-12-15', 1)", DateTime(2027, 1, 15));
    _expectDate("ADDYEARS('2028-02-29', 1)", DateTime(2029, 2, 28));
    _expectDate("ADDYEARS('2026-05-12', -10)", DateTime(2016, 5, 12));
  });

  test('GETDAY, GETMONTH, GETYEAR', () {
    expect(_eval("GETDAY('2026-05-12')"), const JetNumber(12));
    expect(_eval("GETMONTH('2026-05-12T23:59')"), const JetNumber(5));
    expect(_eval(r'GETYEAR($P{d})', <String, Object?>{'d': DateTime(1999)}),
        const JetNumber(1999));
  });

  test('DATEDIFFDAY and DATEDIFFMONTH count boundaries, not hours', () {
    JetValue diff(String unit, String a, String b) =>
        _eval("DATEDIFF$unit('$a', '$b')");
    expect(diff('DAY', '2026-05-12T23:59', '2026-05-13T00:01'),
        const JetNumber(1));
    expect(diff('DAY', '2026-05-12T00:01', '2026-05-12T23:59'),
        const JetNumber(0));
    expect(diff('DAY', '2026-01-01', '2027-01-01'), const JetNumber(365));
    expect(diff('DAY', '2026-05-13', '2026-05-12'), const JetNumber(-1));
    expect(diff('DAY', '1969-12-31T12:00', '1970-01-01T12:00'),
        const JetNumber(1));
    expect(diff('MONTH', '2026-01-31', '2026-02-01'), const JetNumber(1));
    expect(diff('MONTH', '2025-11-30', '2026-02-01'), const JetNumber(3));
  });

  test('what is no date or no number is an error', () {
    for (final String src in <String>[
      "ADDDAYS('12.05.2026', 1)",
      "ADDDAYS('2026-02-30', 1)",
      "ADDDAYS('2026-05-12', 'x')",
      "ADDDAYS('2026-05-12', 100000000)",
      "ADDDAYS('9999-12-31', 1)",
      "ADDMONTHS('2026-05-12', 1.5)",
      "ADDYEARS('0001-01-01', -1)",
      'GETYEAR(2026)',
      'GETDAY()',
      "DATEDIFFDAY('2026-05-12')",
      "DATEDIFFDAY('2026-05-12', null)",
    ]) {
      expect(_eval(src), isA<JetError>(), reason: src);
    }
  });
}
