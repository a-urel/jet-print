/// The reserved page-scoped variable names — the single authority.
/// Their *values* are resolvable only by Layout (008), which imports this set;
/// 007b rejects their use in the bands and expressions it processes.
library;

/// The names of the page variables an expression can read with `$V{…}`.
///
/// They have a value only in the page header and footer, where each prints as
/// whole-number text:
///
/// ```dart
/// '"Page " + \$V{${JetPageVariables.pageNumber}}'
/// ```
///
/// is the expression `"Page " + $V{PAGE_NUMBER}`. In any other band a page
/// variable is an error, which the render diagnostics report.
abstract final class JetPageVariables {
  /// The number of the page being printed, from 1.
  static const String pageNumber = 'PAGE_NUMBER';

  /// The number of pages in the report.
  static const String pageCount = 'PAGE_COUNT';
}

/// Variable names that denote page-scoped values (resolved at layout time).
const Set<String> kPageScopedVariables = <String>{
  JetPageVariables.pageNumber,
  JetPageVariables.pageCount,
};
