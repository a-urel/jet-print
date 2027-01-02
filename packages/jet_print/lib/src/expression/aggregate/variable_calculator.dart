/// One-pass variable & aggregate calculator.
library;

import '../../data/data_row.dart';
import '../../domain/report_group.dart';
import '../../domain/report_variable.dart';
import '../eval_context.dart';
import '../expression.dart';
import '../expression_exception.dart';
import '../function_registry.dart';
import '../value.dart';
import 'group_breaks.dart';
import 'variable_accumulator.dart';

/// Builds an [EvalContext] for one evaluation. Fill injects this so variable and
/// group expressions evaluate through its diagnostics-tracking context (007b).
typedef EvalContextFactory = EvalContext Function({
  DataRow? row,
  Map<String, Object?> params,
  Map<String, JetValue> variables,
  required JetFunctionRegistry functions,
});

/// Computes report variables row-by-row, folding aggregates and resetting
/// group-scoped variables on group breaks.
///
/// Usage (the Fill stage drives this): call [start], then [advance] once per
/// data row in order; read [valueOf]/[values] after each advance to feed
/// element-expression evaluation, and [brokenGroups] to drive group footers
/// (008). Variables fold in declaration order; a variable's expression sees the
/// current [values] (updated for earlier-declared variables this row) via
/// `$V{}`.
class VariableCalculator {
  /// Creates a calculator over [variables] and [groups] (outermost first),
  /// compiling each expression once with [functions].
  ///
  /// Never throws on a malformed expression. A variable whose expression does
  /// not parse evaluates to a `JetError` on every row, whatever its
  /// calculation (so it prints `!ERR`, never a plausible-looking total); a
  /// group key that does not parse is a constant, so that group never breaks.
  /// Each failure is listed once in [compileErrors] for the caller to report,
  /// naming a group by its [groupLabels] entry when it has one: a group's
  /// `name` here is its key, which need not be what the author sees (#100).
  VariableCalculator({
    required List<ReportVariable> variables,
    required List<ReportGroup> groups,
    required JetFunctionRegistry functions,
    EvalContextFactory? contextFactory,
    Map<String, String> groupLabels = const <String, String>{},
  })  : _variables = List<ReportVariable>.unmodifiable(variables),
        _groups = List<ReportGroup>.unmodifiable(groups),
        _functions = functions,
        _contextFactory = contextFactory ?? RowEvalContext.new,
        _breaks = GroupBreaks(groups.length),
        _accumulators = <VariableAccumulator>[
          for (final ReportVariable v in variables)
            VariableAccumulator(v.calculation),
        ] {
    for (final ReportVariable v in variables) {
      _varExprs.add(_compile(v.expression, 'variable "${v.name}"'));
    }
    for (final ReportGroup g in groups) {
      final String label = groupLabels[g.name] ?? g.name;
      _groupExprs.add(_compile(g.expression, 'group "$label" key'));
    }
  }

  final List<ReportVariable> _variables;
  final List<ReportGroup> _groups;
  final JetFunctionRegistry _functions;
  final List<Expression?> _varExprs = <Expression?>[];
  final List<VariableAccumulator> _accumulators;
  final List<Expression?> _groupExprs = <Expression?>[];
  final List<String> _compileErrors = <String>[];

  /// One message per variable or group expression that failed to parse, in
  /// declaration order (variables, then groups).
  List<String> get compileErrors => List<String>.unmodifiable(_compileErrors);

  /// Parses [source], or records why it failed for [what] and returns null.
  Expression? _compile(String source, String what) {
    try {
      return Expression.parse(source);
    } on ExpressionException catch (e) {
      _compileErrors.add('$what failed to parse: ${e.message}');
      return null;
    }
  }

  final EvalContextFactory _contextFactory;

  final Map<String, JetValue> _values = <String, JetValue>{};
  final GroupBreaks _breaks;
  bool _started = false;
  Set<String> _brokenGroups = const <String>{};

