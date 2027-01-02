/// Built-in string functions for the expression engine.
library;

import 'package:intl/intl.dart';

import '../eval_context.dart';
import '../function_registry.dart';
import '../value.dart';

/// Registers `UPPER`, `LOWER`, `TRIM`, `LENGTH`, `CONCAT`, `SUBSTRING`, and
/// `PADLEFT`, `PADRIGHT`, `REPLACE`, `CONTAINS`, `STARTSWITH`, `ENDSWITH`, which
/// are named as in DevExpress Reporting (decision 0016).
///
/// Searching is case-sensitive, as `==` is.
///
/// `UPPER` and `LOWER` case by `Intl.getCurrentLocale()`, which the
/// JetReportEngine scopes to `RenderOptions.locale` for every fill/layout pass,
/// exactly as it does for `FORMAT`. Turkish and Azerbaijani map `i`↔`İ` and
/// `ı`↔`I`; every other locale takes Dart's default mapping.
void registerStringFunctions(JetFunctionRegistry registry) {
  registry
    ..register('UPPER', _upper)
    ..register('LOWER', _lower)
    ..register('TRIM', _trim)
    ..register('LENGTH', _length)
    ..register('CONCAT', _concat)
    ..register('SUBSTRING', _substring)
    ..register(
        'PADLEFT',
        (List<JetValue> a, EvalContext c) => _pad(a, 'PADLEFT',
            (String s, int width, String fill) => s.padLeft(width, fill)))
    ..register(
        'PADRIGHT',
        (List<JetValue> a, EvalContext c) => _pad(a, 'PADRIGHT',
            (String s, int width, String fill) => s.padRight(width, fill)))
    ..register('REPLACE', _replace)
    ..register(
        'CONTAINS',
        (List<JetValue> a, EvalContext c) =>
            _test(a, 'CONTAINS', (String s, String part) => s.contains(part)))
    ..register(
        'STARTSWITH',
        (List<JetValue> a, EvalContext c) => _test(
            a, 'STARTSWITH', (String s, String part) => s.startsWith(part)))
    ..register(
        'ENDSWITH',
        (List<JetValue> a, EvalContext c) =>
            _test(a, 'ENDSWITH', (String s, String part) => s.endsWith(part)));
}

JetValue _stringUnary(
    List<JetValue> args, String name, String Function(String) f) {
  if (args.length != 1) return JetError('$name expects 1 argument');
  final JetValue v = args[0];
  return v is JetString
      ? JetString(f(v.value))
      : JetError('$name expects a string');
}

JetValue _upper(List<JetValue> a, EvalContext c) =>
    _stringUnary(a, 'UPPER', (String s) {
      // Dart's mapping takes `i` to `I`; in Turkic the dotted `i` keeps its
      // dot. `ı` already uppercases to `I`, and `İ` stays `İ`.
      return (_isTurkic() ? s.replaceAll('i', 'İ') : s).toUpperCase();
    });

JetValue _lower(List<JetValue> a, EvalContext c) =>
    _stringUnary(a, 'LOWER', (String s) {
      // Dart's mapping takes `I` to `i`, and `İ` to `i` on the VM but to `i`
      // plus a combining dot on the web; in Turkic they are `ı` and `i`.
      return (_isTurkic() ? s.replaceAll('İ', 'i').replaceAll('I', 'ı') : s)
          .toLowerCase();
    });

/// Whether the current Intl locale cases the Turkic `i`: `tr` or `az`, with or
/// without a region (`tr_TR`, `az-Latn`).
bool _isTurkic() {
  final String language =
      Intl.getCurrentLocale().split(RegExp('[_-]')).first.toLowerCase();
  return language == 'tr' || language == 'az';
}

JetValue _trim(List<JetValue> a, EvalContext c) =>
    _stringUnary(a, 'TRIM', (String s) => s.trim());

JetValue _length(List<JetValue> args, EvalContext c) {
  if (args.length != 1) return const JetError('LENGTH expects 1 argument');
  final JetValue v = args[0];
  return v is JetString
      ? JetNumber(v.value.length.toDouble())
      : const JetError('LENGTH expects a string');
}

JetValue _concat(List<JetValue> args, EvalContext c) =>
    JetString(args.map(jetStringify).join());

JetValue _substring(List<JetValue> args, EvalContext c) {
  if (args.length < 2 || args.length > 3) {
    return const JetError('SUBSTRING expects 2 or 3 arguments');
  }
  final JetValue s = args[0];
  final JetValue start = args[1];
  if (s is! JetString) return const JetError('SUBSTRING expects a string');
  if (start is! JetNumber) {
    return const JetError('SUBSTRING start must be a number');
  }
  final int len = s.value.length;
  final int from = start.value.toInt().clamp(0, len);
  int to = len;
  if (args.length == 3) {
    final JetValue length = args[2];
    if (length is! JetNumber) {
      return const JetError('SUBSTRING length must be a number');
    }
    to = (from + length.value.toInt()).clamp(from, len);
  }
  return JetString(s.value.substring(from, to));
}

/// Fills a text, or a number's digits, up to a width: a document number with
/// leading zeros is `PADLEFT([no], 6, "0")`.
JetValue _pad(List<JetValue> args, String name,
    String Function(String s, int width, String fill) pad) {
  if (args.length < 2 || args.length > 3) {
    return JetError('$name expects 2 or 3 arguments');
  }
  final JetValue v = args[0];
  if (v is! JetString && v is! JetNumber) {
    return JetError('$name expects a string or a number');
  }
  final JetValue width = args[1];
  // The limit keeps a mistyped width from filling the memory.
  if (width is! JetNumber || !(width.value >= 0 && width.value <= 10000)) {
    return JetError('$name width must be a number from 0 to 10000');
  }
  final JetValue fill = args.length == 3 ? args[2] : const JetString(' ');
  if (fill is! JetString || fill.value.length != 1) {
    return JetError('$name fills with a single character');
  }
  return JetString(pad(jetStringify(v), width.value.toInt(), fill.value));
}

JetValue _replace(List<JetValue> args, EvalContext c) {
  if (args.length != 3) return const JetError('REPLACE expects 3 arguments');
  if (args
      case [
        JetString(value: final String s),
        JetString(value: final String from),
        JetString(value: final String to),
      ]) {
    return from.isEmpty
        ? const JetError('REPLACE needs a text to look for')
        : JetString(s.replaceAll(from, to));
  }
  return const JetError('REPLACE expects strings');
}

JetValue _test(List<JetValue> args, String name,
    bool Function(String s, String part) test) {
  if (args.length != 2) return JetError('$name expects 2 arguments');
  final JetValue s = args[0];
  final JetValue part = args[1];
  return s is JetString && part is JetString
      ? JetBool(test(s.value, part.value))
      : JetError('$name expects strings');
}
