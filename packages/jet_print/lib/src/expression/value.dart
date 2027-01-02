/// The runtime value model of the expression engine.
///
/// [JetValue] is a sealed type with one variant per supported value kind, plus
/// a [JetError] variant. Errors are values: a failed operation yields a
/// [JetError] that propagates through the evaluator, so evaluation never throws
/// (render-don't-crash). Numbers are always `double` (the all-double model).
library;

/// A runtime expression value.
sealed class JetValue {
  const JetValue();

  /// Lifts a raw Dart value (e.g. a `DataRow` field) into a [JetValue].
  ///
  /// `null`→[JetNull]; `bool`→[JetBool]; `int`/`double`→[JetNumber] (ints widen
  /// to `double`); `String`→[JetString]; `DateTime`→[JetDate]; an existing
  /// [JetValue] is returned unchanged. Any other runtime type yields a
  /// [JetError] (the strict model surfaces unsupported data rather than
  /// guessing).
  factory JetValue.from(Object? raw) {
    if (raw is JetValue) return raw;
    if (raw == null) return const JetNull();
    if (raw is bool) return JetBool(raw);
    if (raw is num) return JetNumber(raw.toDouble());
    if (raw is String) return JetString(raw);
    if (raw is DateTime) return JetDate(raw);
    return JetError('Unsupported value type: ${raw.runtimeType}');
  }
}

/// The absence of a value.
final class JetNull extends JetValue {
  /// Creates the null value.
  const JetNull();

  @override
  bool operator ==(Object other) => other is JetNull;

  @override
  int get hashCode => (JetNull).hashCode;

  @override
  String toString() => 'JetNull()';
}

/// A boolean value.
final class JetBool extends JetValue {
  /// Creates a boolean value.
  const JetBool(this.value);

  /// The wrapped boolean.
  final bool value;

  @override
  bool operator ==(Object other) => other is JetBool && other.value == value;

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => 'JetBool($value)';
}

/// A numeric value. Always `double` (the all-double model).
///
/// That is the 1.0 behaviour, not a placeholder (#95): money is a binary
/// double here, so a sum carries the usual tiny drift, and a column that
/// should foot to zero can total `-6e-8`. Formatting hides that drift where it
/// shows: a value that rounds to zero at the pattern's precision prints as
/// `0,00`, never `-0,00`. Comparisons see the raw double, so test a total
/// against zero after rounding it, e.g. `ROUND($V{balance}, 2) == 0`.
final class JetNumber extends JetValue {
  /// Creates a numeric value.
  const JetNumber(this.value);

  /// The wrapped number.
  final double value;

  @override
  bool operator ==(Object other) => other is JetNumber && other.value == value;

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => 'JetNumber($value)';
}

/// A string value.
final class JetString extends JetValue {
  /// Creates a string value.
  const JetString(this.value);

  /// The wrapped string.
  final String value;

  @override
  bool operator ==(Object other) => other is JetString && other.value == value;

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => 'JetString($value)';
}

/// A timestamp value.
final class JetDate extends JetValue {
  /// Creates a timestamp value.
  const JetDate(this.value);

  /// The wrapped timestamp.
  final DateTime value;

  @override
  bool operator ==(Object other) => other is JetDate && other.value == value;

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => 'JetDate($value)';
}

/// A failed evaluation, carrying a human-readable [message].
///
/// A value, not an exception: it propagates through the evaluator and is
/// rendered as `!ERR` (plus a diagnostic) by the render stage.
final class JetError extends JetValue {
  /// Creates an error value with the given [message].
  const JetError(this.message);

  /// Why evaluation failed.
  final String message;

  @override
  bool operator ==(Object other) =>
      other is JetError && other.message == message;

  @override
  int get hashCode => message.hashCode;

  @override
  String toString() => 'JetError($message)';
}

/// VM-consistent stringification: Dart's `double.toString()` diverges on web
/// (JS) for integer-valued doubles (`5.0` → `'5'` instead of `'5.0'`).
/// Reproduce the VM representation so rendered numbers match across platforms
/// (and the macOS goldens). Only integer-valued finite doubles below the
/// scientific-notation threshold differ; everything else already agrees.
String _doubleToString(double v) {
  if (v.isFinite && v == v.truncateToDouble() && v.abs() < 1e21) {
    return '${v.toStringAsFixed(0)}.0';
  }
  return v.toString();
}

/// Renders a [JetValue] to display text when it is printed by itself. Inside a
/// longer text it goes through [jetJoinText] instead.
///
/// [JetNull]→`''`; [JetBool]→`'true'`/`'false'`; [JetNumber]→`double.toString()`
/// (so `5.0` prints `5.0` on both VM and web — use `FORMAT` for presentation);
/// [JetString]→its text; [JetDate]→ISO 8601; [JetError]→`'!ERR'`.
String jetStringify(JetValue value) => switch (value) {
      JetNull() => '',
      JetBool(value: final bool v) => v.toString(),
      JetNumber(value: final double v) => _doubleToString(v),
      JetString(value: final String v) => v,
      JetDate(value: final DateTime v) => v.toIso8601String(),
      JetError() => '!ERR',
    };

/// Renders a [JetValue] as part of a longer text, for `CONCAT` and for `+`
/// between a text and a number.
///
/// As [jetStringify], but a whole number has no decimal part: `5.0` is `5`, and
/// negative zero is `0`. From `1e21` on, a number keeps its scientific form.
/// The same on the VM and the web.
String jetJoinText(JetValue value) {
  if (value is JetNumber) {
    final double v = value.value;
    if (v == 0) return '0';
    if (v.isFinite && v == v.truncateToDouble() && v.abs() < 1e21) {
      return v.toStringAsFixed(0);
    }
  }
  return jetStringify(value);
}

/// Compares two [JetValue]s that share an orderable type.
///
/// Returns a negative/zero/positive sign for [a] vs [b] when both are
/// [JetNumber], both [JetString], or both [JetDate]; returns `null` when the
/// types differ or are not orderable (null/bool/error). Used by the evaluator's
/// `< <= > >=` and the aggregate calculator's MIN/MAX.
int? jetCompare(JetValue a, JetValue b) {
  if (a is JetNumber && b is JetNumber) return a.value.compareTo(b.value);
  if (a is JetString && b is JetString) return a.value.compareTo(b.value);
  if (a is JetDate && b is JetDate) return a.value.compareTo(b.value);
  return null;
}
