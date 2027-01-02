/// Expression functions a host contributes to its own reports.
///
/// The public door to the evaluator's private function registry: a host
/// describes a function as a [JetFunction] and passes a list of them to a
/// render and to the designer; [registerHostFunctions] adds them to the
/// registry that render uses.
library;

import 'aggregate/aggregate_functions.dart';
import 'eval_context.dart';
import 'function_registry.dart';
import 'functions/built_in_functions.dart';
import 'value.dart';

/// An expression function the host adds to the built-in ones, for what only its
/// application knows how to compute.
///
/// An invoice that prints its total in words in a way the built-in `MONEYWORDS`
/// does not, where `amountInWords` is the host's own code:
///
/// ```dart
/// final List<JetFunction> functions = <JetFunction>[
///   JetFunction(
///     name: 'INWORDS',
///     minArgs: 1,
///     maxArgs: 1,
///     evaluate: (List<JetValue> args) => switch (args.single) {
///       JetNumber(:final double value) => JetString(amountInWords(value)),
///       JetNull() => const JetString(''),
///       _ => const JetError('INWORDS expects a number'),
///     },
///   ),
/// ];
/// ```
///
/// A text element in the summary band can now read `{INWORDS(SUM([total]))}`.
/// Pass the same list to `RenderOptions.functions`, which the preview, the PDF
/// and the print all come from, and to `JetReportDesigner.functions` or
/// `JetReportWorkspace.functions`, so that the expression editor offers it.
///
/// **The function is never saved.** The report keeps only the call, as part of
/// the expression's text. Printed by an app that does not pass the function, the
/// element reads `!ERR` and the render diagnostics name what is missing.
///
/// **[name]** is what the expression calls: capital letters `A`–`Z`, digits and
/// `_`, starting with a letter. The names of the first built-in functions and of
/// the aggregates (`ROUND`, `SUM`, …) are reserved. A built-in that came later,
/// such as `WORDS`, never takes a name away from a host: the host's function of
/// that name wins. A reserved or malformed name, a name listed twice or an
/// argument range nothing can satisfy throws an [ArgumentError] when the render
/// starts or the designer is built.
///
/// **Failures stay in the element.** A call with the wrong number of arguments,
/// a [JetError] the function returns and anything it throws all print as `!ERR`
/// with one diagnostic that names the function, and the rest of the report
/// prints.
///
/// **Keep it pure.** It runs on every render, any number of times and in any
/// order, so the same arguments must give the same result: a function that reads
/// a clock or live data makes the preview and the PDF differ.
class JetFunction {
  /// Describes the function [name], which takes [minArgs] to [maxArgs]
  /// arguments and computes its result with [evaluate].
  const JetFunction({
    required this.name,
    required this.minArgs,
    required this.maxArgs,
    required this.evaluate,
  });

  /// The name an expression calls it by, in capitals: `INWORDS`.
  final String name;

  /// The least number of arguments a call must have.
  final int minArgs;

  /// The most arguments a call may have; null for no limit.
  final int? maxArgs;

  /// Computes the result from the evaluated arguments.
  ///
  /// The number of arguments is already checked against [minArgs] and
  /// [maxArgs]; their types are not. An empty field or parameter arrives as
  /// [JetNull], and the page variables, such as `$V{PAGE_NUMBER}`, as
  /// text. A [JetError] never arrives: an argument that failed is the
  /// result of the whole call. Return a [JetError] for an argument the function
  /// cannot use, with a message for the report's author.
  final JetValue Function(List<JetValue> args) evaluate;
}

/// The names a host may not register: the built-in functions and inline
/// aggregates there were when this seam opened.
///
/// **Frozen for 2.x** (`docs/decisions/0009`). A built-in added later stays out
/// of this set, so that an app whose own function already has that name keeps
/// rendering, and keeps its own result.
const Set<String> reservedFunctionNames = <String>{
  'ABS', 'ROUND', 'CEIL', 'FLOOR', 'MIN', 'MAX', //
  'UPPER', 'LOWER', 'TRIM', 'LENGTH', 'CONCAT', 'SUBSTRING', //
  'IF', 'COALESCE', 'ISNULL', 'FORMAT', //
  'SUM', 'AVG', 'COUNT', //
  'CARRIED', 'BROUGHT',
};

/// The designer writes every call in capitals, so no other name is callable.
final RegExp _callableName = RegExp(r'^[A-Z][A-Z0-9_]*$');

/// Throws an [ArgumentError] for the first entry of [functions] that breaks a
/// rule stated on [JetFunction].
void checkHostFunctions(Iterable<JetFunction> functions) {
  final Set<String> seen = <String>{};
  for (final JetFunction f in functions) {
    void refuse(String why) =>
        throw ArgumentError('Host function "${f.name}" $why');
    if (!_callableName.hasMatch(f.name)) {
      refuse('needs a name of capital letters A-Z, digits and "_" that starts '
          'with a letter');
    }
    if (reservedFunctionNames.contains(f.name)) {
      refuse('has the name of a built-in function');
    }
    if (!seen.add(f.name)) refuse('is listed twice');
    final int? max = f.maxArgs;
    if (f.minArgs < 0 || (max != null && max < f.minArgs)) {
      refuse('has an impossible argument range: ${f.minArgs} to $max');
    }
  }
}

/// Adds [functions] to [registry], over any built-in of the same name, after
/// [checkHostFunctions]. Each is wrapped so that a wrong argument count and a
/// throw become a [JetError], which keeps the evaluator's promise never to
/// throw.
void registerHostFunctions(
    JetFunctionRegistry registry, Iterable<JetFunction> functions) {
  checkHostFunctions(functions);
  for (final JetFunction f in functions) {
    registry.register(f.name, (List<JetValue> args, EvalContext _) {
      final int? max = f.maxArgs;
      if (args.length < f.minArgs || (max != null && args.length > max)) {
        return JetError('${f.name} expects ${_argumentCount(f)}');
      }
      try {
        final JetValue result = f.evaluate(args);
        // The diagnostic shows only the message, so it has to say who failed.
        return result is JetError && !result.message.contains(f.name)
            ? JetError('${f.name}: ${result.message}')
            : result;
      } catch (e) {
        return JetError('${f.name} threw: $e');
      }
    });
  }
}

String _argumentCount(JetFunction f) {
  final int min = f.minArgs;
  final int? max = f.maxArgs;
  String plural(int n) => n == 1 ? '1 argument' : '$n arguments';
  if (max == null) return 'at least ${plural(min)}';
  return min == max ? plural(min) : '$min to ${plural(max)}';
}

/// Whether a call to a name resolves when a host passes [functions]: a
/// built-in, an inline aggregate, or one of the host's own.
bool Function(String name) functionNameLookup(Iterable<JetFunction> functions) {
  final JetFunctionRegistry registry = JetFunctionRegistry();
  registerBuiltInFunctions(registry);
  final Set<String> names = <String>{
    ...registry.registeredNames,
    for (final JetFunction f in functions) f.name,
  };
  return (String name) =>
      names.contains(name) || aggregateCalculationFor(name) != null;
}
