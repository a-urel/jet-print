/// Shared value formatting (013) — the one place number/date patterns are
/// applied, so the `FORMAT` expression function and the label `format` property
/// can never drift.
///
/// Locale: grouping/decimal symbols and date names follow
/// `Intl.getCurrentLocale()`, exactly as `FORMAT` does. At render time the
/// engine scopes the pass with the explicit per-render locale, keeping output
/// deterministic. What `¤` prints is scoped the same way, by
/// [runWithCurrencySymbol].
library;

import 'dart:async';

import 'package:intl/intl.dart';

import '../value.dart';

/// Formats [value] with the ICU [pattern], or returns null when [value] is not
/// a number/date or the pattern is malformed. This is the shared formatting
/// core; callers decide what to do with a null (the property falls back to the
/// unformatted value; `FORMAT` raises a [JetError]).
///
/// A locale without its symbols is no fault of the pattern and still throws.
JetString? tryJetFormat(JetValue value, String pattern) {
  try {
    switch (value) {
      case JetNumber(value: final double v):
        final NumberFormat? format = _numberFormat(pattern);
        return format == null ? null : JetString(_formatNumber(format, v));
      case JetDate(value: final DateTime v):
        return JetString(DateFormat(pattern).format(v));
      default:
        return null;
    }
  } on FormatException {
    return null;
  } on UnsupportedError {
    // What intl reads but cannot print: a weekday of six letters (`EEEEEE`),
    // and the smallest double there is with an exponent.
    return null;
  }
}

/// The zone key [runWithCurrencySymbol] binds; private, so only it can.
final Object _currencySymbolKey = Object();

/// Runs [body] with [symbol] as what `¤` prints in number patterns, or, when
/// [symbol] is null, with `¤` printing the locale's ISO 4217 code as it always
/// has. Scoped like `Intl.withLocale`, which the engine wraps it beside, so a
/// page built after the render returns is re-entered with the same symbol.
///
/// Null is bound too, not skipped: a zone inherits what it does not set, so a
/// default render started inside another render (from its `onElementPrint`
/// callback, say) would otherwise print the outer render's symbol.
T runWithCurrencySymbol<T>(String? symbol, T Function() body) =>
    runZoned(body, zoneValues: <Object?, Object?>{_currencySymbolKey: symbol});

/// The most decimals intl can print: it holds them in a 64-bit integer, and one
/// more gives wrong digits first and a division by zero later. The web has no
/// such integer; the limit is the same there, so that a report prints alike.
const int _maxDecimals = 18;

/// [pattern] read by intl, or null when it is malformed in a way intl does not
/// report as such.
NumberFormat? _readNumberPattern(String pattern) {
  final NumberFormat format;
  try {
    format = NumberFormat(pattern);
  } on RangeError {
    // The part for negative numbers ends before its digits (`#,##0.00;-`), and
    // intl reads on past the end of the pattern.
    return null;
  }
  // A percent or per mille sign moves two or three of the decimals up.
  final int moved = switch (format.multiplier) { 1 => 0, 100 => 2, _ => 3 };
  return format.maximumFractionDigits + moved > _maxDecimals ? null : format;
}

/// The [NumberFormat] for [pattern], printing the scoped currency symbol for
/// `¤` when one is bound, or null when the pattern is malformed.
///
/// intl's currency constructor also replaces the pattern's fraction digits
/// with the currency's own (two for the lira), so a `#,##0 ¤` would print
/// `1.234,50 ₺`. The pattern's digits are put back from a plain parse of the
/// same pattern: only the sign may change.
NumberFormat? _numberFormat(String pattern) {
  final NumberFormat? plain = _readNumberPattern(pattern);
  if (plain == null) return null;
  final Object? symbol = Zone.current[_currencySymbolKey];
  if (symbol is! String || !pattern.contains('¤')) return plain;
  return NumberFormat.currency(symbol: symbol, customPattern: pattern)
    ..minimumFractionDigits = plain.minimumFractionDigits
    ..maximumFractionDigits = plain.maximumFractionDigits;
}

/// Formats [v] with [format], printing a value whose magnitude formats as
/// zero as zero itself. Numbers are doubles, so a total that should foot to
/// zero can land a hair below it, and intl signs anything below zero (`-0,00`,
/// or the negative subpattern's `(0,00)`); zero has no sign (#95). Comparing
/// formatted text, not digits, leaves the rounding and the locale's digits to
/// intl.
String _formatNumber(NumberFormat format, double v) {
  if (v.isNegative) {
    final String zero = format.format(0);
    if (format.format(-v) == zero) return zero;
  }
  return format.format(v);
}

/// Applies the label `format` property semantics: an empty
/// [pattern], a type the pattern does not fit, or a malformed pattern all leave
/// [value] unchanged (never an error token); a number/date with a valid pattern
/// becomes the formatted [JetString].
///
/// One coercion is specific to the property (not [tryJetFormat]/`FORMAT`): when
/// the pattern is a **date** pattern and the value is a string that parses as an
/// ISO date, it is formatted as a date. This lets a field declared `dateTime`
/// but supplied as an ISO string (common with JSON data) still honor a date
/// format — a non-date string is left unchanged, so nothing else is affected.
JetValue applyJetFormat(JetValue value, String pattern) {
  if (pattern.isEmpty) return value;
  return tryJetFormat(_coerceForFormat(value, pattern), pattern) ?? value;
}

/// Any ICU date-field letter — the signal that a pattern is a date pattern (the
/// number presets/patterns use only `# 0 , . ¤ % E`, none of these letters).
final RegExp _datePatternLetter =
    RegExp('[GyYuUrQqMLwWdDFgEecabBhHKkmsSAzZOvVXx]');

/// For the property's date-string convenience: a string value under a date
/// pattern that parses as an ISO date becomes a [JetDate]; everything else is
/// returned untouched (so number patterns and non-date strings are unaffected).
JetValue _coerceForFormat(JetValue value, String pattern) {
  if (value is JetString && _datePatternLetter.hasMatch(pattern)) {
    final DateTime? parsed = DateTime.tryParse(value.value.trim());
    if (parsed != null) return JetDate(parsed);
  }
  return value;
}
