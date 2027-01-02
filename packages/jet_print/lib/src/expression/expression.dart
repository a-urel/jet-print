/// A compiled, reusable expression.
library;

import 'aggregate/aggregate_functions.dart';
import 'ast.dart';
import 'eval_context.dart';
import 'evaluator.dart' as evaluator;
import 'lexer.dart';
import 'parser.dart';
import 'value.dart';

/// A parsed expression that can be evaluated repeatedly against different
/// [EvalContext]s (e.g. once per row during Fill).
///
/// Parsing is eager and throws an `ExpressionException` on malformed input;
/// evaluation never throws — a failed operation yields a [JetError] value.
class Expression {
  const Expression._(this._root);

  final Expr _root;

  /// Compiles [source] into an [Expression].
  ///
  /// Throws an `ExpressionException` if [source] is not a valid expression.
  factory Expression.parse(String source) =>
      Expression._(Parser(tokenize(source)).parseExpression());

  /// Wraps an already-parsed AST node — e.g. an aggregate's argument taken from
  /// [topLevelAggregate] — so it evaluates without re-deriving its source text
  /// (internal seam, like [root]).
  const Expression.ofRoot(Expr root) : _root = root;

  /// The parsed AST root (internal seam — used by the aggregate synthesizer and
  /// the value-template compiler to inspect/rewrite expressions).
  Expr get root => _root;

  /// Evaluates this expression against [context], returning a [JetValue]
  /// (possibly a [JetError]).
  JetValue evaluate(EvalContext context) => evaluator.evaluate(_root, context);

  /// The references this expression makes, grouped by kind (`$F{}` fields,
  /// `$P{}` params, `$V{}` variables). Walks the whole AST — every branch,
  /// operand, and argument — so it is complete and independent of runtime
  /// short-circuiting (unlike evaluation). Text inside a string literal is not a
  /// reference. Used by Layout to validate page-scoped chrome expressions (008c).
  ({Set<String> fields, Set<String> params, Set<String> variables})
      get references {
    final Set<String> fields = <String>{};
    final Set<String> params = <String>{};
    final Set<String> variables = <String>{};
    void walk(Expr node) {
      switch (node) {
        case LiteralExpr():
          break;
        case FieldRefExpr(name: final String n):
          fields.add(n);
        case ParamRefExpr(name: final String n):
          params.add(n);
        case VariableRefExpr(name: final String n):
          variables.add(n);
        case UnaryExpr(operand: final Expr o):
          walk(o);
        case BinaryExpr(left: final Expr l, right: final Expr r):
          walk(l);
          walk(r);
        case ConditionalExpr(
            condition: final Expr c,
            thenBranch: final Expr t,
            elseBranch: final Expr e
          ):
          walk(c);
          walk(t);
          walk(e);
        case CallExpr(arguments: final List<Expr> args):
          for (final Expr a in args) {
            walk(a);
          }
      }
    }

    walk(_root);
    return (fields: fields, params: params, variables: variables);
  }

  /// The names this expression calls, in source order without repeats — every
  /// call, at any depth, including inline aggregates. Used to find a call no
  /// function answers before the report is rendered.
  Set<String> get calledFunctions {
    final Set<String> names = <String>{};
    void walk(Expr node) {
      switch (node) {
        case LiteralExpr():
        case FieldRefExpr():
        case ParamRefExpr():
        case VariableRefExpr():
          break;
        case UnaryExpr(operand: final Expr o):
          walk(o);
        case BinaryExpr(left: final Expr l, right: final Expr r):
          walk(l);
          walk(r);
        case ConditionalExpr(
            condition: final Expr c,
            thenBranch: final Expr t,
            elseBranch: final Expr e
          ):
          walk(c);
          walk(t);
          walk(e);
        case CallExpr(name: final String n, arguments: final List<Expr> args):
          names.add(n);
          args.forEach(walk);
      }
    }

    walk(_root);
    return names;
  }

  /// The `$F{}` field names that appear as the operand of an aggregate call
  /// (`SUM`/`AVG`/`COUNT`/`MIN`/`MAX`) anywhere in this expression — including
  /// aggregate sub-terms of a compound expression (`SUM($F{x}) + 1`). A field
  /// referenced only outside an aggregate is NOT reported. Used by the designer
  /// to accept a descendant leaf as a valid aggregate operand while still
  /// flagging the same leaf when referenced bare.
  Set<String> get aggregateOperandFields {
    final Set<String> operands = <String>{};
    void collectFields(Expr node) {
      switch (node) {
        case FieldRefExpr(name: final String n):
          operands.add(n);
        case UnaryExpr(operand: final Expr o):
          collectFields(o);
        case BinaryExpr(left: final Expr l, right: final Expr r):
          collectFields(l);
          collectFields(r);
        case ConditionalExpr(
            condition: final Expr c,
            thenBranch: final Expr t,
            elseBranch: final Expr e
          ):
          collectFields(c);
          collectFields(t);
          collectFields(e);
        case CallExpr(arguments: final List<Expr> args):
          for (final Expr a in args) {
            collectFields(a);
          }
        case LiteralExpr():
        case ParamRefExpr():
        case VariableRefExpr():
          break;
      }
    }

    void walk(Expr node) {
      if (node is CallExpr && aggregateCalculationFor(node.name) != null) {
        for (final Expr a in node.arguments) {
          collectFields(a);
        }
        return; // operands of this aggregate collected; don't double-walk them
      }
      switch (node) {
        case UnaryExpr(operand: final Expr o):
          walk(o);
        case BinaryExpr(left: final Expr l, right: final Expr r):
          walk(l);
          walk(r);
        case ConditionalExpr(
            condition: final Expr c,
            thenBranch: final Expr t,
            elseBranch: final Expr e
          ):
          walk(c);
          walk(t);
          walk(e);
        case CallExpr(arguments: final List<Expr> args):
          for (final Expr a in args) {
            walk(a);
          }
        case LiteralExpr():
        case FieldRefExpr():
        case ParamRefExpr():
        case VariableRefExpr():
          break;
      }
    }

    walk(_root);
    return operands;
  }
}
