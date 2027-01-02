# 0015 — The groups of a nested list print like the report's own

**Status:** Accepted — 2027-01-02

## Context

An order's lines grouped by VAT rate is a `DetailScope` with a `collectionField`
and `groups`. The model holds it, the file keeps it, and the designer creates it:
*Add group* in a list's "+" menu makes the group with its header band, and the
canvas shows it. The engine then prints nothing of it. `ReportFiller`,
`ReportLayouter`, `expandAggregates` and `validate` read only `body.root.groups`.

What happens today, from renders on `main` and, with the same result, on 1.1.0:

| In a nested list | `validate` | Prints |
|---|---|---|
| group header or footer | info: "not yet rendered" | nothing; render reports nothing |
| `SUM($F{amt})` in one | info and error | nothing |
| `SUM($F{amt}) + 1` in one | info only | nothing |
| `keepTogether`, `reprintHeaderOnEachPage`, `startNewPage` | info only | no effect |
| a variable whose `resetGroup` is the group | error | never resets |
| **two or more bands per record** | info: "not yet rendered" | **all of them, correctly** |
| `SUM($F{amt}) + 500` in the **list's own footer** | accepted | `!ERR` |
| `ROUND(MAX($F{amt}), 2)` there | accepted | `!ERR`, or **the order's own `amt`** when it has one, no diagnostic |

So several bands per record need no engine work: they print in authored order,
also across a page break, and page totals count the record once. Only the message
is wrong. The last two rows are a separate gap in `prepareNestedFooter`, which
recognizes an aggregate only when it is the whole expression.

## Decision

1. **A nested list's groups print as root groups do.** For each run of equal
   keys: header, the record's bands, footer. Levels nest, an outer break ends the
   inner groups, and the list's own footer follows the last group footer. An
   empty list prints nothing. A list inside a list can have groups too. The
   header reads the run's first record and the footer its last. The list's footer
   still reads the parent record.

2. **An aggregate in either band totals the group's run**, the same number in
   both: all five aggregates, over a field of the record or of a list below it,
   also inside arithmetic, `FORMAT` or another function. Two lists with the same
   field name are ambiguous, as elsewhere. An aggregate in `visible` still does
   not work.

3. **The header's total is computed before the header is added.** `completeHeader`
   ([0012](0012-totals-in-a-group-header.md)) does not carry over, and is not
   needed. It exists because the main rows are streamed. A nested list is already
   in memory as a value of its parent row, so the filler evaluates the keys of the
   whole list first, knows where each run ends, and folds it once for both bands.
   No band is ever incomplete.

4. **The list's own footer uses the same expansion**, which closes the gap in the
   last two rows of the table. Otherwise the same text would print a number in
   the group footer and `!ERR` in the list footer below it.

5. **Variables do not change.** A `ReportVariable` folds once per main row, so it
   has one value for the whole list, and `resetGroup` still names a root group.
   `validate` keeps its error and says why. Subtotals are written inline.

6. **The filler tells the layouter where each group begins and ends**, as band
   index ranges in `FilledReport`. A band stream alone does not say it: a group
   without a footer would stay open over the next order, and its header would
   reprint there. The ranges move with a crosstab inserted before them, as 0011's
   positions do. The three switches then mean:
   - `keepTogether`: the range moves to a fresh page when it fits one. The
     order's own bands above it do not move with it.
   - `reprintHeaderOnEachPage`: the header repeats, with the whole group's total,
     below any root group header that repeats, and never after the group ended.
   - `startNewPage`: every group after the first **of its list** starts a page.
     The break comes before the outermost group header that opens with it, so no
     header stays behind alone, and the first group stays under its order's
     heading. As at the root, the break stays at the inner header when its group
     has `keepTogether` and does not fit on one page with the outer header.

   All three need a printed header band, as at the root.

7. **A nested page break does not start a section.** The sections of
   [0011](0011-page-totals-and-carried-forward.md) point 5 begin only where a
   root group starts a page. A nested list lies inside one record, so an invoice
   with a page per VAT rate carries its total through, and its pages count "2 of
   5". Otherwise page totals need no new rule: a record belongs to the page of
   the first band it prints, and group bands add nothing.

8. **Unsorted data** prints a group once per run, each with its own total, with
   today's warning once per level. A key that returns in the next order is not a
   repeat. Nothing is sorted.

9. **`validate`** drops both "not yet rendered" messages, accepts aggregates in
   nested group bands, and checks their operands against the list's fields.

10. **It ships in 2.0.0, at schema version 4.** See below.

## Which reports change, and why 2.0.0

- **A report with a nested group that has a header or footer band** gains those
  bands, and its pages may break elsewhere. `validate` reports no error for it
  unless a band holds a bare aggregate, and the 1.x designer can make one.
- **A list footer with an aggregate inside a larger expression** prints the total.
- Nothing else. A list whose groups have no band is treated as ungrouped.

[0004](0004-what-1-0-must-settle.md) protects the output of every definition
`validate` accepts, so this needs a major version: **2.0.0, or else 3.0**.

