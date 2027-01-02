/// The Fill data pass. Walks a [ReportTemplate] over a
/// [JetDataSource], drives the variable calculator, and emits the resolved band
/// stream — title/groupHeader/detail/groupFooter/summary/noData — as a
/// [FilledReport] + diagnostics. INTERNAL — the public surface is the 011
/// JetReportEngine.
library;

import '../../data/aggregate_path.dart';
import '../../data/collection_rows.dart';
import '../../data/data_row.dart';
import '../../data/data_set.dart';
import '../../data/field_def.dart';
import '../../data/jet_data_source.dart';
import '../../domain/band.dart';
import '../../domain/bool_property.dart';
import '../../domain/crosstab/crosstab.dart';
import '../../domain/detail_scope.dart';
import '../../domain/elements/text_element.dart';
import '../../domain/group_level.dart';
import '../../domain/report_definition.dart';
import '../../domain/report_element.dart';
import '../../domain/report_group.dart';
import '../../domain/report_variable.dart';
import '../../domain/scope_total.dart';
import '../../expression/aggregate/aggregate_synthesizer.dart';
import '../../expression/aggregate/descendant_aggregate.dart';
import '../../expression/aggregate/group_breaks.dart';
import '../../expression/aggregate/nested_footer.dart';
import '../../expression/aggregate/scope_totals.dart';
import '../../expression/aggregate/variable_accumulator.dart';
import '../../expression/aggregate/variable_calculator.dart';
import '../../expression/eval_context.dart';
import '../../expression/expression.dart';
import '../../expression/expression_exception.dart';
import '../../expression/function_registry.dart';
import '../../expression/functions/built_in_functions.dart';
import '../../expression/value.dart';
import '../crosstab/crosstab_aggregator.dart';
import '../crosstab/crosstab_matrix.dart';
import '../crosstab/crosstab_planner.dart';
import 'diagnostic_budget.dart';
import 'element_resolver.dart';
import 'fill_eval_context.dart';
import 'filled_report.dart';
import 'page_totals.dart';
import 'report_diagnostics.dart';
import 'visibility.dart';

/// The result of a fill: the resolved [report] and the collected [diagnostics].
class FillResult {
  /// Creates a fill result.
  const FillResult({required this.report, required this.diagnostics});

  /// The resolved band stream.
  final FilledReport report;

  /// The non-fatal issues collected during the pass.
  final ReportDiagnostics diagnostics;
}

/// A [Crosstab] registered before the row loop (spec A, Task 11): a crosstab
/// is not a per-row node, so it cannot be handled by `emitNode`. Instead the
/// filler folds every master (or pooled-collection) row into [aggregation] as
/// the loop runs, then plans and splices its bands in once the loop ends —
/// see `fillDefinition`'s registration walk.
final class _RegisteredCrosstab {
  /// Registers [crosstab] with its (fresh) [aggregation] and, for a
  /// before-loop crosstab, the [reservedIndex] its bands will be inserted at.
  _RegisteredCrosstab(this.crosstab, this.aggregation, this.reservedIndex);

  /// The declared crosstab block.
  final Crosstab crosstab;

  /// Folds rows as the master loop runs; built once from [crosstab].
  final CrosstabAggregation aggregation;

  /// The band index a before-loop crosstab's bands are inserted at, or null
  /// for an after-loop crosstab (appended at the end once the loop ends).
  final int? reservedIndex;
}

/// The shape of `fillDefinition`'s local `contextFactory` closure — extracted
/// so [_registerCrosstabs] can accept it as a parameter without duplicating
/// its signature.
typedef _EvalContextFactory = EvalContext Function({
  DataRow? row,
  Map<String, Object?> params,
  Map<String, JetValue> variables,
  required JetFunctionRegistry functions,
});

/// Runs the flat Fill data pass.
class ReportFiller {
  /// Creates a filler; [functions] defaults to the built-in function registry.
  ReportFiller({JetFunctionRegistry? functions})
      : _functions = functions ?? _defaultFunctions();

  final JetFunctionRegistry _functions;

  static JetFunctionRegistry _defaultFunctions() {
    final JetFunctionRegistry r = JetFunctionRegistry();
    registerBuiltInFunctions(r);
    return r;
  }

  /// Fills [rawDefinition] over [source] natively — the reified
  /// counterpart of [fill]. Produces a [FilledReport] **byte-identical** to
  /// filling the equivalent legacy template. Groups are keyed by their
  /// [GroupLevel.id]: the calculator's `ReportGroup.name` slot and each group
  /// band's `FilledBand.group` carry the id, a variable's `resetGroup` is that
  /// id unchanged, and [GroupLevel.name] is display-only (#100). The band
  /// stream is emitted in the same title → groups → detail → footers →
  /// summary order, walking `body.root.children` in authored order.
  FillResult fillDefinition(
    ReportDefinition rawDefinition,
    JetDataSource source, {
    Map<String, Object?> params = const <String, Object?>{},
    Set<String>? knownFields,
    String unresolvedFieldToken = '#ERROR',
  }) {
    // Open the source early so its declared schema is available for the
    // descendant-lift pre-pass. The cursor is positioned before
    // the first row, exactly as if opened later.
    final DataSet ds = source.open(params);
    // One finally for the whole fill: anything after `open` can throw (a
    // malformed variable or group key fails fast), and a host's cursor must be
    // released either way.
    try {
      return _fillOpened(rawDefinition, ds,
          params: params,
          knownFields: knownFields,
          unresolvedFieldToken: unresolvedFieldToken);
    } finally {
      ds.close();
    }
  }

