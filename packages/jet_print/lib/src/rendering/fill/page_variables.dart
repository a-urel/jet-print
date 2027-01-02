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

  /// The number of the page within its section, from 1.
  ///
  /// A section is the run of pages from one page that a group with
  /// `startNewPage` opened to the next, or the whole report without one. Only a
  /// group of the report's top-level scope opens a section, not one in a nested
  /// list.
  static const String sectionPageNumber = 'SECTION_PAGE_NUMBER';

  /// The number of pages in the section the page belongs to.
  static const String sectionPageCount = 'SECTION_PAGE_COUNT';
}

/// Variable names that denote page-scoped values (resolved at layout time).
const Set<String> kPageScopedVariables = <String>{
  JetPageVariables.pageNumber,
  JetPageVariables.pageCount,
  JetPageVariables.sectionPageNumber,
  JetPageVariables.sectionPageCount,
};
