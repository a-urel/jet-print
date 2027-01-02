/// Inline-aggregate expansion (Phase A): a pure transform that turns
/// inline aggregate calls (`SUM($F{customerTotal})`) authored in a value field
/// into hidden, band-scoped [ReportVariable]s plus `$V{}` references, so the fill
/// pass computes them through the unchanged variable/accumulator pipeline.
///
/// Scope is inferred from the band: the **summary** band → report scope; a root
/// **group header or footer** → that group. Only these master-scope bands are
/// expanded here; the bands of a nested list are `nested_footer.dart`'s.
/// Aggregates in any other band are left in place and flagged by validation.
///
/// Nested-field guard (Phase A): an aggregate over a field that lives in a
/// nested collection (not the master row) is still expanded here, but the
/// synthesized variable's `$F{...}` resolves to nothing on a master row, so the
/// fill pass emits an unresolved-field diagnostic and the value falls back —
/// never a silently-wrong number.
///
/// Synthesized variables are named `__agg<n>`; a user-declared variable with
/// that name would be shadowed, so the `__agg` prefix is reserved.
library;

import '../../data/aggregate_path.dart';
import '../../data/field_def.dart';
import '../../domain/band.dart';
import '../../domain/bool_property.dart';
import '../../domain/column_bands.dart';
import '../../domain/elements/text_element.dart';
import '../../domain/group_level.dart';
import '../../domain/report_definition.dart';
import '../../domain/report_element.dart';
import '../../domain/report_variable.dart';
import '../expression.dart';
import '../expression_exception.dart';
import 'aggregate_functions.dart';

/// Returns [def] with every inline aggregate in a summary band or root group
/// header or footer expanded to a synthesized variable + `$V{}` reference. Returns [def]
/// unchanged (identical value) when there are none.
ReportDefinition expandAggregates(ReportDefinition def) {
  final List<ReportVariable> synth = <ReportVariable>[];
  final Map<String, String> nameByKey = <String, String>{};

  String? rewriteExpression(
      String? expr, VariableResetScope scope, String? resetGroup) {
    if (expr == null) return null;
    // Leave a malformed value untouched (parity: unparseable expressions are
    // never rewritten). A parseable expression guarantees balanced parens for
    // the scanner below.
    try {
      Expression.parse(expr);
    } on ExpressionException {
      return null;
    }
    bool found = false;
    final String rewritten =
        _expandInlineAggregates(expr, (JetCalculation calc, String inner) {
      found = true;
      final String key = '${scope.name}\x00${resetGroup ?? ''}\x00'
          '${calc.name}\x00$inner';
      return nameByKey.putIfAbsent(key, () {
        final String n = '__agg${nameByKey.length}';
        synth.add(ReportVariable(
          name: n,
          expression: inner,
          calculation: calc,
          resetScope: scope,
          resetGroup: resetGroup,
        ));
        return n;
      });
    });
    // null (not the unchanged string) preserves the band's structural identity
    // when nothing was lifted.
    return found ? rewritten : null;
  }

  Band? rewriteBand(Band? band, VariableResetScope scope, String? resetGroup) {
    if (band == null) return null;
    bool changed = false;
    final List<ReportElement> els = <ReportElement>[];
    for (final ReportElement e in band.elements) {
      if (e is TextElement) {
        final String? next = rewriteExpression(e.expression, scope, resetGroup);
        if (next != null) {
          changed = true;
          els.add(e.copyWith(expression: () => next));
          continue;
        }
      }
      els.add(e);
    }
    return changed ? band.copyWith(elements: els) : band;
  }

  final Band? summary =
      rewriteBand(def.body.summary, VariableResetScope.report, null);

  // This list is discarded when synth.isEmpty (the early `return def` fires
  // first), so building it here does not defeat the no-op identity guarantee.
  final List<GroupLevel> groups = <GroupLevel>[
    for (final GroupLevel g in def.body.root.groups)
      _rewriteGroup(g, rewriteBand),
  ];

  if (synth.isEmpty) return def;

  return def.copyWith(
    variables: <ReportVariable>[...def.variables, ...synth],
    body: def.body.copyWith(
      summary: () => summary,
      root: def.body.root.copyWith(groups: groups),
    ),
  );
}