The JSON shape does not change and no migration is needed. 1.1.0 opens such a
file and leaves the bands out without a word, which is what version 4 marks.
`schemaVersionFor` returns 4 for both cases above. An old report with a nested
group band is therefore saved at version 4, and 1.x refuses it. Once 2.0.0 is
published, the same change would need version 5.

**If 2.0.0 cannot wait**, one small change keeps the way open: make `validate`
report a nested group band as an error. Accepting later what validation rejects
is additive under 0004, so the rest could ship in a 2.x, at version 5.

## What was checked

A throwaway prototype (about 250 lines in four files) printed points 1 to 4
and 6 to 8, without the reporting of skipped values and not on roll paper. The
existing tests in `test/rendering`, `domain`, `expression`,
`data`, `designer/controller` and the playground passed with it unchanged; the
goldens and the designer's widget tests were not run.

50,000 lines, compiled ahead of time on a Linux container, median of seven, two
runs, in ms:

| Fill / layout | No group | Totals in the header | Header, footer, keep, reprint |
|---|---|---|---|
| one order, groups of 10 | 273–296 / 89–95 | 342–363 / 103–126 | 335–347 / 116–128 |
| one order, one group | 289–291 / 89–94 | 299–323 / 83–108 | 311–312 / 85–88 |
| 5,000 orders of 10, groups of 5 | 227–250 / 91–112 | 319 / 132–151 | 348–368 / 174–175 |

The cost follows the added bands. Without groups, `main` took 240–294 ms to fill
the same reports, so a report that does not use this pays nothing measurable.
Peak memory was 302–304 MB, against 303 MB on `main` without groups. Extra state
is one number per record of the list being printed, and one range per group.

## Consequences

**What the designer shows is what prints.** No new property, function or public
name is added.

**One rule for `startNewPage` at both levels.** In 1.x an inner root group breaks
before its own header and leaves the outer header alone at the foot of the page
before. 2.0.0 fixes that as well, in separate work.

**A report that is one record with everything in a nested list is one section.**
A page per nested group there does not restart its carried total.

**`ReportLayouter` tracks two kinds of group**: root groups by their bands, nested
ones by range.

**1.x cannot open a report that uses this**, or an old one with a nested group
band once 2.0.0 has saved it.

## Alternatives rejected

- **`completeHeader` for nested groups too.** One mechanism instead of two, and
  the same output, but it keeps bands incomplete and needs the diagnostics to go
  back in time, for a total that is already known.
- **Running a `VariableCalculator` over each list.** It would bring variables into
  lists, but they need a scope of their own in the model and the file, and every
  `$V{…}` would need a rule for which row it means.
- **Inferring a group's end in the layouter from the next band.** It works for
  root groups, which end only at another group band or the summary. After a
  nested group comes any band: the list's footer, another list, the next order.
- **A page break before the first group of every list too.** It would leave the
  order's heading on the page before.
- **Starting a section at a nested page break**, as a root group does. It would
  cut one invoice's carried total and page count into pieces.
- **Sorting or merging runs.** The report would print rows in an order the data
  does not have, and differ from root groups.
- **Removing nested groups, or leaving them as they are.** Hosts can turn the list
  into main rows, but then lose the order as a record, and the designer would
  still offer what does not print.

## Implementation steps

Each starts with its failing tests and leaves the suite green. Sizes are rough
lines of library code and tests. About 450 and 950 in all.

1. **Key breaks** (80 / 60). Move the break and repeated-key detection out of
   `VariableCalculator` into a class both can use. No output changes.
2. **List footer** (60 / 120). `prepareNestedFooter` expands aggregates anywhere
   in the expression, prepared once per list instead of once per parent row.
3. **Filler** (180 / 350). Points 1 to 3 and 8, and the ranges. Tests: header
   equals footer for all five aggregates, two levels, a list in a list, an
   ambiguous operand, skipped values reported, a hidden header, a crosstab first.
   `deferred_capability_inert_test.dart` turns around.
4. **Layouter** (60 / 200). The three switches, by page, with and without a
   footer, inside a root group that repeats, on roll paper, and page totals.
5. **`validate`** (40 / 120). Point 9. `deferred_capability_test.dart` turns
   around.
6. **File format** (20 / 60). Version 4 for the two cases, unchanged otherwise.
7. **Designer** (0 / 80). No code expected: a controller run made a nested group
   with both bands and the switches, and the fields of lower lists are offered.
   Tests: the "+" menu, the group switches and the preview of a nested total.
8. **Documentation.** `docs/02`, `03` and `06`, the README's list of aggregate
   bands, `DetailScope.groups`, `GroupLevel.header`, the changelog with the
   changed output, and a playground sample: an invoice with lines by VAT rate.
   Its golden has to be made on CI's macOS version.

## What this does not decide

- Variables, running totals or a `ScopeTotal` per nested group.
- Keeping the bands of one record together, or a header with its first record.
- Showing or adding a list's own footer in the designer, which it cannot do today.
- Starting a section at a nested group on purpose.