  /// [fillDefinition]'s body over the already-open [ds], which the caller
  /// closes. The cursor is positioned before the first row.
  FillResult _fillOpened(
    ReportDefinition rawDefinition,
    DataSet ds, {
    required Map<String, Object?> params,
    required Set<String>? knownFields,
    required String unresolvedFieldToken,
  }) {
    final List<FieldDef> rootFields = ds.fields;

    // Spec 033: lift descendant-operand aggregates (SUM($F{lineTotal}) where
    // lineTotal lives in a nested collection) to $V{__dagg<n>} references
    // BEFORE expandAggregates. Same-scope / not-found operands are left in
    // place and handled by expandAggregates as before.
    final DescendantLift lift =
        liftDescendantAggregates(rawDefinition, rootFields);
    // Expand inline aggregates before any group/variable logic: a
    // stored SUM($F{...}) in a summary/group-footer band becomes a hidden
    // band-scoped variable + $V{} reference, so it computes through the
    // unchanged calculator. Returns the definition unchanged when there are none.
    final ReportDefinition definition = expandAggregates(lift.definition);
    // Decision 0011: the page furniture's aggregates are only recorded here,
    // row by row. Layout folds them once it knows each band's page.
    final PageAggregateLift pageLift =
        liftPageAggregates(definition, rootFields);
    final List<_PageTrack> pageTracks = <_PageTrack>[
      for (final PageAggregate a in pageLift.aggregates)
        _PageTrack(a, definition.body.root,
            fallback: JetValue.from(unresolvedFieldToken)),
    ];
    final List<DescendantAggregate> descAggs = lift.aggregates;
    final ReportDiagnostics diagnostics = ReportDiagnostics();
    final DiagnosticBudget budget = DiagnosticBudget(diagnostics);
    // Tags each run of a nested scope's totals or footer: a scope nested two
    // deep runs once per parent row, and the budget dedupes by key within a
    // master row, so each instance needs its own key to keep its own warning.
    int scopeInstance = 0;
    final Set<String> warnedFields = <String>{};
    final Set<String> ignoredPageRefs = <String>{};

    // Spec 030 (B2): a nested scope's published `ScopeTotal` is injected as a
    // field on its parent row, so enclosing scopes / group footers / the
    // summary reference it as `$F{name}`. Under a schema-aware render these
    // computed names aren't in the caller's `knownFields`, so widen that set
    // with every published total name; otherwise the unresolved-binding gate
    // would render `#ERROR` for a legitimately-injected field.
    final Set<String>? effectiveKnownFields = knownFields == null
        ? null
        : <String>{
            ...knownFields,
            ..._publishedTotalNames(definition.body.root)
          };

    final ElementResolver resolver = ElementResolver(
      functions: _functions,
      diagnostics: diagnostics,
      warnedFields: warnedFields,
      knownFields: effectiveKnownFields,
      unresolvedFieldToken: unresolvedFieldToken,
      budget: budget,
    );

    EvalContext contextFactory({
      DataRow? row,
      Map<String, Object?> params = const <String, Object?>{},
      Map<String, JetValue> variables = const <String, JetValue>{},
      required JetFunctionRegistry functions,
    }) =>
        FillEvalContext(
          row: row,
          params: params,
          variables: variables,
          functions: functions,
          diagnostics: diagnostics,
          warnedFields: warnedFields,
          pageRefs: ignoredPageRefs,
          budget: budget,
        );

    // Groups are keyed by id throughout (#100): the calculator's ReportGroup
    // keeps its legacy `name` slot, which here holds the level's id, so a
    // variable's `resetGroup` id needs no translation. The display name is
    // only ever shown, never matched.
    final List<GroupLevel> groups = definition.body.root.groups;
    final List<ReportGroup> calcGroups = <ReportGroup>[
      for (final GroupLevel g in groups)
        ReportGroup(
          name: g.id,
          expression: g.key,
          keepTogether: g.keepTogether,
          reprintHeaderOnEachPage: g.reprintHeaderOnEachPage,
          startNewPage: g.startNewPage,
        ),
    ];
    final Map<String, String> groupLabels = <String, String>{
      for (final GroupLevel g in groups) g.id: g.name,
    };
    final VariableCalculator calc = VariableCalculator(
      variables: definition.variables,
      groups: calcGroups,
      functions: _functions,
      contextFactory: contextFactory,
      groupLabels: groupLabels,
    )..start();
    final Set<String> warnedUnsortedGroups = <String>{};
    void warnUnsorted(String id, String name, JetValue key) {
      if (!warnedUnsortedGroups.add(id)) return;
      diagnostics.warning('group "$name" saw key "${jetStringify(key)}" again '
          'after a different key: the data source is not sorted by this '
          "group's key, so the group prints more than once");
    }

    for (final String message in calc.compileErrors) {
      diagnostics.error(message);
    }

    // Spec 033: split lifted aggregates by reset scope and build per-name
    // accumulators. Accumulators fold every master row's descendant leaves;
    // group-scoped ones are reset at a group break (mirroring calc's own reset).
    final List<DescendantAggregate> summaryDescAggs = <DescendantAggregate>[
      for (final DescendantAggregate a in descAggs)
        if (a.resetScope == VariableResetScope.report) a,
    ];
    final List<DescendantAggregate> groupDescAggs = <DescendantAggregate>[
      for (final DescendantAggregate a in descAggs)
        if (a.resetScope == VariableResetScope.group) a,
    ];
    final Map<String, VariableAccumulator> descAcc =
        <String, VariableAccumulator>{
      for (final DescendantAggregate a in descAggs)
        a.name: VariableAccumulator(a.calculation),
    };
    // Parallels `prevValues`: the group-scoped descendant values through the
    // previous row, used when a group footer is emitted at a break.
    Map<String, JetValue> descGroupSnapshot = <String, JetValue>{
      for (final DescendantAggregate a in groupDescAggs)
        a.name: JetValue.from(unresolvedFieldToken),
    };

    void scanPageScoped(String expression, String site) {
      final Set<String> refs = <String>{};
      final Expression parsed;
      try {
        parsed = Expression.parse(expression);
      } on ExpressionException {
        return; // reported once, where it is compiled
      }
      parsed.evaluate(FillEvalContext(
        functions: _functions,
        diagnostics: diagnostics,
        warnedFields: <String>{},
        pageRefs: refs,
      ));
      if (refs.isNotEmpty) {
        diagnostics.error(
            'Page-scoped variable(s) ${refs.join(', ')} are not allowed in $site');
      }
    }

    for (final ReportVariable v in definition.variables) {
      scanPageScoped(v.expression, 'variable "${v.name}"');
    }
    for (final GroupLevel g in groups) {
      scanPageScoped(g.key, 'group "${g.name}"');
    }

    final List<String> groupOrder = <String>[
      for (final GroupLevel g in groups) g.id,
    ];
    List<String> brokenInOrder(Set<String> broken, {required bool reversed}) {
      final List<String> ordered = <String>[
        for (final String id in groupOrder)
          if (broken.contains(id)) id,
      ];
      return reversed ? ordered.reversed.toList() : ordered;
    }

    final Map<String, Band> headerById = <String, Band>{
      for (final GroupLevel g in groups)
        if (g.header != null) g.id: g.header!,
    };
    final Map<String, Band> footerById = <String, Band>{
      for (final GroupLevel g in groups)
        if (g.footer != null) g.id: g.footer!,
    };

    final List<FilledBand> bands = <FilledBand>[];
    // Group levels contributed by a crosstab's plan (spec A, Task 11) — see
    // the plan-and-splice step after the row loop.
    final List<GroupLevel> syntheticGroups = <GroupLevel>[];

    // Decision 0012: the totals a group's header shows, by group id. They are
    // known only when the group ends, so the header is added on the first row
    // without them and completed then.
    final Set<String> groupTotalNames = <String>{
      for (final ReportVariable v
          in definition.variables.skip(rawDefinition.variables.length))
        v.name,
      for (final DescendantAggregate a in groupDescAggs) a.name,
    };
    final Map<String, Set<String>> headerTotals = <String, Set<String>>{};
    // The header elements that read one, by identity.
    final Set<ReportElement> awaitingTotal = Set<ReportElement>.identity();
    for (final MapEntry<String, Band> h in headerById.entries) {
      for (final ReportElement e in h.value.elements) {
        final Set<String> refs = _refsAmong(e, groupTotalNames);
        if (refs.isEmpty) continue;
        awaitingTotal.add(e);
        (headerTotals[h.key] ??= <String>{}).addAll(refs);
      }
    }
    final Map<String, _OpenHeader> openHeaders = <String, _OpenHeader>{};

    // Adds [band] unless it is hidden, and returns whether it did. An element
    // awaiting a total is left as authored, for `completeHeader`.
    bool addBand(Band band, DataRow? row, Map<String, JetValue> vars,
        {String? group}) {
      // Band-level visibility gate: skip entirely (collapse) when invisible.
      if (band.visible != const BoolProperty()) {
        final Set<String> pageRefs = <String>{};
        final FillEvalContext ctx = FillEvalContext(
          row: row,
          params: params,
          variables: vars,
          functions: _functions,
          diagnostics: diagnostics,
          warnedFields: warnedFields,
          pageRefs: pageRefs,
          elementId: band.id,
          budget: budget,
        );
        if (!resolveVisibility(band.visible, ctx, diagnostics,
            id: band.id, pageRefs: pageRefs)) {
          return false;
        }
      }
      bands.add(FilledBand(
        type: band.type,
        height: band.height,
        elements: <ReportElement>[
          for (final ReportElement e in band.elements)
            if (resolver.isVisible(e,
                row: row, params: params, variables: vars))
              if (awaitingTotal.contains(e))
                e
              else
                resolver.resolve(e, row: row, params: params, variables: vars),
        ],
        variables: vars,
        fields: row == null
            ? const <String, JetValue>{}
            : <String, JetValue>{
                for (final FieldDef f in row.fields)
                  f.name: JetValue.from(row.field(f.name)),
              },
        group: group,
      ));
      return true;
    }

    void emitOnce(Band? band, DataRow? row) {
      if (band != null) addBand(band, row, calc.values);
    }

    final Set<String> warnedCollections = <String>{};

    List<DataRow> childRowsOf(DataRow scopeRow, String name) {
      if (!scopeRow.hasField(name)) {
        if (warnedCollections.add(name)) {
          diagnostics.warning(
              'Collection field "$name" is not in the data schema; its band '
              'emits no rows');
        }
        return const <DataRow>[];
      }
      final Object? raw = scopeRow.field(name);
      if (raw == null) return const <DataRow>[];
      if (raw is! List) {
        if (warnedCollections.add(name)) {
          diagnostics.warning(
              'Collection field "$name" did not resolve to a collection of '
              'rows; its band emits no rows');
        }
        return const <DataRow>[];
      }
      final FieldDef declared = scopeRow.fields.firstWhere(
        (FieldDef f) => f.name == name,
        orElse: () => const FieldDef(''),
      );
      return coerceCollectionRows(
        raw,
        declaredChildFields: declared.fields,
        onSkippedEntry: (String k, String msg) => budget.recordRowIssue(
            'coll-entry:$name',
            'Collection field "$name" contains a non-row entry; it is '
                'skipped'),
      );
    }

    // Spec 033: fold one master row's descendant leaves into accumulator [a].
    void foldDescInto(DescendantAggregate a, DataRow row) {
      if (a.ambiguous) return; // fallback rendered at emit
      foldDescendantLeaves(
        rows: <DataRow>[row],
        path: a.path,
        acc: descAcc[a.name]!,
        eval: (DataRow leaf) => a.argument.evaluate(contextFactory(
          row: leaf,
          params: params,
          variables: calc.values,
          functions: _functions,
        )),
        childRowsOf: childRowsOf,
      );
    }

    // Returns the current accumulator values for [aggs], substituting the
    // unresolved-field fallback for ambiguous operands.
    Map<String, JetValue> descValues(Iterable<DescendantAggregate> aggs) =>
        <String, JetValue>{
          for (final DescendantAggregate a in aggs)
            a.name: a.ambiguous
                ? JetValue.from(unresolvedFieldToken)
                : descAcc[a.name]!.value,
        };

    // Spec 030 (B2) — the parsed published-total fold specs depend only on the
    // static definition, so prepare them ONCE here (mirroring how
    // `calcGroups` / `expandAggregates` are hoisted above the row loop) rather
    // than re-parsing each total's expression on every master row. Keyed by the
    // owning nested scope's id — unique by validation invariant I1 — so
    // `augmentForScope` can look each scope's specs up in O(1).
    final Map<String, List<ScopeAgg>> scopeAggsById =
        <String, List<ScopeAgg>>{};
    // The same for the bands of each nested list: its footer and its groups.
    // Keyed by identity, so that no duplicate id can mix two lists up.
    final Map<DetailScope, _NestedList> nestedLists =
        Map<DetailScope, _NestedList>.identity();
    _NestedList prepareList(DetailScope scope) {
      // Without a band, a group has nothing to print and nothing to break.
      final bool grouped = scope.groups
          .any((GroupLevel g) => g.header != null || g.footer != null);
      final List<Expression?> keys = <Expression?>[];
      if (grouped) {
        for (final GroupLevel g in scope.groups) {
          final String site = 'group "${g.name}"';
          try {
            keys.add(Expression.parse(g.key));
          } on ExpressionException catch (e) {
            diagnostics.error('$site failed to parse: ${e.message}');
            keys.add(null);
          }
          scanPageScoped(g.key, site);
        }
      }
      return _NestedList(
        footer:
            scope.footer == null ? null : prepareNestedFooter(scope.footer!),
        levels: grouped ? scope.groups : const <GroupLevel>[],
        keys: keys,
        groups: <PreparedGroup>[
          if (grouped)
            for (final GroupLevel g in scope.groups) prepareNestedGroup(g),
        ],
      );
    }

    void collectScopeAggs(DetailScope scope) {
      for (final ScopeNode node in scope.children) {
        if (node is! NestedScope) continue;
        final DetailScope cs = node.scope;
        scopeAggsById[cs.id] = prepareScopeTotals(cs.totals);
        nestedLists[cs] = prepareList(cs);
        collectScopeAggs(cs);
      }
    }

    collectScopeAggs(definition.body.root);

    // Spec 030 (B2) — a single bottom-up rollup pass per master row, run BEFORE
    // `calc.advance`. For each nested child scope it: derives the child rows,
    // recursively augments each (so a child's own published totals are fields
    // on it), folds each published `ScopeTotal` over the augmented child rows
    // (a fresh accumulator → reset per parent), injects the result as a field
    // on this `row`, and replaces this row's collection value+schema with the
    // augmented child rows so `emitNode`'s unchanged `childRowsOf` yields rows
    // already carrying their published totals. Each published total folds once;
    // the master calculator/layout/render are untouched and just see richer
    // rows. Returns `row` unchanged when there is nothing to inject or replace.
    DataRow augmentForScope(DetailScope scope, DataRow row) {
      final Map<String, JetValue> extras = <String, JetValue>{};
      final Map<String, List<DataRow>> replaced = <String, List<DataRow>>{};
      for (final ScopeNode node in scope.children) {
        if (node is! NestedScope) continue;
        final DetailScope cs = node.scope;
        final String field = cs.collectionField!;
        final List<DataRow> childRows = childRowsOf(row, field);
        final List<DataRow> augChildren = <DataRow>[
          for (final DataRow cr in childRows) augmentForScope(cs, cr),
        ];
        for (final ScopeAgg a in scopeAggsById[cs.id] ?? const <ScopeAgg>[]) {
          final VariableAccumulator acc = VariableAccumulator(a.calculation);
          for (final DataRow acr in augChildren) {
            acc.fold(a.argument.evaluate(contextFactory(
              row: acr,
              params: params,
              variables: const <String, JetValue>{},
              functions: _functions,
            )));
          }
          _reportSkips(
              budget,
              'agg:scope:${cs.id}:${a.name}#${++scopeInstance}',
              'published total "${a.name}"',
              nonNumeric: acc.skippedNonNumeric,
              errors: acc.skippedErrors);
          // A published total can collide either with a real data field on the
          // parent row (shadowing it) or with a sibling scope's total already
          // published into `extras` this invocation — validation enforces
          // name-uniqueness only WITHIN one scope, not across siblings. Warn in
          // both cases; the computed value is still injected (last-wins).
          if (row.hasField(a.name) || extras.containsKey(a.name)) {
            diagnostics.warning(
                'published total "${a.name}" on scope "${cs.id}" collides with '
                'an existing field or a sibling scope\'s published total of the '
                'same name; the computed total is used');
          }
          extras[a.name] = acc.value;
        }
        if (augChildren.isNotEmpty) replaced[field] = augChildren;
      }
      if (extras.isEmpty && replaced.isEmpty) return row;
      return _augmentRow(row, extras, replaced);
    }

    // The per-master-row variable snapshot every registered crosstab's
    // context reads while folding (Minor review fix): `calc.values` returns a
    // fresh `Map.unmodifiable` copy on every access, so on the
    // `collectionField` path (one fold per CHILD row) reading it directly
    // inside `makeContext` would copy once per child row even though the
    // snapshot cannot change until the NEXT master row. Read it once per
    // master row instead (updated just below the row loop's `calc.advance`)
    // and hand every aggregation's context a callback onto this variable, so
    // every fold within one master row's children shares the same map. The page
    // totals read it too.
    Map<String, JetValue> crosstabRowVars = calc.values;

    final List<VariableAccumulator> pageInputs = <VariableAccumulator>[
      for (final _PageTrack t in pageTracks) t.inputs,
    ];

    // Records [row]'s contribution to [t]. The row belongs to the first band it
    // printed, which is at [firstBand]; one that printed nothing belongs to the
    // band before it, so it stays in its own group's section.
    void recordPageTotal(_PageTrack t, DataRow row, int firstBand) {
      if (t.aggregate.ambiguous) return; // the fallback prints instead
      final int band = bands.length > firstBand ? firstBand : bands.length - 1;
      foldDescendantLeaves(
        rows: <DataRow>[row],
        path: t.pathBelowScope,
        acc: t.inputs,
        eval: (DataRow leaf) {
          final JetValue value = t.aggregate.argument.evaluate(contextFactory(
            row: leaf,
            params: params,
            variables: crosstabRowVars,
            functions: _functions,
          ));
          if (value is! JetNull && value is! JetError) {
            t.track.bandIndexes.add(band);
            t.track.values.add(value);
          }
          return value;
        },
        childRowsOf: childRowsOf,
      );
    }

    // The values of [aggs] over [rows], records of one nested list, by name. An
    // operand of the record itself folds over [rows]; one of a list below folds
    // flat over that list's records; one that could be either of two lists gets
    // the unresolved fallback. What had to be skipped is reported under [key].
    Map<String, JetValue> foldNested(
        List<NestedAgg> aggs, List<DataRow> rows, Map<String, JetValue> vars,
        {required String key, required String target}) {
      final Map<String, JetValue> values = <String, JetValue>{};
      if (aggs.isEmpty) return values;
      final int instance = ++scopeInstance;
      for (final NestedAgg a in aggs) {
        final Set<String> refs = a.argument.references.fields;
        final AggregatePath path =
            resolveAggregateOperands(rows.first.fields, refs);
        if (path is Ambiguous) {
          values[a.name] = JetValue.from(unresolvedFieldToken);
          continue;
        }
        final VariableAccumulator acc = VariableAccumulator(a.calculation);
        foldDescendantLeaves(
          rows: rows,
          path: path is DescendPath ? path.path : const <String>[],
          acc: acc,
          eval: (DataRow leaf) => a.argument.evaluate(contextFactory(
            row: leaf,
            params: params,
            variables: vars,
            functions: _functions,
          )),
          childRowsOf: childRowsOf,
        );
        _reportSkips(budget, '$key:${a.name}#$instance', target,
            nonNumeric: acc.skippedNonNumeric, errors: acc.skippedErrors);
        values[a.name] = acc.value;
      }
      return values;
    }

    final List<_OpenNestedGroup> nestedGroups = <_OpenNestedGroup>[];

    // The groups of one nested list while it prints, or null when it has none.
    // The whole list is in memory, so every key is read first: each run's end is
    // known when it opens, and its header is added with its totals (decision
    // 0015, point 3).
    _NestedRuns? readRuns(_NestedList list, List<DataRow> rows) {
      if (list.levels.isEmpty) return null;
      final Map<String, JetValue> vars = calc.values;
      final GroupBreaks breaks = GroupBreaks(list.levels.length)..start();
      final List<int> opened = <int>[];
      for (final DataRow row in rows) {
        final EvalContext ctx = contextFactory(
            row: row, params: params, variables: vars, functions: _functions);
        opened.add(breaks.advance(<JetValue>[
          for (final Expression? key in list.keys)
            key == null ? const JetNull() : key.evaluate(ctx),
        ]));
        final int? repeated = breaks.repeatedLevel;
        if (repeated != null) {
          final GroupLevel level = list.levels[repeated];
          warnUnsorted(level.id, level.name, breaks.repeatedKey!);
        }
      }
      return _NestedRuns(list, rows, opened, vars);
    }

    // Ends every open group of [runs] from level [outermost] inward, innermost
    // first, after the record at [last].
    void closeRuns(_NestedRuns runs, int outermost, int last) {
      for (int l = runs.list.levels.length - 1; l >= outermost; l--) {
        final Band? footer = runs.list.groups[l].footer;
        if (footer != null) {
          addBand(footer, runs.rows[last], runs.totals[l]!,
              group: runs.list.levels[l].id);
        }
        runs.open[l]?.end = bands.length;
        runs.open[l] = null;
      }
    }

    // Ends and opens the groups that change at the record at [index].
    void advanceRuns(_NestedRuns runs, int index) {
      final List<GroupLevel> levels = runs.list.levels;
      final int opened = runs.opened[index];
      if (opened == levels.length) return;
      if (index > 0) closeRuns(runs, opened, index - 1);
      // The outermost header this record prints.
      int? outermost;
      for (int l = opened; l < levels.length; l++) {
        int end = index + 1;
        while (end < runs.rows.length && runs.opened[end] > l) {
          end++;
        }
        final PreparedGroup group = runs.list.groups[l];
        final Map<String, JetValue> totals = <String, JetValue>{
          ...runs.vars,
          ...foldNested(group.aggs, runs.rows.sublist(index, end), runs.vars,
              key: 'agg:group:${levels[l].id}',
              target: 'an aggregate in group "${levels[l].name}"'),
        };
        runs.totals[l] = totals;
        final int start = bands.length;
        if (group.header != null &&
            addBand(group.header!, runs.rows[index], totals,
                group: levels[l].id)) {
          outermost ??= start;
          final _OpenNestedGroup open = _OpenNestedGroup(levels[l], start,
              hasInner: l < levels.length - 1,
              pageStart:
                  index > 0 && levels[l].startNewPage ? outermost : null);
          nestedGroups.add(open);
          runs.open[l] = open;
        }
      }
    }

    // A per-row band renders at the current scope row; a nested scope iterates
    // its collection and emits its own children per child row — mirroring the
    // legacy `emitDataBand` recursion exactly.
    void emitNode(ScopeNode node, DataRow scopeRow) {
      switch (node) {
        case BandNode(band: final Band b):
          addBand(b, scopeRow, calc.values);
        case NestedScope(scope: final DetailScope s):
          final List<DataRow> childRows =
              childRowsOf(scopeRow, s.collectionField!);
          if (childRows.isEmpty) {
            break; // empty collection → no bands, no footer
          }
          final _NestedList list = nestedLists[s]!;
          final _NestedRuns? runs = readRuns(list, childRows);
          for (int r = 0; r < childRows.length; r++) {
            final DataRow childRow = childRows[r];
            if (runs != null) advanceRuns(runs, r);
            final int firstBand = bands.length;
            for (final ScopeNode child in s.children) {
              emitNode(child, childRow);
            }
            for (final _PageTrack t in pageTracks) {
              if (t.scopeId == s.id) recordPageTotal(t, childRow, firstBand);
            }
          }
          if (runs != null) closeRuns(runs, 0, childRows.length - 1);
          final PreparedFooter? footer = list.footer;
          if (footer != null) {
            final Map<String, JetValue> vars = calc.values;
            addBand(footer.band, scopeRow, <String, JetValue>{
              ...vars,
              // Name the nested scope (not the aggregate): an aggregate's own
              // name is the synthesized $V{__naggN} name, not a user-facing id
              // — naming the scope is robust and parse-free (spec E2).
              ...foldNested(footer.aggs, childRows, vars,
                  key: 'agg:footer:${s.id}',
                  target: 'a footer aggregate in scope "${s.id}"'),
            });
          }
        case CrosstabNode():
          // PERMANENTLY a no-op — do not "finish" this arm. `emitNode` runs once
          // per row; a crosstab is the opposite of a per-row node; it folds every
          // row of the owning scope into one running aggregation and prints once.
          // Emitting it here would print the whole crosstab once per row instead
          // of once overall. It is handled entirely outside this per-row walk:
          // registered before the row loop, folded during it, then planned and
          // spliced into `bands` after the loop ends (see `_RegisteredCrosstab`
          // and the registration/fold/splice sites in `fillDefinition`).
          break;
        case UnknownScopeNode():
          // A node this build doesn't recognize prints nothing rather than
          // guessing at unfamiliar JSON.
          break;
      }
    }

    void emitDetail(DataRow row) {
      final int firstBand = bands.length;
      for (final ScopeNode node in definition.body.root.children) {
        emitNode(node, row);
      }
      for (final _PageTrack t in pageTracks) {
        if (t.scopeId == null) recordPageTotal(t, row, firstBand);
      }
    }

    void emitGroupHeaders(List<String> ids, DataRow? row) {
      for (final String id in ids) {
        final Band? header = headerById[id];
        if (header == null) continue;
        if (addBand(header, row, calc.values, group: id) &&
            headerTotals.containsKey(id)) {
          openHeaders[id] =
              _OpenHeader(index: bands.length - 1, row: row, mark: budget.mark);
        }
      }
    }

    // Decision 0012: writes the finished totals of group [id], read from the
    // variables its footer gets, into the header that opened it. Everything else
    // keeps its first-row value. The band stays where it is in the list, so
    // nothing that holds a band index notices.
    void completeHeader(String id, Map<String, JetValue> footerVars) {
      final _OpenHeader? open = openHeaders.remove(id);
      if (open == null) return;
      final FilledBand band = bands[open.index];
      final Map<String, JetValue> vars = <String, JetValue>{
        ...band.variables,
        for (final String name in headerTotals[id]!)
          name: footerVars[name] ?? const JetNull(),
      };
      budget.resumeAt(open.mark, () {
        bands[open.index] = FilledBand(
          type: band.type,
          height: band.height,
          elements: <ReportElement>[
            for (final ReportElement e in band.elements)
              if (awaitingTotal.contains(e))
                resolver.resolve(e,
                    row: open.row, params: params, variables: vars)
              else
                e,
          ],
          variables: vars,
          fields: band.fields,
          group: band.group,
        );
      });
    }

    void emitGroupFooters(
        List<String> ids, DataRow? footerRow, Map<String, JetValue> vars) {
      for (final String id in ids) {
        completeHeader(id, vars);
        final Band? footer = footerById[id];
        if (footer != null) addBand(footer, footerRow, vars, group: id);
      }
    }

    // Where the open root groups end, by band index (see
    // [FilledReport.groupEnds]).
    final List<({int at, int level})> groupEnds = <({int at, int level})>[];

    emitOnce(definition.body.title, null);

    // Spec A (Task 11): register every crosstab before the row loop — it
    // folds during the loop below and its bands are planned and spliced in
    // afterwards. See `_registerCrosstabs` for the classification rule and
    // the `visible` gate.
    final List<_RegisteredCrosstab> crosstabs = _registerCrosstabs(
      children: definition.body.root.children,
      bandCountBeforeLoop: bands.length,
      params: params,
      rowVars: () => crosstabRowVars,
      functions: _functions,
      diagnostics: diagnostics,
      warnedFields: warnedFields,
      budget: budget,
      contextFactory: contextFactory,
    );

    // `ds` was opened early (in `fillDefinition`) to read its schema for the
    // descendant-lift pre-pass, and is closed there. The cursor is still
    // positioned before the first row.
    bool hadRows = false;
    int rowNumber = 0;
    Map<String, JetValue> prevValues = const <String, JetValue>{};
    DataRow? prevRow;
    while (ds.moveNext()) {
      budget.row = ++rowNumber;
      // Inject this master row's published totals (and augment its nested
      // collection tree) BEFORE the calculator advances, so the Phase A
      // grand total over a published total (e.g. SUM($F{customerTotal}))
      // sums it live through the unchanged calculator.
      final DataRow row = augmentForScope(definition.body.root, ds.current);
      final int calcSkipsBefore = calc.aggregateSkips;
      final int calcErrorsBefore = calc.aggregateErrorSkips;
      calc.advance(row, params: params);
      _reportSkips(budget, 'agg:calc', 'an aggregate',
          nonNumeric: calc.aggregateSkips - calcSkipsBefore,
          errors: calc.aggregateErrorSkips - calcErrorsBefore);
      // Refresh the crosstab variable snapshot once for this master row
      // (see its declaration above) before folding any of its children.
      crosstabRowVars = calc.values;
      // Spec A (Task 11): fold every registered crosstab over this row —
      // the master row itself when it has no `collectionField`, otherwise
      // each pooled row from its nested collection (via the shared
      // `childRowsOf` seam, so schema inference and malformed-entry
      // diagnostics match every other collection read). No row is ever
      // retained: `fold` only updates running accumulators.
      for (final _RegisteredCrosstab rc in crosstabs) {
        final String? field = rc.crosstab.collectionField;
        if (field == null) {
          rc.aggregation.fold(row);
        } else {
          for (final DataRow childRow in childRowsOf(row, field)) {
            rc.aggregation.fold(childRow);
          }
        }
      }
      // A key that comes back means the source is not ordered by it, and the
      // group prints twice (api-friction entry 5). Warn once per group level:
      // the cause is the same on every later repeat.
      final String? repeated = calc.reappearedGroup;
      if (repeated != null) {
        warnUnsorted(
            repeated, groupLabels[repeated] ?? repeated, calc.reappearedKey!);
      }
      final Set<String> broken = calc.brokenGroups;
      if (!hadRows) {
        emitGroupHeaders(groupOrder, row);
      } else if (broken.isNotEmpty) {
        // Spec 033: emit the broken group footer(s) with the completed-group
        // descendant snapshot (parallels prevValues for the master calculator).
        emitGroupFooters(brokenInOrder(broken, reversed: true), prevRow,
            <String, JetValue>{...prevValues, ...descGroupSnapshot});
        // Reset group-scoped descendant accumulators whose group broke, then
        // emit new headers — mirroring VariableCalculator.advance's reset order.
        for (final DescendantAggregate a in groupDescAggs) {
          if (broken.contains(a.resetGroup)) descAcc[a.name]!.reset();
        }
        groupEnds.add((
          at: bands.length,
          level: groupOrder.indexWhere(broken.contains),
        ));
        emitGroupHeaders(brokenInOrder(broken, reversed: false), row);
      }
      final int pageSkipsBefore = _sumAccSkips(pageInputs);
      final int pageErrorsBefore = _sumAccErrorSkips(pageInputs);
      emitDetail(row);
      _reportSkips(budget, 'agg:page', 'a page total',
          nonNumeric: _sumAccSkips(pageInputs) - pageSkipsBefore,
          errors: _sumAccErrorSkips(pageInputs) - pageErrorsBefore);
      hadRows = true;
      prevValues = calc.values;
      prevRow = row;
      // Fold this master row's descendant leaves into all accumulators, then
      // snapshot the group-scoped values (so the next break reads a completed
      // group, just as prevValues captures the completed master row).
      final int descSkipsBefore = _sumAccSkips(descAcc.values);
      final int descErrorsBefore = _sumAccErrorSkips(descAcc.values);
      for (final DescendantAggregate a in descAggs) {
        foldDescInto(a, row);
      }
      _reportSkips(budget, 'agg:desc', 'a roll-up aggregate',
          nonNumeric: _sumAccSkips(descAcc.values) - descSkipsBefore,
          errors: _sumAccErrorSkips(descAcc.values) - descErrorsBefore);
      descGroupSnapshot = descValues(groupDescAggs);
    }

    // Spec A (Task 11): plan and splice every registered crosstab, in
    // registration order. An after-loop crosstab's bands are appended at the
    // current end; a before-loop crosstab's bands are inserted at its
    // `reservedIndex` — adjusted by how many bands earlier before-loop
    // crosstabs already inserted, since each insertion shifts every later
    // index. Both `planCrosstab`'s own diagnostics (packing pathologies, the
    // synthetic-name collision) and the aggregated matrix's (notably the
    // cell-count warning) are routed here — the planner deliberately does not
    // fold the matrix's diagnostics into its own, so the filler is the only
    // place both are seen.
    //
    // Called on BOTH the empty-source and the has-rows path (below):
    // `planCrosstab` raises its synthetic-group-id collision error, and
    // populates `syntheticGroups`, unconditionally — before it ever looks at
    // the matrix — so those are observable even when zero rows were folded.
    // Only the *band* count happens to be zero for an empty matrix (no axis
    // leaves to slice), and that is incidental to two unrelated guards
    // elsewhere, not a rule this function may rely on.
    void planAndSpliceCrosstabs() {
      final double availableWidth = definition.page.width -
          definition.page.margins.left -
          definition.page.margins.right;
      final Set<String> takenGroupIds = <String>{
        for (final GroupLevel g in definition.body.root.groups) g.id,
      };
      int insertedSoFar = 0;
      for (final _RegisteredCrosstab rc in crosstabs) {
        final CrosstabMatrix matrix = rc.aggregation.build();
        final CrosstabPlan plan = planCrosstab(
          rc.crosstab,
          matrix,
          availableWidth: availableWidth,
          takenGroupIds: takenGroupIds,
        );
        for (final Diagnostic d in plan.diagnostics) {
          diagnostics.add(d);
        }
        for (final Diagnostic d in matrix.diagnostics) {
          diagnostics.add(d);
        }
        syntheticGroups.addAll(plan.syntheticGroups);
        if (rc.reservedIndex == null) {
          bands.addAll(plan.bands);
        } else {
          final int at = rc.reservedIndex! + insertedSoFar;
          bands.insertAll(at, plan.bands);
          for (final _PageTrack t in pageTracks) {
            t.track.shiftForInsertion(at, plan.bands.length);
          }
          for (final _OpenNestedGroup g in nestedGroups) {
            g.shiftForInsertion(at, plan.bands.length);
          }
          for (int i = 0; i < groupEnds.length; i++) {
            final (at: int end, :int level) = groupEnds[i];
            if (end >= at) {
              groupEnds[i] = (at: end + plan.bands.length, level: level);
            }
          }
          insertedSoFar += plan.bands.length;
        }
      }
    }

    if (!hadRows) {
      diagnostics.info(
          'Data source returned no rows; the noData band renders instead of '
          'details');
      emitOnce(definition.body.noData, null);
      planAndSpliceCrosstabs();
    } else {
      // End-of-data: emit final group footers with the last completed-group
      // descendant snapshot, then the summary with the report-scoped totals.
      emitGroupFooters(groupOrder.reversed.toList(), prevRow,
          <String, JetValue>{...prevValues, ...descGroupSnapshot});
      groupEnds.add((at: bands.length, level: 0));

      planAndSpliceCrosstabs();

      if (definition.body.summary != null) {
        addBand(definition.body.summary!, null,
            <String, JetValue>{...calc.values, ...descValues(summaryDescAggs)});
      }
    }

    budget.finish();
    return FillResult(
      report: FilledReport(
        page: definition.page,
        bands: bands,
        params: <String, JetValue>{
          for (final MapEntry<String, Object?> e in params.entries)
            e.key: JetValue.from(e.value),
        },
        syntheticGroups: syntheticGroups,
        nestedGroups: <NestedGroupSpan>[
          for (final _OpenNestedGroup g in nestedGroups)
            NestedGroupSpan(
                level: g.level,
                start: g.start,
                end: g.end,
                hasInner: g.hasInner,
                pageStart: g.pageStart),
        ],
        groupEnds: groupEnds,
        pageTotals: pageTracks.isEmpty
            ? null
            : PageTotals(
                furniture: pageLift.furniture,
                tracks: <PageTotalTrack>[
                  for (final _PageTrack t in pageTracks) t.track,
                ],
              ),
      ),
      diagnostics: diagnostics,
    );
  }

