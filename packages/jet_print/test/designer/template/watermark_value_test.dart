// The watermark field's projection: `{ … }` is an expression, anything else is
// the text itself, kept to the letter.
import 'package:flutter_test/flutter_test.dart';
import 'package:jet_print/src/designer/template/value_template_compiler.dart';
import 'package:jet_print/src/designer/template/watermark_value.dart';

void main() {
  test('braces make an expression', () {
    expect(parseWatermarkValue(r'{$P{status}}'),
        const BindingValue(r'$P{status}'));
    expect(parseWatermarkValue(r'{upper($P{status})}'),
        const BindingValue(r'UPPER($P{status})'));
  });

  test('an expression shows in braces and comes back unchanged', () {
    for (final String source in <String>[
      r'$P{status}', r'UPPER($P{status})', r'$P{a} == "x" ? "COPY" : ""', //
      r'$F{name}',
    ]) {
      final String shown = displayWatermarkExpression(source);
      expect(shown, startsWith('{'));
      expect(parseWatermarkValue(shown), BindingValue(source), reason: shown);
    }
  });

  test('everything else is the text as typed', () {
    for (final String text in <String>[
      'DRAFT', '[DRAFT]', r'C:\temp', r'$P{status}', '{', '', '{broken', //
    ]) {
      expect(parseWatermarkValue(text), LiteralValue(text), reason: text);
      expect(displayWatermarkText(text), text, reason: text);
    }
  });

  test('a stored text in braces is shown escaped and comes back unchanged', () {
    for (final String text in <String>[
      r'{$P{status}}', '{DRAFT}', r'\{DRAFT}', r'\\{DRAFT}', //
    ]) {
      expect(displayWatermarkText(text), '\\$text');
      expect(
          parseWatermarkValue(displayWatermarkText(text)), LiteralValue(text));
    }
  });
}
