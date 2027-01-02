/// The page-scoped [EvalContext]: resolves `PAGE_NUMBER`/`PAGE_COUNT`, the
/// page's own variables and report `$P{}` parameters for page-chrome text substitution. Pure value
/// resolution — diagnostics are surfaced by the layouter's static pre-pass.
library;

import '../../expression/eval_context.dart';
import '../../expression/function_registry.dart';
import '../../expression/value.dart';
import '../fill/page_variables.dart';

/// An [EvalContext] over a single page's number/count and the report params.
class PageEvalContext implements EvalContext {
  /// Creates a context for page [pageNumber] of [pageCount], with the
  /// already-normalized [params] (e.g. `FilledReport.params`) and the [functions]
  /// registry. Unlike the row-scoped contexts, params are pre-lifted to [JetValue]
  /// at the IR boundary (008c), so this resolver does no per-lookup conversion.
  /// [pageVariables] holds what else this page can read: its place in its
  /// section and its totals (decision 0011).
  PageEvalContext({
    required int pageNumber,
    required int pageCount,
    required Map<String, JetValue> params,
    required JetFunctionRegistry functions,
    Map<String, JetValue> pageVariables = const <String, JetValue>{},
  })  : _pageNumber = pageNumber,
        _pageCount = pageCount,
        _params = params,
        _functions = functions,
        _pageVariables = pageVariables;

  final int _pageNumber;
  final int _pageCount;
  final Map<String, JetValue> _params;
  final JetFunctionRegistry _functions;
  final Map<String, JetValue> _pageVariables;

  @override
  JetFunctionRegistry get functions => _functions;

  @override
  JetValue resolveField(String name) => const JetNull();

  @override
  JetValue resolveParam(String name) => _params[name] ?? const JetNull();

  @override
  JetValue resolveVariable(String name) {
    // The report-wide page names (kPageScopedVariables, §2).
    // Resolved as strings: the engine is all-double, so a JetNumber would render
    // "1.0", and `+` will not concatenate a string literal with a number (008c §4).
    if (name == JetPageVariables.pageNumber) return JetString('$_pageNumber');
    if (name == JetPageVariables.pageCount) return JetString('$_pageCount');
    return _pageVariables[name] ?? const JetNull();
  }
}