  /// Walks [children] once (spec A, Task 11), registering each `CrosstabNode`
  /// found as a [_RegisteredCrosstab] before the row loop runs.
  ///
  /// A crosstab is *before-loop* iff no row-producing sibling
  /// (`BandNode`/`NestedScope`) has been seen yet when it is reached — because
  /// `children` print in list order, that is exactly "precedes every
  /// row-producing sibling" — and its [_RegisteredCrosstab.reservedIndex] is
  /// [bandCountBeforeLoop] (the caller's `bands.length` at this point, which
  /// this walk itself never changes). Otherwise it registers as after-loop
  /// (`reservedIndex: null`; its bands are appended once the loop ends).
  ///
  /// `visible` is resolved once here, with no row (params and report
  /// variables only, per `Crosstab.visible`'s contract, evaluated as of
  /// report start via [rowVars]'s value at this call): an invisible crosstab
  /// is never registered, so it folds nothing, emits no bands, and
  /// contributes no synthetic group.
  ///
  /// [rowVars] supplies the *live* per-master-row variable snapshot each
  /// registered aggregation's context reads while folding — a callback
  /// (rather than a fixed map) so a value read while folding row 500 is that
  /// row's snapshot, not row 1's; the caller updates the value it returns
  /// once per master row.
  static List<_RegisteredCrosstab> _registerCrosstabs({
    required List<ScopeNode> children,
    required int bandCountBeforeLoop,
    required Map<String, Object?> params,
    required Map<String, JetValue> Function() rowVars,
    required JetFunctionRegistry functions,
    required ReportDiagnostics diagnostics,
    required Set<String> warnedFields,
    required DiagnosticBudget budget,
    required _EvalContextFactory contextFactory,
  }) {
    final List<_RegisteredCrosstab> crosstabs = <_RegisteredCrosstab>[];
    bool sawRowProducer = false;
    for (final ScopeNode node in children) {
      switch (node) {
        case BandNode():
        case NestedScope():
          sawRowProducer = true;
        case CrosstabNode(crosstab: final Crosstab ct):
          bool visible = true;
          if (ct.visible != const BoolProperty()) {
            final Set<String> pageRefs = <String>{};
            final FillEvalContext visCtx = FillEvalContext(
              row: null,
              params: params,
              variables: rowVars(),
              functions: functions,
              diagnostics: diagnostics,
              warnedFields: warnedFields,
              pageRefs: pageRefs,
              elementId: ct.id,
              budget: budget,
            );
            visible = resolveVisibility(ct.visible, visCtx, diagnostics,
                id: ct.id, pageRefs: pageRefs);
          }
          if (visible) {
            crosstabs.add(_RegisteredCrosstab(
              ct,
              CrosstabAggregation(
                ct,
                makeContext: (DataRow row) => contextFactory(
                  row: row,
                  params: params,
                  variables: rowVars(),
                  functions: functions,
                ),
              ),
              sawRowProducer ? null : bandCountBeforeLoop,
            ));
          }
        case UnknownScopeNode():
          break;
      }
    }
    return crosstabs;
  }

