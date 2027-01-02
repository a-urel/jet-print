/// The watermark text field's projection between what is typed and the model.
///
/// It is narrower than the value field's (`value_template_compiler.dart`): only
/// a whole `{ … }` is an expression. A watermark has no data row, so `[name]`
/// is not a field binding but the text it looks like, and a text is kept to the
/// letter, backslashes included.
library;

import 'value_template_compiler.dart';

/// A text that would read as an expression, or as the escape of one.
final RegExp _needsEscape = RegExp(r'^\\*\{.*\}$', dotAll: true);

/// Parses the field's [raw] text: `{ … }` is an expression when it is
/// well-formed, and anything else is the watermark's text.
///
/// A leading backslash makes a text in braces literal: `\{DRAFT}` prints
/// `{DRAFT}`.
ValueParse parseWatermarkValue(String raw) {
  if (!_needsEscape.hasMatch(raw)) return LiteralValue(raw);
  if (raw.startsWith(r'\')) return LiteralValue(raw.substring(1));
  final ValueParse parsed = parseValueField(raw);
  return parsed is BindingValue ? parsed : LiteralValue(raw);
}

/// The field's display of a fixed watermark [text], such that
/// [parseWatermarkValue] gives the same text back.
String displayWatermarkText(String text) =>
    _needsEscape.hasMatch(text) ? '\\$text' : text;

/// The field's display of a watermark [expression].
String displayWatermarkExpression(String expression) {
  final String token = reverseCompile(expression).text;
  return parseWatermarkValue(token) == BindingValue(expression)
      ? token
      : '{$expression}';
}
