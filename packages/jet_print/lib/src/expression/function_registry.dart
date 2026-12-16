/// The expression function registry — the evaluator's name→function table.
///
/// **Internal seam, not a host extension point.** [JetFunctionRegistry] is not
/// exported from `lib/jet_print.dart`. A host contributes functions as
/// `JetFunction`s through `RenderOptions.functions`; `JetReportEngine` builds
/// one registry per render from the built-ins and that list
/// (`expression/host_functions.dart`) and hands it to the fill and the layout.
library;

import 'eval_context.dart';
import 'value.dart';

/// A callable expression function: receives already-evaluated [args] and the
/// [context], and returns a [JetValue].
///
/// The evaluator auto-propagates a [JetError] argument before calling a
/// function, so implementations only ever see non-error [args] — they validate
/// arity and types and return a [JetError] on a violation.
typedef JetExprFn = JetValue Function(List<JetValue> args, EvalContext context);

/// A mutable name→function table consulted by the evaluator for call nodes.
///
/// The library's own registration seam: `registerBuiltInFunctions` and the
/// per-family `register*Functions` helpers fill one at fill/layout setup.
/// Built-in names are UPPERCASE by convention and lookup is case-sensitive.
/// It is not reachable from outside the package — see the library dartdoc.
class JetFunctionRegistry {
  final Map<String, JetExprFn> _functions = <String, JetExprFn>{};

  /// Registers [fn] under [name], replacing any existing entry.
  void register(String name, JetExprFn fn) => _functions[name] = fn;

  /// Returns the function registered under [name], or `null` if none.
  JetExprFn? lookup(String name) => _functions[name];

  /// The names currently registered, in registration order.
  ///
  /// Introspection only — dispatch goes through [lookup]. It exists so the
  /// designer's fx palette can be pinned against the names the evaluator can
  /// actually dispatch (see
  /// `test/architecture/expression_function_catalog_registration_test.dart`).
  Iterable<String> get registeredNames => _functions.keys;
}