  /// The total wrong-type skips across [accs] (spec E2). Monotonic per
  /// accumulator, so a difference of two reads is a non-negative per-row delta.
  static int _sumAccSkips(Iterable<VariableAccumulator> accs) {
    int n = 0;
    for (final VariableAccumulator a in accs) {
      n += a.skippedNonNumeric;
    }
    return n;
  }

  /// The total error skips across [accs]; monotonic like [_sumAccSkips].
  static int _sumAccErrorSkips(Iterable<VariableAccumulator> accs) {
    int n = 0;
    for (final VariableAccumulator a in accs) {
      n += a.skippedErrors;
    }
    return n;
  }

  /// Records this row's aggregate skips into [target]: wrong-type inputs and
  /// inputs that failed to evaluate, each as its own deduped row issue. Either
  /// leaves the aggregate short of what the data holds, so neither is silent.
  /// The two kinds use disjoint key namespaces (`agg:…` / `error:agg:…`): a
  /// suffix would let a total named, say, `total:error` collide with `total`.
  static void _reportSkips(DiagnosticBudget budget, String key, String target,
      {required int nonNumeric, required int errors}) {
    if (nonNumeric > 0) {
      budget.recordRowIssue(
          key, '$nonNumeric non-numeric value(s) were skipped from $target');
    }
    if (errors > 0) {
      budget.recordRowIssue('error:$key',
          '$errors value(s) failed to evaluate and were skipped from $target');
    }
  }

