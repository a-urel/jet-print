/// Built-in logic functions for the expression engine.
library;

import '../eval_context.dart';
import '../function_registry.dart';
import '../value.dart';

/// Registers `IF`, `COALESCE`, `ISNULL`, `IIF`, `INRANGE`.
///
/// `IIF` and `INRANGE` are named and defined as in DevExpress Reporting
/// (decision 0016). `IIF(c1, a, c2, b, …, otherwise)` is the value after the
/// first condition that is true. `INRANGE(v, from, to)` includes `from` and not
/// `to`, so that neighbouring ranges share no value.
///
/// `IF(cond, a, b)` evaluates *all* arguments (functions receive pre-evaluated
/// values); use the `?:` operator when short-circuit evaluation is required.
void registerLogicFunctions(JetFunctionRegistry registry) {
  registry
    ..register('IF', _if)
    ..register('COALESCE', _coalesce)
    ..register('ISNULL', _isNull)
    ..register('IIF', _iif)
    ..register('INRANGE', _inRange);
}

JetValue _if(List<JetValue> args, EvalContext c) {
  if (args.length != 3) return const JetError('IF expects 3 arguments');
  final JetValue cond = args[0];
  return switch (cond) {
    JetBool(value: final bool b) => b ? args[1] : args[2],
    _ => const JetError('IF condition must be boolean'),
  };
}

JetValue _coalesce(List<JetValue> args, EvalContext c) {
  for (final JetValue v in args) {
    if (v is! JetNull) return v;
  }
  return const JetNull();
}

JetValue _isNull(List<JetValue> args, EvalContext c) {
  if (args.length != 1) return const JetError('ISNULL expects 1 argument');
  return JetBool(args[0] is JetNull);
}

JetValue _iif(List<JetValue> args, EvalContext c) {
  if (args.length < 3 || args.length.isEven) {
    return const JetError(
        'IIF expects pairs of a condition and a value, and a last value');
  }
  for (int i = 0; i < args.length - 1; i += 2) {
    final JetValue condition = args[i];
    if (condition is! JetBool) {
      return const JetError('IIF conditions must be boolean');
    }
    if (condition.value) return args[i + 1];
  }
  return args.last;
}

JetValue _inRange(List<JetValue> args, EvalContext c) {
  if (args.length != 3) return const JetError('INRANGE expects 3 arguments');
  final int? from = jetCompare(args[0], args[1]);
  final int? to = jetCompare(args[0], args[2]);
  return from == null || to == null
      ? const JetError('INRANGE expects three values of one type')
      : JetBool(from >= 0 && to < 0);
}
