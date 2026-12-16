// Shared value formatter: the label `format` property semantics
// number/date patterns apply; mismatch/malformed/empty leave the value as-is.
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:jet_print/src/expression/format/apply_jet_format.dart';
import 'package:jet_print/src/expression/value.dart';

void main() {
  test('formats a number with a numeric pattern', () {
    expect(applyJetFormat(const JetNumber(1234.5), '#,##0.00'),
        const JetString('1,234.50'));
  });

  test('formats a date with a date pattern', () {
    expect(applyJetFormat(JetDate(DateTime(2026, 6, 11)), 'yyyy-MM-dd'),
        const JetString('2026-06-11'));
  });

  test('an empty pattern leaves the value unchanged', () {
    expect(applyJetFormat(const JetNumber(5), ''), const JetNumber(5));
  });

  test('a type mismatch leaves the value unchanged (no error)', () {
    expect(applyJetFormat(const JetString('hello'), '#,##0.00'),
        const JetString('hello'));
  });

  test('a malformed pattern leaves the value unchanged (no error)', () {
    final JetValue out = applyJetFormat(const JetNumber(5), '###0.00#0#0E');
    // Whatever intl rejects, the contract is: fall back, never throw/error.
    expect(out, isA<JetValue>());
    expect(out, isNot(isA<JetError>()));
  });

  test('null/bool/error values pass through unchanged', () {
    expect(applyJetFormat(const JetNull(), '#,##0'), const JetNull());
    expect(applyJetFormat(const JetBool(true), '#,##0'), const JetBool(true));
  });

  test('a date pattern over an ISO date-string formats it as a date', () {
    // A field declared dateTime but supplied as an ISO string (common with
    // JSON data) still honors a date format on the label property.
    expect(applyJetFormat(const JetString('2026-05-12'), 'yyyy-MM-dd HH:mm'),
        const JetString('2026-05-12 00:00'));
  });

  test('a non-date string with a date pattern is left unchanged', () {
    expect(applyJetFormat(const JetString('Paid in full'), 'yyyy-MM-dd'),
        const JetString('Paid in full'));
  });

  test('a numeric pattern never coerces a date-looking string', () {
    expect(applyJetFormat(const JetString('2026-05-12'), '#,##0.00'),
        const JetString('2026-05-12'));
  });

  test('FORMAT semantics are unchanged — tryJetFormat does not parse strings',
      () {
    // The coercion is scoped to the label property (applyJetFormat); the shared
    // tryJetFormat used by FORMAT(...) still returns null for a string.
    expect(tryJetFormat(const JetString('2026-05-12'), 'yyyy-MM-dd'), isNull);
  });
  // A double total that should foot to zero lands a hair below it, and intl
  // prints any value below zero with its sign: `-0,00` (#95). A value whose
  // magnitude formats as zero prints as zero.
  group('a value that rounds to zero prints without a sign', () {
    String fmt(double v, String pattern) =>
        tryJetFormat(JetNumber(v), pattern)!.value;

    test('a total that drifted below zero', () {
      expect(fmt(-6e-8, '#,##0.00'), '0.00');
      expect(Intl.withLocale('tr', () => fmt(-6e-8, '#,##0.00')), '0,00');
    });

    test('negative zero itself', () {
      expect(fmt(-0.0, '0'), '0');
      expect(fmt(-0.0, '#,##0.00'), '0.00');
    });

    test('any negative that rounds to zero at the pattern precision', () {
      expect(fmt(-0.004, '#,##0.00'), '0.00');
      expect(fmt(-0.4, '0'), '0');
      expect(fmt(-0.00004, '0.00%'), '0.00%');
    });

    test('an explicit negative subpattern is not used for a zero', () {
      expect(fmt(-0.001, '#,##0.00;(#,##0.00)'), '0.00');
    });

    test('a negative that does not round to zero keeps its sign', () {
      expect(fmt(-0.006, '#,##0.00'), '-0.01');
      expect(fmt(-1.5, '#,##0.00'), '-1.50');
      expect(fmt(-0.001, '#,##0.000;(#,##0.000)'), '(0.001)');
      expect(fmt(-6e-8, '0.0E0'), '-6.0E-8');
    });

    test('FORMAT shares the rule', () {
      expect(tryJetFormat(const JetNumber(-1e-9), '0.00'),
          const JetString('0.00'));
    });
  });

  test('runWithCurrencySymbol scopes what ¤ prints, and only inside', () {
    String fmt() => Intl.withLocale(
            'tr', () => tryJetFormat(const JetNumber(5), '¤#,##0.00')!.value)
        as String;
    expect(fmt(), 'TRY5,00');
    expect(runWithCurrencySymbol('₺', fmt), '₺5,00');
    expect(runWithCurrencySymbol(null, fmt), 'TRY5,00');
    expect(fmt(), 'TRY5,00', reason: 'the scope does not leak');
  });

  test('a null scope inside a symbol scope prints the ISO code again', () {
    // A default render started while another render is running (from its
    // onElementPrint callback, say) must not inherit that render's symbol.
    String fmt() => Intl.withLocale(
            'tr', () => tryJetFormat(const JetNumber(5), '¤#,##0.00')!.value)
        as String;
    expect(runWithCurrencySymbol('₺', () => runWithCurrencySymbol(null, fmt)),
        'TRY5,00');
    expect(runWithCurrencySymbol('₺', () => runWithCurrencySymbol('€', fmt)),
        '€5,00');
  });

  group('a pattern intl fails on in its own way is a malformed pattern', () {
    // intl answers most bad patterns with a FormatException. These it accepts
    // or stumbles over, with a RangeError, an UnsupportedError or a wrong
    // number.
    void expectMalformed(JetValue value, String pattern) {
      expect(tryJetFormat(value, pattern), isNull, reason: pattern);
      expect(applyJetFormat(value, pattern), value, reason: pattern);
      expect(runWithCurrencySymbol('₺', () => tryJetFormat(value, pattern)),
          isNull,
          reason: pattern);
    }

    test('a part for negative numbers that stops before its digits', () {
      for (final String pattern in <String>[
        '#,##0.00;-',
        '#,##0;',
        '#,##0.00;(',
        "#,##0.00;'",
        '#,##0.00;-#',
        '¤#,##0.00;-¤',
        '##;',
        '0E0;-',
      ]) {
        for (final double v in <double>[1234.5, -1234.5, 0]) {
          expectMalformed(JetNumber(v), pattern);
        }
      }
    });

    test('more decimals than a number has', () {
      for (final String pattern in <String>[
        '0.${'0' * 19}',
        '0.${'#' * 19}',
        '0.${'0' * 17}%',
        '0.${'0' * 64}',
        '0.${'0' * 400}',
      ]) {
        expectMalformed(const JetNumber(5.25), pattern);
      }
      expect(tryJetFormat(const JetNumber(5.25), '0.${'0' * 18}')!.value,
          '5.25${'0' * 16}');
      expect(tryJetFormat(const JetNumber(0.25), '0.${'0' * 16}%')!.value,
          '25.${'0' * 16}%');
    });

    test('a weekday of six letters or more', () {
      final JetDate date = JetDate(DateTime(2026, 6, 11));
      expectMalformed(date, 'EEEEEE');
      expectMalformed(date, 'EEEEEEE, d');
    });
  });

  test('the smallest number there is does not stop an exponent pattern', () {
    expect(() => tryJetFormat(const JetNumber(5e-324), '0E0'), returnsNormally);
  });

  test('odd patterns intl can read stay as they are', () {
    const JetNumber n = JetNumber(-5.25);
    expect(tryJetFormat(n, "'")!.value, '-5');
    expect(tryJetFormat(n, "#,##0.00'")!.value, '-5.25');
    expect(tryJetFormat(n, '#,##0.00;(#,##0.00)')!.value, '(5.25)');
    expect(tryJetFormat(n, "0.00';'")!.value, '-5.25;');
    expect(tryJetFormat(JetDate(DateTime(2026, 6, 11)), "'")!.value,
        isA<String>());
    expect(tryJetFormat(JetDate(DateTime(2026, 6, 11)), "'EEEEEE' yyyy")!.value,
        'EEEEEE 2026');
  });

  test('a locale without its data is no fault of the pattern', () {
    expect(
        () => Intl.withLocale(
            'xx', () => tryJetFormat(const JetNumber(5), '#,##0.00')),
        throwsArgumentError);
  });
}
