/// The reserved page-scoped variable names — the single authority.
/// Their *values* are resolvable only by Layout (008), which imports this set;
/// 007b rejects their use in the bands and expressions it processes.
library;

/// Variable names that denote page-scoped values (resolved at layout time).
///
/// A section is the run of pages from one `startNewPage` break to the next, or
/// the whole report when it has none (decision 0011).
const Set<String> kPageScopedVariables = <String>{
  'PAGE_NUMBER',
  'PAGE_COUNT',
  'SECTION_PAGE_NUMBER',
  'SECTION_PAGE_COUNT',
};
