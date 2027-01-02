/// Author-time validation of a [ReportDefinition]'s semantic invariants.
///
/// Structural invariants are unrepresentable by construction (the typed tree);
/// the **semantic** ones are returned here as non-throwing [Diagnostic]s so the
/// designer can surface them at author time and hold transient invalid states
/// (e.g. a duplicate name mid-rename) without exceptions. Pure domain layer:
/// imports only the domain tree, the expression engine, and the (domain)
/// [Diagnostic] type — never rendering/designer/Flutter UI.
library;

import '../data/aggregate_path.dart';
import '../data/binding_scope.dart';
import '../data/data_schema.dart';
import '../data/field_def.dart';
import '../expression/aggregate/aggregate_functions.dart';
import '../expression/ast.dart';
import '../expression/expression.dart';
import '../expression/expression_exception.dart';
import '../expression/host_functions.dart';
import 'band.dart';
import 'band_list.dart';
import 'column_bands.dart';
import 'column_layout.dart';
import 'crosstab/crosstab.dart';
import 'crosstab/crosstab_group.dart';
import 'crosstab/crosstab_measure.dart';
import 'detail_scope.dart';
import 'diagnostic.dart';
import 'elements/chart_element.dart';
import 'elements/image_element.dart';
import 'elements/image_source.dart';
import 'elements/text_element.dart';
import 'group_level.dart';
import 'report_band.dart' show BandType;
import 'report_definition.dart';
import 'report_element.dart';
import 'report_parameter.dart';
import 'report_variable.dart';
import 'scope_total.dart';
import 'watermark_expression.dart';

