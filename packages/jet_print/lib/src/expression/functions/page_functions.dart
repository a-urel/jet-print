/// The functions that carry a total from page to page: `CARRIED`, `BROUGHT`.
library;

import '../aggregate/aggregate_functions.dart';
import '../eval_context.dart';
import '../function_registry.dart';
import '../value.dart';

/// Registers the page-total wrappers into [registry].
///
/// Where they mean something, in a page header or footer around an aggregate,
/// the filler replaces the whole call before anything is evaluated
/// (`liftPageAggregates`). A call that reaches the evaluator is therefore
/// misplaced, and says so.
void registerPageFunctions(JetFunctionRegistry registry) {
  for (final String name in pageTotalWrappers.keys) {
    registry.register(
        name,
        (List<JetValue> args, EvalContext _) =>
            JetError('$name needs an aggregate, as in $name(SUM(...)), and '
                'works only in a page header or footer'));
  }
}