/// [band] with every inline aggregate in its texts rewritten to a `$V{name}`
/// reference, each name obtained from [register] as in
/// [_expandInlineAggregates]. An unparseable text is left as it is, and so is
/// the band, identically, when nothing was lifted.
Band liftBandAggregates(
  Band band,
  String? Function(JetCalculation calc, String inner) register,
) {
  bool changed = false;
  final List<ReportElement> els = <ReportElement>[];
  for (final ReportElement e in band.elements) {
    if (e is TextElement && e.expression != null) {
      final String expr = e.expression!;
      try {
        Expression.parse(expr);
      } on ExpressionException {
        els.add(e);
        continue;
      }
      final String next = _expandInlineAggregates(expr, register);
      if (next != expr) {
        changed = true;
        els.add(e.copyWith(expression: () => next));
        continue;
      }
    }
    els.add(e);
  }
  return changed ? band.copyWith(elements: els) : band;
}

/// Rewrites every inline aggregate call found anywhere in [expr] to a `$V{name}`
/// reference, obtaining each name from [register] (which also synthesizes the
/// backing variable). Quoted string literals are copied verbatim so an aggregate
/// name inside a string is never matched; non-aggregate identifiers and all
/// other syntax pass through unchanged. Because only the aggregate call itself is
/// replaced, an aggregate inside a larger expression (`SUM($F{t}) + 500`) or
/// nested in a scalar call (`ROUND(SUM($F{x}), 2)`) lifts the aggregate while
/// keeping the surrounding arithmetic/call intact (amendment #2).
///
/// When [register] returns `null` for a call, that call is left in place
/// verbatim (allows callers to selectively skip aggregates they don't own).
String _expandInlineAggregates(
  String expr,
  String? Function(JetCalculation calc, String inner) register,
) =>
    _rewriteCalls(expr, (String ident, String inner, String verbatim) {
      final JetCalculation? calc = aggregateCalculationFor(ident);
      // Confirm a single-argument aggregate (arity enforced by
      // topLevelAggregate) before lifting; otherwise pass it through.
      if (calc == null || !_isSingleArgAggregate(ident, inner)) return null;
      final String? name = register(calc, inner);
      // name == null → leave this aggregate call exactly as written.
      return name == null ? verbatim : '\$V{$name}';
    });

/// Offers every call `ident(inner)` in [expr] to [replace], left to right, and
/// writes what it returns in the call's place. On null the name is kept and the
/// scan goes on inside the parentheses, so a nested call is offered too.
String _rewriteCalls(
  String expr,
  String? Function(String ident, String inner, String verbatim) replace,
) {
  final StringBuffer out = StringBuffer();
  int i = 0;
  while (i < expr.length) {
    final String c = expr[i];
    if (c == '"' || c == "'") {
      i = _copyStringLiteral(expr, i, out);
    } else if (_referenceEnd(expr, i) case final int end?) {
      out.write(expr.substring(i, end));
      i = end;
    } else if (_isIdentStart(c)) {
      final int identEnd = _identEnd(expr, i);
      final String ident = expr.substring(i, identEnd);
      // The parser allows whitespace before a call's `(`, so this must too:
      // validation treats `SUM ($F{x})` as an aggregate.
      int open = identEnd;
      while (open < expr.length && expr[open].trim().isEmpty) {
        open++;
      }
      if (open < expr.length && expr[open] == '(') {
        final int close = _matchParen(expr, open);
        final String? next = replace(ident, expr.substring(open + 1, close),
            expr.substring(i, close + 1));
        if (next != null) {
          out.write(next);
          i = close + 1;
          continue;
        }
      }
      out.write(ident);
      i = identEnd;
    } else {
      out.write(c);
      i++;
    }
  }
  return out.toString();
}

bool _isSingleArgAggregate(String name, String inner) {
  try {
    return topLevelAggregate(Expression.parse('$name($inner)').root) != null;
  } on ExpressionException {
    return false;
  }
}

/// Copies the string literal starting at the quote [open] into [out] (honoring
/// `\`-escapes) and returns the index just past the closing quote.
int _copyStringLiteral(String s, int open, StringBuffer out) {
  final String q = s[open];
  out.write(q);
  int i = open + 1;
  while (i < s.length && s[i] != q) {
    if (s[i] == r'\' && i + 1 < s.length) {
      out.write(s[i]);
      i++;
    }
    out.write(s[i]);
    i++;
  }
  if (i < s.length) {
    out.write(s[i]); // closing quote
    i++;
  }
  return i;
}

