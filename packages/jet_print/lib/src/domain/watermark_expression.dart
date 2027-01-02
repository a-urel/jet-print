/// What a [Watermark.expression] may read, stated once for the renderer and for
/// `validate`.
library;

import '../expression/expression.dart';
import '../expression/expression_exception.dart';

/// The reason [source] cannot print as a watermark, or null when it can as far
/// as its text tells: it must parse, and read nothing but parameters, since a
/// page has no data row and the mark is the same on every page.
String? watermarkExpressionProblem(String source) {
  final Expression expression;
  try {
    expression = Expression.parse(source);
  } on ExpressionException catch (e) {
    return 'watermark failed to parse: ${e.message}';
  }
  final refs = expression.references;
  final List<String> unavailable = <String>[
    ...refs.fields.toList()..sort(),
    ...refs.variables.toList()..sort(),
  ];
  if (unavailable.isEmpty) return null;
  return 'watermark reads ${unavailable.join(', ')}, but only parameters are '
      'available to a watermark';
}

/// The parameters [source] reads that are not in [known], sorted; empty when it
/// does not parse, which [watermarkExpressionProblem] reports.
List<String> unknownWatermarkParameters(String source, Set<String> known) {
  try {
    return Expression.parse(source)
        .references
        .params
        .where((String name) => !known.contains(name))
        .toList()
      ..sort();
  } on ExpressionException {
    return const <String>[];
  }
}