  /// (Re)initializes all accumulators and clears group state.
  void start() {
    for (final VariableAccumulator a in _accumulators) {
      a.reset();
    }
    _values.clear();
    for (final ReportVariable v in _variables) {
      _values[v.name] = const JetNull();
    }
    _breaks.start();
    _started = false;
    _brokenGroups = const <String>{};
  }

  /// Processes one [row] (with optional [params]), updating all variable values.
  ///
  /// Must be called after [start] (and once per row, in order); calling it
  /// without a prior [start] yields undefined results.
  void advance(DataRow row,
      {Map<String, Object?> params = const <String, Object?>{}}) {
    EvalContext ctx() => _contextFactory(
          row: row,
          params: params,
          variables: _values,
          functions: _functions,
        );

    // 1. Evaluate this row's group keys.
    // An unparseable key is a constant, so its group never breaks.
    final List<JetValue> keys = <JetValue>[
      for (final Expression? e in _groupExprs)
        e == null ? const JetNull() : e.evaluate(ctx()),
    ];

    // 2. Every group from the outermost broken one inward breaks. The first
    // row opens them all and breaks none.
    final int opened = _breaks.advance(keys);
    _brokenGroups = <String>{
      if (_started)
        for (int i = opened; i < _groups.length; i++) _groups[i].name,
    };
    _started = true;

    // 3. Reset group-scoped variables whose group broke (before folding).
    if (_brokenGroups.isNotEmpty) {
      for (int k = 0; k < _variables.length; k++) {
        final ReportVariable v = _variables[k];
        if (v.resetScope == VariableResetScope.group &&
            v.resetGroup != null &&
            _brokenGroups.contains(v.resetGroup)) {
          _accumulators[k].reset();
          _values[v.name] = _accumulators[k].value;
        }
      }
    }

    // 4. Fold each variable in declaration order; $V{} sees updated _values.
    // An unparseable variable is an error outright: folding its error would
    // let a SUM skip every row and print a plausible 0.
    for (int k = 0; k < _variables.length; k++) {
      final Expression? e = _varExprs[k];
      if (e == null) {
        _values[_variables[k].name] = JetError(
            'variable "${_variables[k].name}" has an unparseable expression');
        continue;
      }
      _accumulators[k].fold(e.evaluate(ctx()));
      _values[_variables[k].name] = _accumulators[k].value;
    }
  }

  /// The current value of [variableName] (or [JetNull] if undeclared).
  JetValue valueOf(String variableName) =>
      _values[variableName] ?? const JetNull();

  /// All current variable values (for building an element-evaluation context).
  Map<String, JetValue> get values =>
      Map<String, JetValue>.unmodifiable(_values);

  /// The group names that broke on the most recent [advance] (empty on the
  /// first row). Drives group footers/headers in the layout stage (008).
  /// Returned as an unmodifiable view (the internal set is replaced each
  /// [advance]), mirroring [values]' defensive copy.
  Set<String> get brokenGroups => Set<String>.unmodifiable(_brokenGroups);

  /// The group whose key, on the most recent [advance], took a value it
  /// already had earlier within the same instance of its parent group (or
  /// within the whole run, for the outermost group), or null. That happens
  /// only when the source is not ordered by the key, and it prints the group
  /// a second time. At most one group per row: see [reappearedKey].
  String? get reappearedGroup => switch (_breaks.repeatedLevel) {
        null => null,
        final int level => _groups[level].name,
      };

  /// The key value [reappearedGroup] took again, or null.
  JetValue? get reappearedKey => _breaks.repeatedKey;

  /// The lifetime total of wrong-type inputs dropped across all of this
  /// calculator's aggregates (spec E2). Monotonic — group-break resets do not
  /// lower it — so the fill stage can read it as a per-row delta.
  int get aggregateSkips {
    int n = 0;
    for (final VariableAccumulator a in _accumulators) {
      n += a.skippedNonNumeric;
    }
    return n;
  }

  /// The lifetime total of inputs dropped because they evaluated to an error,
  /// across all of this calculator's aggregates. Monotonic, like
  /// [aggregateSkips].
  int get aggregateErrorSkips {
    int n = 0;
    for (final VariableAccumulator a in _accumulators) {
      n += a.skippedErrors;
    }
    return n;
  }
}