/// Validates [def]'s semantic invariants (I1–I11), returning a [Diagnostic]
/// for each violation in document order. Returns an empty list for a valid
/// definition. **Never throws.**
///
/// * I1 unique ids (a group's id among them; its name may repeat — I2 is
///   retired, #100) · I3 parseable group keys ·
///   I4 record-blind furniture/title/summary/noData (no `$F{}`; in the
///   summary and page furniture a field inside an inline aggregate call is
///   folded, not bound, so only the fields outside every aggregate count) ·
///   I5 band `type` consistent with its slot · I6 root/nested `collectionField`
///   rule — reported as **errors/warnings**.
/// * I7 is retired (`docs/decisions/0015`): the shapes it named, groups and
///   several per-row bands in a nested scope, print.
/// * I8 inline aggregates (`SUM`/`AVG`/… top-level calls) appear only in the
///   summary band, a group's header or footer, a nested-scope footer (a
///   collection total), or the page furniture (a page total); anywhere else
///   is an error, because only those bands compute one. A scope `footer` is
///   slot-checked (`groupFooter`) and is forbidden on the root (which has no
///   collection).
/// * I9 report variables: each expression parses, names are unique and outside
///   the `__` namespace the aggregate synthesizer reserves, and a group-scoped
///   variable resets on a root group that exists, named by its id — reported as
///   **errors**.
/// * I10 an inline aggregate in the column header or footer of a label grid with
///   several columns is an **error**: it would be the page's total under one
///   column.
/// * I11 `CARRIED` and `BROUGHT` wrap one aggregate, in the page furniture;
///   anything else is an **error**.
///
/// When [schema] is provided, an additional operand check is applied to each
/// aggregate in a sink band: same-scope or unique-descend → no diagnostic;
/// `Ambiguous` → error; `NotFound` → error UNLESS the operand is a
/// published-total name (a `ScopeTotal`) — those are legitimately not
/// in the schema. When [schema] is null, behavior is unchanged (backward
/// compatible with all existing callers).
///
/// When [functions] is provided — the list the host passes to
/// `RenderOptions.functions`, or an empty one — a call to a name that is neither
/// built in nor in that list is an **error**, because it would print `!ERR`.
/// When it is null, function names are not checked: without the host's list an
/// unknown name cannot be told from a function the host has.
List<Diagnostic> validate(ReportDefinition def,
    {JetDataSchema? schema, Iterable<JetFunction>? functions}) {
  final List<Diagnostic> out = <Diagnostic>[];
  final Map<String, int> idCounts = <String, int>{};

  void claim(String id) => idCounts[id] = (idCounts[id] ?? 0) + 1;

  void recordBlind(Band band, {required bool aggregateSink}) {
    for (final ReportElement el in band.elements) {
      final Set<String> fields =
          _recordFieldRefs(el, aggregateSink: aggregateSink);
      if (fields.isNotEmpty) {
        out.add(Diagnostic(
          DiagnosticSeverity.warning,
          'record-blind band "${band.id}" element "${el.id}" references '
          'field(s) ${(fields.toList()..sort()).join(', ')}, which have no '
          'data row',
          elementId: el.id,
        ));
      }
    }
  }

  // Collect ALL published-total names from the scope tree once.
  // These names are legitimately not in the schema — they are injected at fill
  // time — so a NotFound result for them must not produce a diagnostic.
  final Set<String> publishedTotalNames = <String>{};
  if (schema != null) {
    void collectTotals(DetailScope s) {
      for (final ScopeNode node in s.children) {
        switch (node) {
          case BandNode():
            break; // a band publishes no totals
          case NestedScope(scope: final DetailScope inner):
            for (final ScopeTotal t in inner.totals) {
              publishedTotalNames.add(t.name);
            }
            collectTotals(inner);
          case CrosstabNode():
            break; // a crosstab publishes no totals
          case UnknownScopeNode():
            break; // an unknown node's contents are opaque; nothing to publish
        }
      }
    }

    collectTotals(def.body.root);
  }

  // Schema-aware I8 operand check for a single sink band.
  // [scopeFields] are the schema fields visible at the band's scope.
  // Runs only when [schema != null]. A sink lifts every inline aggregate,
  // nested or not, so each one's operand is resolved (api-friction entry 6).
  void checkOperands(Band? band, List<FieldDef> scopeFields) {
    if (band == null || schema == null) return;
    for (final ReportElement el in band.elements) {
      if (el is! TextElement || el.expression == null) continue;
      final List<AggregateCall> aggs;
      try {
        aggs = aggregatesIn(Expression.parse(el.expression!).root);
      } on ExpressionException {
        continue;
      }
      // Every field an operand reads is folded, so each one must resolve;
      // `SUM($F{x} * 2)` resolves `x` just as `SUM($F{x})` does. An aggregate
      // over several fields is evaluated on rows that have them all.
      final Set<String> operands = <String>{};
      for (final AggregateCall agg in aggs) {
        final Set<String> fields =
            Expression.ofRoot(agg.argument).references.fields;
        if (fields.length > 1) {
          final AggregatePath path =
              resolveAggregateOperands(scopeFields, fields);
          if (path is SameScope || path is DescendPath) continue;
          final bool eachExists = fields.every((String f) =>
              !publishedTotalNames.contains(f) &&
              resolveAggregatePath(scopeFields, f) is! NotFound);
          if (path is NotFound && eachExists) {
            out.add(Diagnostic(
              DiagnosticSeverity.error,
              'element "${el.id}" has an aggregate over fields of different '
              'rows (${fields.map((String f) => '"\$$f"').join(', ')}); all '
              'fields of its argument must belong to the same list',
              elementId: el.id,
            ));
            continue;
          }
        }
        operands.addAll(fields);
      }
      for (final String operand in operands) {
        final AggregatePath path = resolveAggregatePath(scopeFields, operand);
        switch (path) {
          case SameScope():
          case DescendPath():
            break; // valid
          case Ambiguous():
            out.add(Diagnostic(
              DiagnosticSeverity.error,
              'element "${el.id}" aggregate operand "\$$operand" is ambiguous — '
              'the same field name appears in multiple descendant collections; '
              'use a published total to make the intent explicit',
              elementId: el.id,
            ));
          case NotFound():
            // Published-total names are injected at fill time, not in the
            // schema.
            if (publishedTotalNames.contains(operand)) break;
            out.add(Diagnostic(
              DiagnosticSeverity.error,
              'element "${el.id}" aggregate operand "\$$operand" was not found '
              'in the schema',
              elementId: el.id,
            ));
        }
      }
    }
  }

  // Flag an aggregate authored in a band that computes none (I8): it would
  // silently error at fill.
  void aggregateBand(Band? band, {required bool supported}) {
    if (band == null || supported) return;
    for (final ReportElement el in band.elements) {
      if (el is! TextElement || el.expression == null) continue;
      AggregateCall? agg;
      try {
        agg = topLevelAggregate(Expression.parse(el.expression!).root);
      } on ExpressionException {
        continue;
      }
      if (agg == null) continue;
      out.add(Diagnostic(
        DiagnosticSeverity.error,
        'element "${el.id}" uses an aggregate '
        '(${aggregateNameFor(agg.calculation)!}) in band "${band.id}", which is '
        'not a summary, a group header or footer, or a page header or footer; aggregates '
        'are only computed there',
        elementId: el.id,
      ));
    }
  }

  void slotBand(Band? band, BandType expected,
      {bool isRecordBlind = false, bool aggregateSink = false}) {
    if (band == null) return;
    claim(band.id);
    if (band.type != expected) {
      out.add(Diagnostic(
        DiagnosticSeverity.error,
        'band "${band.id}" in the ${expected.name} slot has type '
        '${band.type.name} (expected ${expected.name})',
        elementId: band.id,
      ));
    }
    if (isRecordBlind) recordBlind(band, aggregateSink: aggregateSink);
  }

  // [chain] is the list of DetailScopes from root down to (but NOT including)
  // the current scope, used to descend schema fields for nested-scope footers.
  void walkScope(DetailScope scope,
      {required bool isRoot, required List<DetailScope> chain}) {
    claim(scope.id);

    // I6 — collectionField rule.
    if (isRoot && scope.collectionField != null) {
      out.add(Diagnostic(DiagnosticSeverity.error,
          'root scope "${scope.id}" must not carry a collectionField'));
    } else if (!isRoot && scope.collectionField == null) {
      out.add(Diagnostic(DiagnosticSeverity.error,
          'nested scope "${scope.id}" is missing its collectionField'));
    }

    // Spec 029 — a nested scope may carry a footer (a collection total). The root
    // scope must not (it has no collection). The footer is slot-checked and is an
    // aggregate sink; no record-blind check — it renders against the parent collection row.
    if (isRoot) {
      if (scope.footer != null) {
        out.add(Diagnostic(DiagnosticSeverity.error,
            'root scope "${scope.id}" must not carry a footer'));
      }
    } else {
      slotBand(scope.footer, BandType.groupFooter);
      aggregateBand(scope.footer, supported: true);
      // Schema-aware operand check for the nested-scope footer.
      // The footer band aggregates fold over the scope's OWN rows, so resolve
      // against the fields descended to this scope (chain includes this scope).
      if (schema != null) {
        final List<FieldDef> scopeFields =
            fieldsInScopeForChain(schema, <DetailScope>[...chain, scope]);
        checkOperands(scope.footer, scopeFields);
      }
    }

    // Spec 030 — a nested scope may publish named roll-up totals onto its parent
    // row. The root has no parent row, so it must not. Each expression must be a
    // top-level aggregate (a published total is by definition a roll-up); names
    // are unique within the scope. (A name shadowing a real data field is a
    // FILL-time diagnostic — the schema is unknown here.)
    if (isRoot && scope.totals.isNotEmpty) {
      out.add(Diagnostic(DiagnosticSeverity.error,
          'root scope "${scope.id}" must not publish totals'));
    }
    if (!isRoot) {
      final Set<String> seenTotals = <String>{};
      for (final ScopeTotal t in scope.totals) {
        if (!seenTotals.add(t.name)) {
          out.add(Diagnostic(
              DiagnosticSeverity.error,
              'duplicate published-total name "${t.name}" in scope '
              '"${scope.id}"'));
        }
        AggregateCall? agg;
        try {
          agg = topLevelAggregate(Expression.parse(t.expression).root);
        } on ExpressionException catch (e) {
          out.add(Diagnostic(DiagnosticSeverity.error,
              'published total "${t.name}" failed to parse: ${e.message}'));
          continue;
        }
        if (agg == null) {
          out.add(Diagnostic(
              DiagnosticSeverity.error,
              'published total "${t.name}" is not a top-level aggregate '
              '(SUM/AVG/COUNT/MIN/MAX)'));
        }
      }
    }

    // I3 — group keys parse. A group is keyed by its id, claimed above like
    // every other id; its name is a display label and may repeat (#100).
    for (final GroupLevel g in scope.groups) {
      claim(g.id);
      try {
        Expression.parse(g.key);
      } on ExpressionException catch (e) {
        out.add(Diagnostic(DiagnosticSeverity.error,
            'group "${g.id}" key failed to parse: ${e.message}'));
      }
      slotBand(g.header, BandType.groupHeader);
      slotBand(g.footer, BandType.groupFooter);
      // Both bands are aggregate sinks at every level (decisions 0012, 0015)
      // and total the rows of their own scope.
      if (schema != null) {
        final List<FieldDef> scopeFields =
            fieldsInScopeForChain(schema, <DetailScope>[...chain, scope]);
        checkOperands(g.header, scopeFields);
        checkOperands(g.footer, scopeFields);
      }
    }

    // Children: I5 per-row band type, recurse scopes.
    for (final ScopeNode node in scope.children) {
      switch (node) {
        case BandNode(band: final Band b):
          slotBand(b, BandType.detail);
          aggregateBand(b, supported: false);
        case NestedScope(scope: final DetailScope s):
          walkScope(s, isRoot: false, chain: <DetailScope>[...chain, scope]);
        case CrosstabNode(crosstab: final Crosstab ct):
          claim(ct.id);
          _validateCrosstab(
            ct,
            def,
            out,
            inRootScope: isRoot,
            scopeFields: schema == null
                ? null
                : fieldsInScopeForChain(schema, <DetailScope>[...chain, scope]),
          );
        case UnknownScopeNode(:final String? kind):
          out.add(Diagnostic(
              DiagnosticSeverity.info,
              'unknown scope node of kind '
              '${kind == null ? '(none)' : '"$kind"'} is not rendered by '
              'this build'));
      }
    }
  }

  // Furniture (all record-blind).
  slotBand(def.furniture.pageHeader, BandType.pageHeader,
      isRecordBlind: true, aggregateSink: true);
  slotBand(def.furniture.pageFooter, BandType.pageFooter,
      isRecordBlind: true, aggregateSink: true);

  // I10 — in several columns a page's total would pass for the column's own, so
  // a column header or footer carries none there (decision 0014).
  final ColumnLayout? grid = multiColumnLayout(def);
  for (final (BandType slot, Band? band) in <(BandType, Band?)>[
    (BandType.columnHeader, def.furniture.columnHeader),
    (BandType.columnFooter, def.furniture.columnFooter),
  ]) {
    // A field inside a rejected total is not reported a second time.
    slotBand(band, slot, isRecordBlind: true, aggregateSink: true);
    if (band == null || grid == null) continue;
    for (final ReportElement el in band.elements) {
      if (_hasAggregate(el)) {
        out.add(Diagnostic(
          DiagnosticSeverity.error,
          'element "${el.id}" uses an aggregate in band "${band.id}", which '
          'prints over several columns; put the total in the page header or '
          'footer',
          elementId: el.id,
        ));
      }
      if (el.bounds.x + el.bounds.width > grid.columnWidth) {
        out.add(Diagnostic(
            DiagnosticSeverity.warning,
            'element "${el.id}" is wider than its column '
            '(${grid.columnWidth} pt) and runs into the next one',
            elementId: el.id));
      }
    }
  }
  slotBand(def.furniture.background, BandType.background,
      isRecordBlind: true, aggregateSink: true);

  if (def.furniture.watermark?.expression case final String source) {
    final String? problem = watermarkExpressionProblem(source);
    if (problem != null) {
      out.add(Diagnostic(DiagnosticSeverity.error, problem));
    }
    // A warning, since the host may pass a parameter the report leaves out.
    for (final String name in unknownWatermarkParameters(source,
        <String>{for (final ReportParameter p in def.parameters) p.name})) {
      out.add(Diagnostic(DiagnosticSeverity.warning,
          'watermark reads parameter "$name", which the report does not declare'));
    }
  }

  // The page furniture totals its page's rows (decision 0011), and finds an
  // operand as the summary band does.
  if (schema != null) {
    checkOperands(def.furniture.pageHeader, schema.fields);
    checkOperands(def.furniture.pageFooter, schema.fields);
    if (grid == null) {
      checkOperands(def.furniture.columnHeader, schema.fields);
      checkOperands(def.furniture.columnFooter, schema.fields);
    }
    checkOperands(def.furniture.background, schema.fields);
  }
  _validatePageTotals(def, out);

  // Body once-bands (record-blind) + the scope tree.
  slotBand(def.body.title, BandType.title, isRecordBlind: true);
  slotBand(def.body.summary, BandType.summary,
      isRecordBlind: true, aggregateSink: true);
  slotBand(def.body.noData, BandType.noData, isRecordBlind: true);
  // Only the summary band is an aggregate sink among the once-bands.
  aggregateBand(def.body.title, supported: false);
  aggregateBand(def.body.summary, supported: true);
  aggregateBand(def.body.noData, supported: false);
  // Schema-aware operand check for the summary band (master scope fields).
  if (schema != null) {
    checkOperands(def.body.summary, schema.fields);
  }
  walkScope(def.body.root, isRoot: true, chain: const <DetailScope>[]);

  _validateColumns(def, out);
  _validateVariables(def, out);
  if (functions != null) _validateFunctions(def, functions, out);

  // I1 — duplicate ids (reported once per offending id, in first-seen order).
  for (final MapEntry<String, int> e in idCounts.entries) {
    if (e.value > 1) {
      out.add(Diagnostic(DiagnosticSeverity.error,
          'duplicate id "${e.key}" (${e.value} uses)'));
    }
  }

  return out;
}