  /// The names out of [names] that the text of [element] reads.
  static Set<String> _refsAmong(ReportElement element, Set<String> names) {
    if (names.isEmpty) return const <String>{};
    final String? source = element is TextElement ? element.expression : null;
    if (source == null) return const <String>{};
    try {
      return Expression.parse(source).references.variables.intersection(names);
    } on ExpressionException {
      return const <String>{}; // reported when the element is resolved
    }
  }

  /// Every published-total name declared anywhere in [scope]'s nested-scope
  /// tree — the synthetic fields the rollup injects onto parent
  /// rows, so the schema-aware resolver must treat them as known.
  static Set<String> _publishedTotalNames(DetailScope scope) {
    final Set<String> names = <String>{};
    void walk(DetailScope s) {
      for (final ScopeNode node in s.children) {
        if (node is! NestedScope) continue;
        for (final ScopeTotal t in node.scope.totals) {
          names.add(t.name);
        }
        walk(node.scope);
      }
    }

    walk(scope);
    return names;
  }

  /// Rebuilds the immutable [row] with [extras] published-total
  /// fields appended and each [replaced] nested collection swapped for its
  /// augmented child rows. A replaced collection's [FieldDef] is re-typed to the
  /// augmented child schema (which now includes deeper published-total names) so
  /// `childRowsOf`'s re-projection preserves them; a published total's
  /// [JetValue] is stored directly (it round-trips unchanged through
  /// `JetValue.from`). A total that shadows an existing field overwrites its
  /// value (the computed total wins) without duplicating the schema entry.
  static DataRow _augmentRow(DataRow row, Map<String, JetValue> extras,
      Map<String, List<DataRow>> replaced) {
    final List<FieldDef> fields = <FieldDef>[
      for (final FieldDef f in row.fields)
        if (replaced.containsKey(f.name) && replaced[f.name]!.isNotEmpty)
          FieldDef(f.name,
              type: f.type,
              description: f.description,
              fields: replaced[f.name]!.first.fields)
        else
          f,
      for (final String name in extras.keys)
        if (!row.hasField(name)) FieldDef(name, type: JetFieldType.double),
    ];
    final Map<String, Object?> values = <String, Object?>{
      for (final FieldDef f in row.fields) f.name: row.field(f.name),
      for (final MapEntry<String, List<DataRow>> e in replaced.entries)
        e.key: <Map<String, Object?>>[
          for (final DataRow cr in e.value)
            <String, Object?>{
              for (final FieldDef cf in cr.fields) cf.name: cr.field(cf.name),
            },
        ],
      for (final MapEntry<String, JetValue> e in extras.entries) e.key: e.value,
    };
    return DataRow(fields: fields, values: values);
  }
}

