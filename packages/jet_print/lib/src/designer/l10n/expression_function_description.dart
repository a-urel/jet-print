/// The one-line description of each function in the expression editor's palette.
library;

import '../template/expression_function_catalog.dart';
import 'jet_print_localizations.dart';

/// What [function] gives, in one line, or null for a function of the host,
/// which the library knows only by name.
///
/// Every function of the built-in catalog has one:
/// `expression_function_description_test.dart` fails for a new one without.
String? expressionFunctionDescription(
    ExpressionFunction function, JetPrintLocalizations l10n) {
  if (function.group == ExpressionFunctionGroup.host) return null;
  return switch (function.name) {
    'UPPER' => l10n.exprFnUpper,
    'LOWER' => l10n.exprFnLower,
    'TRIM' => l10n.exprFnTrim,
    'LENGTH' => l10n.exprFnLength,
    'CONCAT' => l10n.exprFnConcat,
    'SUBSTRING' => l10n.exprFnSubstring,
    'FORMAT' => l10n.exprFnFormat,
    'REPLACE' => l10n.exprFnReplace,
    'PADLEFT' => l10n.exprFnPadLeft,
    'PADRIGHT' => l10n.exprFnPadRight,
    'WORDS' => l10n.exprFnWords,
    'MONEYWORDS' => l10n.exprFnMoneyWords,
    'ROMAN' => l10n.exprFnRoman,
    'ABS' => l10n.exprFnAbs,
    'ROUND' => l10n.exprFnRound,
    'CEIL' => l10n.exprFnCeil,
    'FLOOR' => l10n.exprFnFloor,
    'MIN' => function.group == ExpressionFunctionGroup.aggregate
        ? l10n.exprFnMinOfRows
        : l10n.exprFnMin,
    'MAX' => function.group == ExpressionFunctionGroup.aggregate
        ? l10n.exprFnMaxOfRows
        : l10n.exprFnMax,
    'IF' => l10n.exprFnIf,
    'COALESCE' => l10n.exprFnCoalesce,
    'ISNULL' => l10n.exprFnIsNull,
    'IIF' => l10n.exprFnIif,
    'INRANGE' => l10n.exprFnInRange,
    'CONTAINS' => l10n.exprFnContains,
    'STARTSWITH' => l10n.exprFnStartsWith,
    'ENDSWITH' => l10n.exprFnEndsWith,
    'ADDDAYS' => l10n.exprFnAddDays,
    'ADDMONTHS' => l10n.exprFnAddMonths,
    'ADDYEARS' => l10n.exprFnAddYears,
    'GETDAY' => l10n.exprFnGetDay,
    'GETMONTH' => l10n.exprFnGetMonth,
    'GETYEAR' => l10n.exprFnGetYear,
    'DATEDIFFDAY' => l10n.exprFnDateDiffDay,
    'DATEDIFFMONTH' => l10n.exprFnDateDiffMonth,
    'SUM' => l10n.exprFnSum,
    'AVG' => l10n.exprFnAvg,
    'COUNT' => l10n.exprFnCount,
    'CARRIED' => l10n.exprFnCarried,
    'BROUGHT' => l10n.exprFnBrought,
    _ => null,
  };
}
