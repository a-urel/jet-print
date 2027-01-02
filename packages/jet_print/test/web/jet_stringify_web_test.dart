// Web-platform fidelity: a number prints the same in the browser as on the VM,
// though JavaScript cannot tell 5.0 from 5. value_test.dart holds the same
// assertions for the VM.
@TestOn('browser')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:jet_print/src/expression/value.dart';

void main() {
  group('jetStringify — web fidelity', () {
    test('a whole number has no decimal part (5)', () {
      expect(jetStringify(const JetNumber(5.0)), '5');
    });

    test('a whole number has no decimal part (100)', () {
      expect(jetStringify(const JetNumber(100.0)), '100');
    });

    test('zero and negative zero render as 0', () {
      expect(jetStringify(const JetNumber(0.0)), '0');
      expect(jetStringify(const JetNumber(-0.0)), '0');
    });

    test('a negative whole number has no decimal part (-3)', () {
      expect(jetStringify(const JetNumber(-3.0)), '-3');
    });

    test('non-integer double passes through unchanged (3.14)', () {
      expect(jetStringify(const JetNumber(3.14)), '3.14');
    });

    test('very large integer-valued double (1e21) uses scientific notation',
        () {
      // 1e21 is the scientific-notation threshold; both platforms agree here.
      expect(jetStringify(const JetNumber(1e21)), '1e+21');
    });

    test('infinity is not affected', () {
      expect(
        jetStringify(const JetNumber(double.infinity)),
        'Infinity',
      );
    });

    test('NaN is not affected', () {
      expect(
        jetStringify(const JetNumber(double.nan)),
        'NaN',
      );
    });
  });
}
