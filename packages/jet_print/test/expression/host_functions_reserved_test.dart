// The names a host may not register (decision 0009, points 5 and 6).
//
// A literal on purpose. Deriving it from the registry would let a built-in
// added in a 2.x minor join the list in silence, and an app whose own function
// has that name would stop rendering on upgrade.
import 'package:flutter_test/flutter_test.dart';
import 'package:jet_print/src/expression/eval_context.dart';
import 'package:jet_print/src/expression/expression.dart';
import 'package:jet_print/src/expression/function_registry.dart';
import 'package:jet_print/src/expression/functions/built_in_functions.dart';
import 'package:jet_print/src/expression/host_functions.dart';
import 'package:jet_print/src/expression/value.dart';

void main() {
  test('the reserved names are exactly those of 2.0.0', () {
    expect(reservedFunctionNames, <String>{
      'ABS', 'ROUND', 'CEIL', 'FLOOR', 'MIN', 'MAX', //
      'UPPER', 'LOWER', 'TRIM', 'LENGTH', 'CONCAT', 'SUBSTRING', //
      'IF', 'COALESCE', 'ISNULL', 'FORMAT', //
      'SUM', 'AVG', 'COUNT', //
      'CARRIED', 'BROUGHT',
    });
  });

  test('a host function wins over a built-in added after 2.0.0', () {
    final JetFunctionRegistry registry = JetFunctionRegistry();
    registerBuiltInFunctions(registry);
    registry.register('LATER', (_, __) => const JetString('library'));
    registerHostFunctions(registry, <JetFunction>[
      JetFunction(
          name: 'LATER',
          minArgs: 0,
          maxArgs: 0,
          evaluate: (_) => const JetString('host')),
    ]);
    expect(
        Expression.parse('LATER()')
            .evaluate(RowEvalContext(functions: registry)),
        const JetString('host'));
  });
}
