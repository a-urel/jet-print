# 0012 — A group header can show its own group's totals

**Status:** Accepted — 2027-01-02

## Context

A trial balance prints the main account with its totals, then the sub-accounts.
`jet_print` cannot express that ([`../api-friction.md`](../api-friction.md),
entry 4): `validate` rejects `SUM($F{debit})` in a group header, and
`expandAggregates` and `liftDescendantAggregates`
(`src/expression/aggregate/aggregate_synthesizer.dart`) rewrite only the summary
and the root group footers.

The header is filled on the group's first row, and the total is known only after
its last. But no page exists yet at that point: `ReportFiller` runs to the end
of the data and keeps every band in a list, and `ReportLayouter` measures and
paginates only then. So a filled header can still be completed.

What a header aggregate prints today, in 1.1.0 and on `main` alike:

| Text in the header | `validate` | Prints |
|---|---|---|
| `SUM($F{b})`, `AVG`, `COUNT` | error | `!ERR` |
| `MAX($F{b})`, `MIN` | error | the **first row's** value, no diagnostic |
| `SUM($F{b}) + 500` | accepted | `!ERR` |
| `ROUND(MAX($F{b}), 2)` | accepted | the **first row's** value, no diagnostic |

`MIN` and `MAX` are also scalar functions, which is why they do not fail. The
last two rows pass because `aggregateBand` looks only at the outermost call.

## Decision

1. **An inline aggregate in a root group header is the total of that group**,
   the same number the same text gives in that group's footer. All five
   aggregates work, over a master field or a field of a nested collection,
   alone or inside arithmetic, `FORMAT` or another function.

2. **The filler completes the header when the group ends.** On the first row it
   adds the header band as now, but leaves the text elements that contain an
   aggregate unresolved and remembers the band's index, its row and its variable
   values. When the group breaks, or the data ends, it resolves those elements
   with the finished totals and replaces the band at that index. The totals are
   the accumulators a footer already uses. There is no second fold.

3. **Everything else in the header keeps its first-row meaning.** `$F{…}` reads
   the first row. `$V{…}` of a declared variable is still its value on the first
   row, as it prints today, also beside an aggregate in one expression.

4. **A report with an aggregate in a root group header is written at schema
   version 4**, and this ships in 2.0.0. See *Older builds*.

## What it costs

A prototype of point 2, compiled ahead of time, filled 100,000 rows from a
`JetPagedDataSource` with pages of 250 (median of five fills, measured four
times, on a Linux container):

| | Totals in the footer, as today | Same totals in the header |
|---|---|---|
| 10,000 groups of 10 rows | 661–691 ms | 674–729 ms |
| one group of 100,000 rows | 510–562 ms | 520–610 ms |

The medians overlap and no consistent difference shows. Peak memory was
214–273 MB for both. Extra state is one remembered header per open group level, whatever the
number of rows. The source is opened once and read once: 401 page fetches in
both cases, and a source that throws on a second `open` still renders.

## How it meets the rest

Each line was checked with the prototype unless it says otherwise.

- **Nested groups.** Each level remembers its own header. An outer break ends the
  inner groups too. Outer and inner totals were both right.
- **`reprintHeaderOnEachPage`.** Every page repeats the whole group's total, not
  the rest of it: the layouter repeats the band it already measured.
- **`keepTogether` and a header that grows.** Nothing changes in the layouter.
  Heights are measured after the fill, so a total that wraps to two lines makes
  the header taller, and page breaks use that height.
- **Visibility.** `visible` is decided on the first row, as now, and a hidden
  header is never completed. An aggregate inside `visible` does not work in any
  band today, footers included: it gives `Unknown function "SUM"` and the band
  stays visible. This record leaves that as it is.
- **Crosstab.** One placed before the details is inserted at a saved index after
  the row loop, which would shift the remembered ones, so the last headers must
  be completed first. A crosstab's own headers are not touched.
- **`onElementPrint`.** It runs when a page is built, so it gets the finished text. The
  header's `variables` hold the total under its generated `__agg` name, as a
  footer's do.
- **Unsorted data.** A group that prints twice shows each run's own total, with
  today's warning.
- **Diagnostics.** A fault found while completing a header must name the header's
  row. The prototype named the row that ended the group. Setting
  `DiagnosticBudget.row` back is not enough, because that clears its memory of
  what it has already reported, so the budget needs a way to do this.

## Older builds