/// Index of the `)` matching the `(` at [open], skipping nested parens and
/// quoted strings. The expression is validated as parseable upstream, so a match
/// is guaranteed.
int _matchParen(String s, int open) {
  int depth = 0;
  int i = open;
  while (i < s.length) {
    final String c = s[i];
    if (c == '"' || c == "'") {
      final String q = c;
      i++;
      while (i < s.length && s[i] != q) {
        if (s[i] == r'\') i++;
        i++;
      }
      if (i < s.length) i++;
    } else if (_referenceEnd(s, i) case final int end?) {
      i = end;
    } else if (c == '(') {
      depth++;
      i++;
    } else if (c == ')') {
      depth--;
      if (depth == 0) return i;
      i++;
    } else {
      i++;
    }
  }
  return s.length - 1; // unreachable for a parseable expression
}

/// The index past the reference (`$F{…}`, `$P{…}`, `$V{…}`) that starts at
/// [start], or null when none does. Its name is free text: an apostrophe or a
/// parenthesis in it is no quote and no call.
int? _referenceEnd(String s, int start) {
  if (s[start] != r'$' || start + 2 >= s.length || s[start + 2] != '{') {
    return null;
  }
  final int close = s.indexOf('}', start);
  return close < 0 ? null : close + 1;
}

int _identEnd(String s, int start) {
  int i = start;
  while (i < s.length && _isIdentPart(s[i])) {
    i++;
  }
  return i;
}

bool _isIdentStart(String c) {
  final int u = c.codeUnitAt(0);
  return (u >= 0x41 && u <= 0x5A) || (u >= 0x61 && u <= 0x7A) || c == '_';
}

bool _isIdentPart(String c) {
  final int u = c.codeUnitAt(0);
  return _isIdentStart(c) || (u >= 0x30 && u <= 0x39);
}

/// Maps a group's header and footer through [rewriteBand] (group scope,
/// `resetGroup == g.id`, the key the fill pass matches; #100), preserving the
/// group's identity when nothing changed. Shared by the inline-aggregate and
/// descendant-lift passes, so the same text means the same total in both bands.
GroupLevel _rewriteGroup(
  GroupLevel g,
  Band? Function(Band?, VariableResetScope, String?) rewriteBand,
) {
  final Band? footer = rewriteBand(g.footer, VariableResetScope.group, g.id);
  final Band? header = rewriteBand(g.header, VariableResetScope.group, g.id);
  return identical(footer, g.footer) && identical(header, g.header)
      ? g
      : g.copyWith(header: () => header, footer: () => footer);
}

/// One descendant inline aggregate lifted out of a summary band or root group
/// header or footer: its synth variable [name] (`__dagg<n>`) the element now references,
/// the [calculation], the parsed operand [argument] evaluated per descendant
/// leaf, the collection-field [path] to descend (empty when [ambiguous]), the
/// reset [resetScope]/[resetGroup], and whether the operand was [ambiguous]
/// (the filler then renders the unresolved fallback rather than folding).
class DescendantAggregate {
  /// Creates a descendant-aggregate spec.
  const DescendantAggregate({
    required this.name,
    required this.calculation,
    required this.argument,
    required this.path,
    required this.resetScope,
    required this.resetGroup,
    required this.ambiguous,
  });

  /// The synth variable name (`__dagg<n>`) the rewritten element references.
  final String name;

  /// The fold strategy (SUM / AVG / COUNT / MIN / MAX).
  final JetCalculation calculation;

  /// The operand expression evaluated per descendant leaf row before folding.
  final Expression argument;

  /// The collection-field names to descend from the band's scope, outermost
  /// first; empty when [ambiguous].
  final List<String> path;

  /// `report` for the summary band, `group` for a root group's bands.
  final VariableResetScope resetScope;

  /// The owning root group's id for a group's band, else null.
  final String? resetGroup;

  /// True when the operand resolved to ≥2 descend paths; the filler renders the
  /// unresolved fallback for this aggregate, never a guessed total.
  final bool ambiguous;
}

/// The result of lifting descendant aggregates: the [definition] with their
/// elements rewritten to `$V{__dagg<n>}`, and the [aggregates] the filler folds.
class DescendantLift {
  /// Creates a descendant-lift result.
  const DescendantLift(this.definition, this.aggregates);

  /// The definition with descendant-aggregate elements rewritten.
  final ReportDefinition definition;

  /// The descendant aggregates to compute in the filler.
  final List<DescendantAggregate> aggregates;
}

/// Lifts every descendant-operand inline aggregate in [def]'s summary band and
/// root group headers and footers (resolved against the master-scope [rootFields]) to a
/// `$V{__dagg<n>}` reference, returning the rewritten definition and the fold
/// specs. Same-scope / not-found operands are left in place for
/// [expandAggregates] and published-total resolution; ambiguous operands are
/// lifted but flagged (the filler renders the fallback). Pure.
DescendantLift liftDescendantAggregates(
    ReportDefinition def, List<FieldDef> rootFields) {
  final List<DescendantAggregate> specs = <DescendantAggregate>[];
  // One fold per distinct aggregate, so a total shown in a group's header and
  // footer is computed, and its skipped values reported, once.
  final Map<String, String> nameByKey = <String, String>{};

  String? Function(JetCalculation, String) registrar(
      VariableResetScope scope, String? group) {
    return (JetCalculation calc, String inner) {
      final Expression parsed;
      try {
        parsed = Expression.parse(inner);
      } on ExpressionException {
        return null;
      }
      final AggregatePath resolved =
          resolveAggregateOperands(rootFields, parsed.references.fields);
      if (resolved is DescendPath || resolved is Ambiguous) {
        final String key = '${scope.name}\x00${group ?? ''}\x00'
            '${calc.name}\x00$inner';
        return nameByKey.putIfAbsent(key, () {
          final String name = '__dagg${specs.length}';
          specs.add(DescendantAggregate(
            name: name,
            calculation: calc,
            argument: parsed,
            path: resolved is DescendPath ? resolved.path : const <String>[],
            resetScope: scope,
            resetGroup: group,
            ambiguous: resolved is Ambiguous,
          ));
          return name;
        });
      }
      return null; // SameScope / NotFound → leave in place.
    };
  }

  Band? rewriteBand(Band? band, VariableResetScope scope, String? group) =>
      band == null ? null : liftBandAggregates(band, registrar(scope, group));

  final Band? summary =
      rewriteBand(def.body.summary, VariableResetScope.report, null);
  final List<GroupLevel> groups = <GroupLevel>[
    for (final GroupLevel g in def.body.root.groups)
      _rewriteGroup(g, rewriteBand),
  ];

  if (specs.isEmpty) return DescendantLift(def, const <DescendantAggregate>[]);
  return DescendantLift(
    def.copyWith(
      body: def.body.copyWith(
        summary: () => summary,
        root: def.body.root.copyWith(groups: groups),
      ),
    ),
    specs,
  );
}

/// One inline aggregate lifted out of the page furniture (decision 0011): the
/// [calculation], the parsed [argument] evaluated per row, the collection-field
/// [path] to descend to those rows, and whether the operand was [ambiguous].
///
/// One aggregate has three values on every page, one per [PageTotalSpan]; the
/// rewritten expression reads the one it asked for by [nameFor].
class PageAggregate {
  /// Creates a page-aggregate spec.
  const PageAggregate({
    required this.index,
    required this.calculation,
    required this.argument,
    required this.path,
    required this.ambiguous,
  });

  /// Its position in [PageAggregateLift.aggregates], which makes its names
  /// unique.
  final int index;

  /// The fold strategy (SUM / AVG / COUNT / MIN / MAX).
  final JetCalculation calculation;

  /// The operand expression evaluated per row before folding.
  final Expression argument;

  /// The collection-field names to descend from a main row, outermost first;
  /// empty when the operand is read from the main row itself.
  final List<String> path;

  /// True when the operand names a field of two different collections.
  final bool ambiguous;

  /// The variable an expression reads this aggregate's [span] value by.
  static String nameFor(int index, PageTotalSpan span) =>
      '__p${span.name}$index';
}

/// The page [furniture] with every aggregate rewritten to a `$V{}` reference,
/// and the [aggregates] behind them.
class PageAggregateLift {
  /// Creates a page-aggregate lift result.
  const PageAggregateLift(this.furniture, this.aggregates);

  /// The furniture whose bands read the lifted names.
  final PageFurniture furniture;

  /// The aggregates to fold, in order of first appearance.
  final List<PageAggregate> aggregates;
}

/// Lifts every inline aggregate in [def]'s page furniture, bare or wrapped in
/// `CARRIED` / `BROUGHT`, in texts and in visibility conditions. Operands
/// resolve against the main rows' [rootFields] as in the summary band.
///
/// A `MIN` or `MAX` whose operand reads no field stays the scalar function it
/// is, so `ROUND(MAX($P{a}), 0)` keeps its result. Pure.
PageAggregateLift liftPageAggregates(
    ReportDefinition def, List<FieldDef> rootFields) {
  final List<PageAggregate> specs = <PageAggregate>[];
  final Map<String, int> indexByKey = <String, int>{};

  /// The reference for the aggregate call [source], or null when it is none.
  String? lift(String source, PageTotalSpan span) {
    final AggregateCall? call;
    try {
      call = topLevelAggregate(Expression.parse(source).root);
    } on ExpressionException {
      return null;
    }
    if (call == null) return null;
    final Expression argument = Expression.ofRoot(call.argument);
    final Set<String> refs = argument.references.fields;
    final bool scalarToo = call.calculation == JetCalculation.min ||
        call.calculation == JetCalculation.max;
    if (refs.isEmpty && scalarToo && span == PageTotalSpan.page) return null;
    final int index = indexByKey.putIfAbsent(source.trim(), () {
      final AggregatePath resolved = resolveAggregateOperands(rootFields, refs);
      specs.add(PageAggregate(
        index: specs.length,
        calculation: call!.calculation,
        argument: argument,
        path: resolved is DescendPath ? resolved.path : const <String>[],
        ambiguous: resolved is Ambiguous,
      ));
      return specs.length - 1;
    });
    return '\$V{${PageAggregate.nameFor(index, span)}}';
  }

  String? rewrite(String? expr) {
    if (expr == null) return null;
    try {
      Expression.parse(expr);
    } on ExpressionException {
      return expr; // reported where the page is laid out
    }
    return _rewriteCalls(expr, (String ident, String inner, String verbatim) {
      final PageTotalSpan? span = pageTotalWrappers[ident.toUpperCase()];
      return span == null
          ? lift(verbatim, PageTotalSpan.page)
          : lift(inner, span);
    });
  }

  BoolProperty rewriteVisible(BoolProperty visible) {
    final String? next = rewrite(visible.expression);
    return next == visible.expression
        ? visible
        : visible.copyWith(expression: () => next);
  }

  ReportElement rewriteElement(ReportElement e) {
    final BoolProperty visible = rewriteVisible(e.visible);
    final ReportElement next =
        identical(visible, e.visible) ? e : e.withVisible(visible);
    return next is TextElement && next.expression != null
        ? next.copyWith(expression: () => rewrite(next.expression))
        : next;
  }

  Band? rewriteBand(Band? band) => band?.copyWith(
        visible: rewriteVisible(band.visible),
        elements: <ReportElement>[
          for (final ReportElement e in band.elements) rewriteElement(e),
        ],
      );

  // Under one of several columns a page's total would pass for the column's, so
  // there an aggregate stays unresolved (decision 0014).
  final bool inColumns = multiColumnLayout(def) != null;
  final PageFurniture f = def.furniture;
  final Band? pageHeader = rewriteBand(f.pageHeader);
  final Band? pageFooter = rewriteBand(f.pageFooter);
  final Band? columnHeader =
      inColumns ? f.columnHeader : rewriteBand(f.columnHeader);
  final Band? columnFooter =
      inColumns ? f.columnFooter : rewriteBand(f.columnFooter);
  final Band? background = rewriteBand(f.background);
  if (specs.isEmpty) {
    return PageAggregateLift(f, const <PageAggregate>[]);
  }
  return PageAggregateLift(
    f.copyWith(
      pageHeader: () => pageHeader,
      pageFooter: () => pageFooter,
      columnHeader: () => columnHeader,
      columnFooter: () => columnFooter,
      background: () => background,
    ),
    specs,
  );
}