/// A filled group header that still lacks its group's totals: where it is in the
/// band list, the row that opened the group, and that row's place in the
/// diagnostics.
class _OpenHeader {
  _OpenHeader({required this.index, required this.row, required this.mark});

  final int index;
  final DataRow? row;
  final RowMark mark;
}

/// What a nested list prints beside its records, read once from the definition:
/// its own [footer], and its [groups] with the [levels] and parsed [keys] they
/// come from. All three lists are empty when no group has a band. A key that
/// does not parse is null: a constant, so its group never breaks.
class _NestedList {
  _NestedList({
    required this.footer,
    required this.levels,
    required this.keys,
    required this.groups,
  });

  final PreparedFooter? footer;
  final List<GroupLevel> levels;
  final List<Expression?> keys;
  final List<PreparedGroup> groups;
}

/// The groups of a nested [list] over the [rows] of one parent record.
class _NestedRuns {
  _NestedRuns(this.list, this.rows, this.opened, this.vars)
      : totals = List<Map<String, JetValue>?>.filled(list.levels.length, null),
        open = List<_OpenNestedGroup?>.filled(list.levels.length, null);

  final _NestedList list;
  final List<DataRow> rows;

  /// Per record, the outermost level that opens there ([GroupBreaks.advance]).
  final List<int> opened;