/// I9 — validates [def]'s report variables, appending errors to [out].
///
/// A group-scoped variable's `resetGroup` must be the id of a root group: the
/// engine keys groups by id, and a group's name is a display label, never a
/// reference (#100). Anything else is a dangling reset.
void _validateVariables(ReportDefinition def, List<Diagnostic> out) {
  final List<GroupLevel> groups = def.body.root.groups;
  final Set<String> seen = <String>{};
  for (final ReportVariable v in def.variables) {
    if (!seen.add(v.name)) {
      out.add(Diagnostic(
          DiagnosticSeverity.error, 'duplicate variable name "${v.name}"'));
    }
    if (v.name.startsWith('__')) {
      out.add(Diagnostic(DiagnosticSeverity.error,
          'variable "${v.name}" uses the reserved "__" name prefix'));
    }
    try {
      Expression.parse(v.expression);
    } on ExpressionException catch (e) {
      out.add(Diagnostic(DiagnosticSeverity.error,
          'variable "${v.name}" expression failed to parse: ${e.message}'));
    }
    if (v.resetScope == VariableResetScope.group) {
      final String? ref = v.resetGroup;
      // A reset names its group by id; a group's name is not a reference
      // (#100).
      if (ref == null || !groups.any((GroupLevel g) => g.id == ref)) {
        // A nested list's groups end inside one main row, where a variable has
        // one value (`docs/decisions/0015`, point 5).
        final String? list = _nestedListGroupedBy(def.body.root, ref);
        out.add(Diagnostic(
            DiagnosticSeverity.error,
            'variable "${v.name}" resets on group "${ref ?? ''}", '
            '${list == null ? 'which is not a group id of the report' : 'which '
                'groups the nested list "$list"; a variable follows the main '
                "rows, so write the total into the group's header or footer "
                'instead'}'));
      }
    }
  }
}

/// The id of the nested scope below [scope] that has the group [id], or null.
String? _nestedListGroupedBy(DetailScope scope, String? id) {
  for (final ScopeNode node in scope.children) {
    if (node is! NestedScope) continue;
    if (node.scope.groups.any((GroupLevel g) => g.id == id)) {
      return node.scope.id;
    }
    final String? below = _nestedListGroupedBy(node.scope, id);
    if (below != null) return below;
  }
  return null;
}

/// I11 — `CARRIED` and `BROUGHT` wrap one aggregate, in the page furniture
/// (decision 0011). Anywhere else nothing computes them, and they print `!ERR`.
void _validatePageTotals(ReportDefinition def, List<Diagnostic> out) {
  for (final Band b in bandsOf(def)) {
    final PageFurniture f = def.furniture;
    final bool furniture = <Band?>[
      f.pageHeader,
      f.pageFooter,
      f.columnHeader,
      f.columnFooter,
      f.background,
    ].any((Band? slot) => identical(slot, b));

    void check(String owner, String id, String? source) {
      if (source == null) return;
      final Expr root;
      try {
        root = Expression.parse(source).root;
      } on ExpressionException {
        return; // rendering reports it
      }
      final Set<String> reported = <String>{};
      for (final CallExpr call in pageTotalCallsIn(root)) {
        final bool wraps = call.arguments.length == 1 &&
            topLevelAggregate(call.arguments.single) != null;
        if (furniture && wraps || !reported.add(call.name)) continue;
        out.add(Diagnostic(
          DiagnosticSeverity.error,
          furniture
              ? '$owner uses ${call.name} without an aggregate; write '
                  '${call.name}(SUM(...))'
              : '$owner uses ${call.name} in band "${b.id}"; a total is '
                  'carried only in a page header or footer',
          elementId: id,
        ));
      }
    }

    check('band "${b.id}"', b.id, b.visible.expression);
    for (final ReportElement el in b.elements) {
      check('element "${el.id}"', el.id, el.visible.expression);
      if (el is TextElement) check('element "${el.id}"', el.id, el.expression);
    }
  }
}

/// Reports every call in [def] to a name that is neither built in nor one of
/// [functions], once per name and owner. An expression that does not parse is
/// skipped here: rendering reports it.
void _validateFunctions(ReportDefinition def, Iterable<JetFunction> functions,
    List<Diagnostic> out) {
  final bool Function(String) isKnown = functionNameLookup(functions);

  void check(String owner, List<String?> expressions, {String? elementId}) {
    final Set<String> unknown = <String>{};
    for (final String? source in expressions) {
      if (source == null) continue;
      try {
        unknown.addAll(Expression.parse(source)
            .calledFunctions
            .where((String name) => !isKnown(name)));
      } on ExpressionException {
        continue;
      }
    }
    for (final String name in unknown) {
      out.add(Diagnostic(
          DiagnosticSeverity.error, '$owner calls unknown function "$name"',
          elementId: elementId));
    }
  }

  check('watermark', <String?>[def.furniture.watermark?.expression]);
  for (final ReportVariable v in def.variables) {
    check('variable "${v.name}"', <String?>[v.expression]);
  }
  for (final Band b in bandsOf(def)) {
    check('band "${b.id}"', <String?>[b.visible.expression], elementId: b.id);
    for (final ReportElement el in b.elements) {
      check(
          'element "${el.id}"',
          <String?>[
            el.visible.expression,
            if (el is TextElement) el.expression,
            if (el is ChartElement) ...<String?>[
              el.valueExpression,
              el.categoryExpression,
            ],
          ],
          elementId: el.id);
    }
  }
  void walk(DetailScope scope) {
    for (final GroupLevel g in scope.groups) {
      check('group "${g.id}"', <String?>[g.key]);
    }
    for (final ScopeTotal t in scope.totals) {
      check('published total "${t.name}"', <String?>[t.expression]);
    }
    for (final ScopeNode node in scope.children) {
      switch (node) {
        case NestedScope(scope: final DetailScope inner):
          walk(inner);
        case CrosstabNode(crosstab: final Crosstab ct):
          check(
              'crosstab "${ct.id}"',
              <String?>[
                ct.visible.expression,
                for (final CrosstabGroup g in ct.rowGroups) g.expression,
                for (final CrosstabGroup g in ct.columnGroups) g.expression,
                for (final CrosstabMeasure m in ct.measures) m.expression,
              ],
              elementId: ct.id);
        case BandNode():
        case UnknownScopeNode():
          break;
      }
    }
  }

  walk(def.body.root);
}

/// Validates [ct] (spec A crosstab), appending diagnostics to [out]. Every
/// diagnostic is tagged `elementId: ct.id`. [inRootScope] is whether [ct]'s
/// enclosing scope is the document root — Spec A crosstabs are root-scope only.
///
/// Errors first, so a broken crosstab reports its worst problem first:
/// empty axes/measures · a measure using `JetCalculation.none` · a group or
/// measure expression that fails to parse · a non-root crosstab · a
/// non-positive style metric. Then warnings: a `visible` expression that
/// references a field (a crosstab prints outside the row loop, so it has none)
/// · a `visible` expression that references a variable (resolved once before
/// the row loop, so it sees report-start values rather than the values a
/// later row produces — a trailing crosstab's `visible` can silently hide it)
/// · a crosstab wider than the page body · and, when [scopeFields] is
/// non-null (the caller has a schema), any group/measure expression
/// referencing a field that does not resolve in scope.
///
/// [scopeFields] are the schema fields visible at [ct]'s enclosing scope
/// (i.e. `fieldsInScopeForChain` for the chain up to and including that
/// scope), or null when `validate()` was called without a schema — mirrors
/// how [_validateColumns]/`checkOperands` take schema-derived inputs from the
/// caller rather than resolving the schema themselves.
void _validateCrosstab(
  Crosstab ct,
  ReportDefinition def,
  List<Diagnostic> out, {
  required bool inRootScope,
  required List<FieldDef>? scopeFields,
}) {
  void error(String message) =>
      out.add(Diagnostic(DiagnosticSeverity.error, message, elementId: ct.id));
  void warn(String message) => out
      .add(Diagnostic(DiagnosticSeverity.warning, message, elementId: ct.id));

  if (ct.rowGroups.isEmpty) {
    error('crosstab "${ct.id}" has no row groups');
  }
  if (ct.columnGroups.isEmpty) {
    error('crosstab "${ct.id}" has no column groups');
  }
  if (ct.measures.isEmpty) {
    error('crosstab "${ct.id}" has no measures');
  }
  for (final CrosstabMeasure m in ct.measures) {
    if (m.aggregate == JetCalculation.none) {
      error('measure "${m.name}" cannot use calculation "none"');
    }
  }

  // Expressions that failed to parse — excluded from the schema-aware field
  // check below so a single bad expression isn't reported twice.
  final Set<String> unparseable = <String>{};
  void checkParses(String expression) {
    try {
      Expression.parse(expression);
    } on ExpressionException catch (e) {
      unparseable.add(expression);
      error('crosstab "${ct.id}" expression does not parse: ${e.message}');
    }
  }

  final List<CrosstabGroup> groups = <CrosstabGroup>[
    ...ct.rowGroups,
    ...ct.columnGroups,
  ];
  for (final CrosstabGroup g in groups) {
    checkParses(g.expression);
  }
  for (final CrosstabMeasure m in ct.measures) {
    checkParses(m.expression);
  }

  if (!inRootScope) {
    error('crosstab "${ct.id}" must be in the root scope');
  }

  for (final MapEntry<String, double> metric in <String, double>{
    'rowLabelWidth': ct.style.rowLabelWidth,
    'measureColumnWidth': ct.style.measureColumnWidth,
    'rowHeight': ct.style.rowHeight,
  }.entries) {
    if (metric.value <= 0) {
      error('crosstab "${ct.id}" has a non-positive ${metric.key}');
    }
  }

  final String? visibleExpr = ct.visible.expression;
  if (visibleExpr != null && fieldRefsIn(visibleExpr).isNotEmpty) {
    warn('crosstab "${ct.id}" visibility cannot use fields');
  }
  if (visibleExpr != null && variableRefsIn(visibleExpr).isNotEmpty) {
    warn('crosstab "${ct.id}" visibility references a variable, which is '
        'resolved before the row loop and so sees report-start values, not '
        'final ones');
  }

  final double bodyWidth =
      def.page.width - def.page.margins.left - def.page.margins.right;
  final double crosstabWidth =
      ct.style.rowLabelWidth + ct.measures.length * ct.style.measureColumnWidth;
  if (crosstabWidth > bodyWidth) {
    warn('crosstab "${ct.id}" is wider than the page body');
  }

  if (scopeFields == null) return;

  // The crosstab's own `collectionField` (distinct from the enclosing
  // scope's) pools a nested collection across the enclosing scope's rows; a
  // group/measure expression then resolves against THAT collection's fields,
  // not the enclosing scope's.
  List<FieldDef> resolveFields = scopeFields;
  if (ct.collectionField != null) {
    final List<FieldDef> children =
        collectionChildren(scopeFields, ct.collectionField!);
    if (children.isEmpty) {
      error('crosstab "${ct.id}" collection field "${ct.collectionField}" '
          'was not found in the schema');
      return; // the root cause is already reported; skip per-name noise.
    }
    resolveFields = children;
  }

  final Set<String> knownNames =
      resolveFields.map((FieldDef f) => f.name).toSet();
  final Set<String> warnedNames = <String>{};
  void checkFieldRefs(String expression) {
    if (unparseable.contains(expression)) return;
    for (final String name in fieldRefsIn(expression)) {
      if (!knownNames.contains(name) && warnedNames.add(name)) {
        warn('crosstab "${ct.id}" references unknown field "$name"');
      }
    }
  }

  for (final CrosstabGroup g in groups) {
    checkFieldRefs(g.expression);
  }
  for (final CrosstabMeasure m in ct.measures) {
    checkFieldRefs(m.expression);
  }
}

/// Whether [el] prints an inline aggregate, wherever it sits in the expression.
bool _hasAggregate(ReportElement el) {
  final String? source = el is TextElement ? el.expression : null;
  if (source == null) return false;
  try {
    return aggregatesIn(Expression.parse(source).root).isNotEmpty;
  } on ExpressionException {
    return false;
  }
}

/// The data fields an element binds to (record-dependent). A malformed
/// expression yields no field reference here (its parse failure surfaces via a
/// group key or render diagnostic, not as a phantom binding).
///
/// In an [aggregateSink] band the synthesizer lifts every inline aggregate,
/// wherever it sits in the expression, so only the fields read outside every
/// aggregate call count (api-friction entry 6).
Set<String> _recordFieldRefs(ReportElement el, {required bool aggregateSink}) {
  if (el is TextElement && el.expression != null) {
    try {
      final Expression expr = Expression.parse(el.expression!);
      if (aggregateSink) return fieldRefsOutsideAggregates(expr.root);
      // Elsewhere a top-level inline aggregate (e.g. `SUM($F{total})`) is
      // rejected as a whole by the I8 check, so its operand is not reported a
      // second time here. A nested one is not expanded outside a sink, so its
      // operand really does read a row that is not there.
      if (topLevelAggregate(expr.root) != null) return const <String>{};
      return expr.references.fields;
    } on ExpressionException {
      return const <String>{};
    }
  }
  if (el is ImageElement) {
    final JetImageSource source = el.source;
    if (source is FieldImageSource) return <String>{source.field};
  }
  return const <String>{};
}

/// Validates the spec-034 label grid: the active band's geometry
/// and a fallback warning for any `columnLayout` carried by a band that is not
/// the active label band.
void _validateColumns(ReportDefinition def, List<Diagnostic> out) {
  final Band? active =
      def.soleDetailBand?.columnLayout != null ? def.soleDetailBand : null;

  for (final Band b in bandsOf(def)) {
    if (b.columnLayout != null && !identical(b, active)) {
      out.add(Diagnostic(
        DiagnosticSeverity.warning,
        'column layout on band "${b.id}" is ignored — it applies only to the '
        'lone detail band of a pure single-detail body',
        elementId: b.id,
      ));
    }
  }

  if (active == null) return;
  final ColumnLayout cl = active.columnLayout!;
  if (cl.columnCount < 1) {
    out.add(Diagnostic(DiagnosticSeverity.error,
        'columnLayout columnCount must be >= 1 (was ${cl.columnCount})',
        elementId: active.id));
  }
  if (cl.columnWidth <= 0 || cl.columnSpacing < 0 || cl.rowSpacing < 0) {
    out.add(Diagnostic(DiagnosticSeverity.error,
        'columnLayout dimensions must be non-negative (columnWidth > 0)',
        elementId: active.id));
  }

  final double bodyWidth =
      def.page.width - def.page.margins.left - def.page.margins.right;
  if (cl.columnCount >= 1 && cl.columnWidth > 0) {
    final double gridWidth = cl.columnCount * cl.columnWidth +
        (cl.columnCount - 1) * cl.columnSpacing;
    if (gridWidth > bodyWidth) {
      out.add(Diagnostic(
          DiagnosticSeverity.error,
          'columnLayout grid ($gridWidth pt) is wider than the page body '
          '($bodyWidth pt)',
          elementId: active.id));
    }
  }

  final double headerH = (def.furniture.pageHeader?.height ?? 0) +
      (def.furniture.columnHeader?.height ?? 0);
  final double footerH = (def.furniture.pageFooter?.height ?? 0) +
      (def.furniture.columnFooter?.height ?? 0);
  final double bodyCapacity = def.page.height -
      def.page.margins.top -
      def.page.margins.bottom -
      headerH -
      footerH;
  if (active.height > bodyCapacity) {
    out.add(Diagnostic(
        DiagnosticSeverity.error,
        'label height (${active.height} pt) is taller than the page body '
        '($bodyCapacity pt); no rows fit',
        elementId: active.id));
  }

  for (final ReportElement el in active.elements) {
    if (el.bounds.x + el.bounds.width > cl.columnWidth) {
      out.add(Diagnostic(
          DiagnosticSeverity.warning,
          'element "${el.id}" overflows cell width (${cl.columnWidth} pt); '
          'it will be clipped',
          elementId: el.id));
    }
  }
}
