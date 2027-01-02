/// The ready-made number patterns for money.
library;

/// Number patterns for `TextElement.format` and the `FORMAT` function, so that
/// an app need not repeat them as strings.
///
/// They are the patterns of the designer's *Currency* and *Decimal* presets.
/// The `,` and `.` stand for the separators of `RenderOptions.locale`, and the
/// amount is rounded to two decimal digits.
///
/// ```dart
/// TextElement(
///   id: 'total',
///   bounds: JetRect(x: 0, y: 0, width: 100, height: 16),
///   expression: r'SUM($F{amount})',
///   format: JetFormatPatterns.currency,
/// )
/// ```
abstract final class JetFormatPatterns {
  /// An amount with its currency: `₺1.234,50` under `Locale('tr')` with
  /// `RenderOptions.currencySymbol` set to `₺`.
  ///
  /// Without a symbol in the render options the ISO code of the locale's
  /// currency prints: `TRY1.234,50`.
  static const String currency = '¤#,##0.00';

  /// The same amount without a currency, as in the columns of a ledger:
  /// `1,234.50`, or `1.234,50` under `Locale('tr')`.
  static const String decimal = '#,##0.00';
}
