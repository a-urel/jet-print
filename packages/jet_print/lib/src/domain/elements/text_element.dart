/// A static or (later) data-bound text element.
library;

import '../bool_property.dart';
import '../copy_support.dart';
import '../geometry.dart';
import '../report_element.dart';
import '../styles/text_style.dart';
import '../value_equality.dart';

/// Renders [text] within its [bounds] using [style]. For this iteration [text]
/// is a literal string; expression binding arrives with the expression engine.
class TextElement extends ReportElement with ValueEquality {
  /// Creates a text element. Give [text] for a fixed text, or [expression] for
  /// one computed from each row: its result replaces [text], which can then be
  /// left out.
  const TextElement({
    required super.id,
    required super.bounds,
    String? text,
    this.style = JetTextStyle.fallback,
    this.expression,
    this.format,
    super.name,
    super.visible,
    super.printable,
  })  : assert(text != null || expression != null,
            'A TextElement needs a text or an expression.'),
        text = text ?? '';

  /// The literal text to render (the resolved value after Fill, or the authored
  /// literal when [expression] is null). Empty when it was left out.
  final String text;

  /// Text appearance.
  final JetTextStyle style;

  /// Optional data-binding expression (005a). Null for static text.
  final String? expression;

  /// Optional display format (013) — an ICU number/date pattern applied to the
  /// resolved value at render time. Null/empty means the value is shown as-is.
  ///
  /// The pattern's symbols are placeholders, not literal characters: `,` is
  /// "the grouping separator" and `.` is "the decimal separator", and which
  /// characters those are comes from `RenderOptions.locale`. So `#,##0.00`
  /// prints `1,234.50` under `en` and `1.234,50` under `tr` or `de`. Month
  /// and day names in a date pattern follow the same locale, and the `FORMAT`
  /// expression function reads it too. `JetFormatPatterns` has the patterns for
  /// money.
  final String? format;

  @override
  String get typeKey => 'text';

  /// Returns a copy with the given fields replaced; all others are preserved.
  ///
  /// The nullable fields ([expression], [format], [name]) take a thunk: omit
  /// to preserve, pass `() => value` to replace (`() => null` clears).
  TextElement copyWith(
          {String? text,
          JetTextStyle? style,
          JetRect? bounds,
          String? Function()? expression,
          String? Function()? format,
          String? Function()? name,
          BoolProperty? visible,
          bool? printable}) =>
      TextElement(
        id: id,
        bounds: bounds ?? this.bounds,
        text: text ?? this.text,
        style: style ?? this.style,
        expression: pick(expression, this.expression),
        format: pick(format, this.format),
        name: pick(name, this.name),
        visible: visible ?? this.visible,
        printable: printable ?? this.printable,
      );

  @override
  TextElement withBounds(JetRect bounds) => copyWith(bounds: bounds);

  @override
  TextElement withName(String? name) => copyWith(name: () => name);

  @override
  TextElement withVisible(BoolProperty visible) => copyWith(visible: visible);

  @override
  TextElement withPrintable(bool printable) => copyWith(printable: printable);

  @override
  List<Object?> get props =>
      <Object?>[...baseProps, text, style, expression, format];

  @override
  String toString() => 'TextElement($id, "$text"'
      '${expression == null ? '' : ', expr: "$expression"'}'
      '${format == null ? '' : ', fmt: "$format"'})';
}