  /// The report's variables, which do not change within a list.
  final Map<String, JetValue> vars;

  /// Per level, the variables and totals its open group's bands read.
  final List<Map<String, JetValue>?> totals;

  /// Per level, its open group, when that printed a header.
  final List<_OpenNestedGroup?> open;
}

/// A [NestedGroupSpan] in the making: its end is not known when it opens, and a
/// crosstab can still be inserted before it.
class _OpenNestedGroup {
  _OpenNestedGroup(this.level, this.start,
      {required this.hasInner, required this.pageStart});

  final GroupLevel level;
  int start;
  late int end;
  final bool hasInner;
  int? pageStart;

  /// Moves the span when [count] bands are inserted at [at].
  void shiftForInsertion(int at, int count) {
    if (start < at) return;
    start += count;
    end += count;
    final int? page = pageStart;
    if (page != null) pageStart = page + count;
  }
}

/// A page-furniture aggregate during the fill: which scope's rows feed it, and
/// what they have fed so far.
class _PageTrack {
  _PageTrack(this.aggregate, DetailScope root, {required JetValue fallback})
      : track = PageTotalTrack(
            calculation: aggregate.calculation,
            fallback: aggregate.ambiguous ? fallback : null),
        inputs = VariableAccumulator(aggregate.calculation) {
    final List<DetailScope> printed = _printedAlong(root, aggregate.path);
    scopeId = printed.isEmpty ? null : printed.last.id;
    pathBelowScope = aggregate.path.sublist(printed.length);
  }

  final PageAggregate aggregate;
  final PageTotalTrack track;

  /// Sees every input, and is read only for what it had to skip.
  final VariableAccumulator inputs;

  /// The id of the nested scope whose rows feed this, or null for main rows.
  late final String? scopeId;

  /// The collections still to descend from one of those rows: not empty when
  /// the report does not print the operand's own list.
  late final List<String> pathBelowScope;

  /// The nested scopes that print the collections along [path], as far down as
  /// any does. The first wins when two print the same list, so that no row
  /// counts twice.
  static List<DetailScope> _printedAlong(DetailScope scope, List<String> path) {
    List<DetailScope> longest = const <DetailScope>[];
    if (path.isEmpty) return longest;
    for (final ScopeNode node in scope.children) {
      if (node is! NestedScope || node.scope.collectionField != path.first) {
        continue;
      }
      final List<DetailScope> found = <DetailScope>[
        node.scope,
        ..._printedAlong(node.scope, path.sublist(1)),
      ];
      if (found.length > longest.length) longest = found;
    }
    return longest;
  }
}