The JSON does not change shape: an aggregate is text inside `expression`. So
1.1.0 would open such a file at version 2 and print the table in *Context*,
where `MAX` shows a wrong number without a warning. Version 4 already means "1.x
would print this another way" (`kReportDefinitionRelease2SchemaVersion`,
[0008](0008-one-chart-look-from-2-0.md), [0010](0010-a-watermark-can-be-an-expression.md)),
and 1.x refuses it. `schemaVersionFor` gains one condition. No migration is
needed, and every other report keeps its version.

**After 2.0.0 is published, both halves get harder.** 2.0.0 would read version 4
and print the old output, so the feature would need version 5. And the two
accepted rows of the table are output that
[0004](0004-what-1-0-must-settle.md) protects, so changing them would need an
exception like [0006](0006-unmapped-glyph-pdf-fix-is-an-exception.md) or 3.0.

## Consequences

**The usual trial balance can be designed**, with no new property, function or
public name, and a total can be moved between header and footer unchanged.

**The main cost is a fill that is no longer append-only.** A band in the list can
be incomplete until its group ends, and later changes to `ReportFiller` must
respect that.

**Some reports change**: those with an aggregate in a group header, which print
`!ERR` or the first row's value today. The changelog must say so.

**`SUM($F{b})` and a declared sum variable differ in a header**: the first is the
group's total, the second the first row's value. The documentation must say so.

**1.x cannot open a report that uses this.**

## Alternatives rejected

- **Look ahead: hold a group's rows until it ends.** It gives the same result but
  keeps every row of the outermost group that has a total, in the worst case all
  100,000, beside the bands that are kept anyway.
- **Read the data twice.** `JetDataSource.open` promises a fresh cursor each
  time, but the engine opens a source once today. A second pass took 802 page
  fetches instead of 401, each of which may be a query, and live data may differ
  between the two passes.
- **Fill in the total after layout.** Heights and page breaks would already be
  fixed, so a total that wraps would overflow its band.
- **Resolve the whole header at the end of the group.** It would change what
  `$V{…}` prints in headers that `validate` accepts.
- **A new setting or function, such as "evaluate at group end".** An aggregate in
  a header has no other useful meaning, so the setting would only be one more
  thing to forget.
- **Let the host compute the totals.** It works today, and it is the work the
  report engine is there to do.

## Implementation steps

Each step starts with its failing tests.

1. **Synthesizer.** `_rewriteGroupFooter` also rewrites the header; both passes
   share it. Tests: the same aggregate in header and footer makes one variable;
   a header without one leaves the definition identical; a nested-collection
   operand is lifted; nested-scope group headers are not touched.
2. **Filler.** Point 2, with the diagnostic row. Tests: each line of *How it
   meets the rest*, equality with the footer for all five aggregates, `$V{…}`
   unchanged, an ambiguous operand, empty data, and a source that allows one
   `open`.
3. **Layout.** No code expected. Tests: reprint, `keepTogether` and a wrapping
   total, by page; one golden of a trial balance, made on CI's macOS version.
4. **`validate`.** `aggregateBand(g.header, supported: isRoot)`, and
   `checkOperands` for the root header. Its message and the I8 text name the
   header. Tests: the existing "in a group HEADER is an error" test turns
   around; an unknown or ambiguous operand is an error; a nested scope's group
   header is still one.
5. **File format.** `schemaVersionFor` returns 4. Tests: version 4 for a whole
   and a nested aggregate, unchanged for a header without one, and a version 2
   file with one still opens.
6. **Designer.** No code expected, by reading it: the fx dialog's `statusFor`
   does not look at the band and already accepts `SUM` in a header, and
   `descendantOperandNamesForBand` already offers the nested fields there. No
   panel shows `validate`'s errors. Tests: both for a header band, and an edit
   through the value field that previews the total.
7. **Documentation.** The package README's list of bands that compute an
   aggregate, `docs/02-binding-data.md`, `GroupLevel.header`, the changelog with
   the changed output, and `api-friction.md` entry 4. A playground sample.

## What this does not decide

- Aggregates in `visible`, such as hiding an account whose total is zero.
- A report-wide total in the title or a group header, such as a share of the
  grand total.
- Totals in a detail band or in the groups of a nested scope, which do not print.
- That `validate` misses a nested aggregate in a band that cannot compute one,
  and that the fx dialog calls any aggregate valid in every band.
- Carried-forward page totals, which are record 0011.
