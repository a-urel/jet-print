/// Built-in functions that write a number as words or as a Roman numeral.
library;

import 'dart:math' as math;

import 'package:intl/intl.dart';

import '../eval_context.dart';
import '../format/currency_names.dart';
import '../format/number_words.dart';
import '../function_registry.dart';
import '../value.dart';

/// Registers `WORDS`, `MONEYWORDS`, `ROMAN`.
///
/// - `WORDS(number, language)`: a whole number in words.
/// - `MONEYWORDS(amount, currency, language)`: an amount with the names of its
///   currency, an ISO 4217 code, rounded to the decimals ISO gives it (none for
///   the yen, three for the Kuwaiti dinar) exactly as `FORMAT` rounds.
/// - `ROMAN(number)`: 1 to 3999.
///
/// The language is optional and follows `Intl.getCurrentLocale()`, which the
/// JetReportEngine scopes to `RenderOptions.locale`. A language or currency
/// without words is an error: words in another language than asked for would be
/// wrong on a document that counts on them.
///
/// `WORDS` and `ROMAN` take digits in a text too, as `$V{PAGE_NUMBER}` is one.
void registerNumberWordsFunctions(JetFunctionRegistry registry) {
  registry
    ..register('WORDS', _words)
    ..register('MONEYWORDS', _moneyWords)
    ..register('ROMAN', _roman);
}

/// The whole number that [v] is or spells, or null.
int? _whole(JetValue v, {required double below}) {
  final double? n = switch (v) {
    JetNumber(:final double value) => value,
    JetString(:final String value) when _digits.hasMatch(value) =>
      double.parse(value),
    _ => null,
  };
  return n == null || !(n.abs() < below) || n != n.truncateToDouble()
      ? null
      : n.toInt();
}

final RegExp _digits = RegExp(r'^-?[0-9]+$');

/// The language of [name]'s optional argument at [index], or of the render.
(String, JetError?) _language(List<JetValue> args, int index, String name) {
  String tag = Intl.getCurrentLocale();
  if (args.length > index) {
    final JetValue given = args[index];
    if (given is! JetString) {
      return ('', JetError('$name language must be a text such as "tr"'));
    }
    tag = given.value;
  }
  final String language = tag.split(RegExp('[_-]')).first.toLowerCase();
  return numberWordLanguages.contains(language)
      ? (language, null)
      : (
          '',
          JetError('$name has no words for the language "$tag"; it knows '
              '${numberWordLanguages.join(', ')}')
        );
}

JetValue _words(List<JetValue> args, EvalContext c) {
  if (args.isEmpty || args.length > 2) {
    return const JetError('WORDS expects 1 or 2 arguments');
  }
  final int? n = _whole(args[0], below: 1e15);
  if (n == null) return const JetError('WORDS expects a whole number');
  final (String language, JetError? error) = _language(args, 1, 'WORDS');
  return error ?? JetString(numberInWords(n, language));
}

JetValue _moneyWords(List<JetValue> args, EvalContext c) {
  if (args.length < 2 || args.length > 3) {
    return const JetError('MONEYWORDS expects 2 or 3 arguments');
  }
  final JetValue currency = args[1];
  final String code =
      currency is JetString ? currency.value.trim().toUpperCase() : '';
  final CurrencyNames? names = currencyNames[code];
  if (names == null) {
    return const JetError(
        'MONEYWORDS expects the ISO 4217 code of a currency, such as "TRY"');
  }
  final JetValue amount = args[0];
  // Above this a double no longer holds every unit of the last decimal.
  final double limit = 1e15 / math.pow(10, names.digits);
  if (amount is! JetNumber || !(amount.value.abs() < limit)) {
    return const JetError('MONEYWORDS expects an amount');
  }
  final (String language, JetError? error) = _language(args, 2, 'MONEYWORDS');
  if (error != null) return error;
  // Rounded by the formatter that prints the digits, so that the two agree.
  final List<String> digits =
      NumberFormat(names.digits == 0 ? '0' : '0.${'0' * names.digits}', 'en')
          .format(amount.value.abs())
          .split('.');
  final int major = int.parse(digits[0]);
  final int minor = digits.length > 1 ? int.parse(digits[1]) : 0;
  return JetString(moneyInWords(major, minor, code, language,
      negative: amount.value < 0 && (major > 0 || minor > 0)));
}

JetValue _roman(List<JetValue> args, EvalContext c) {
  if (args.length != 1) return const JetError('ROMAN expects 1 argument');
  final int? n = _whole(args[0], below: 4000);
  return n == null || n < 1
      ? const JetError('ROMAN expects a whole number from 1 to 3999')
      : JetString(romanNumeral(n));
}
