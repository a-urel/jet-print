# Public API friction

Places where the published surface made a consumer's job harder than it needed
to be. Each entry is a concrete thing someone had to work around while building
against `package:jet_print/jet_print.dart` alone — no `src/` imports, no
internal test helpers.

This list exists because [`decisions/0001`](decisions/0001-publish-0-1-0-as-a-preview.md)
chose to publish a preview precisely so the API would be used from outside
before it is frozen. It is the main input to the P4 freeze review in
[`roadmap.md`](roadmap.md): an export that survives 1.0 only because nobody has
tried to use it is not a considered decision. Nothing here is a commitment to
change anything.

## Where these came from

Two consumers, both written on 2026-09-21 inside this repository against the
barrel alone, and neither merged — both survive at `ca73f81`, the head of the
deleted branch `docs/p0-decisions`, kept by the tag `archive/p0-decisions`:

- a minimal example app over five lines of literal data. `main` has since
  gained its own, different `example/` in `e901735`;
- a stand-in pilot: a Turkish trial balance over 68 accounts and 352 balanced
  journal entries, running to four or five pages. It was never compiled.

Neither is a stranger to the codebase, and neither is a real product. A
consumer written by someone who has just read the source cannot report the
friction of not knowing where to look, and synthetic data takes the shape the
engine already handles. This list is a floor on the friction a real embed would
find, not a measure of it.

Worth stating before the complaints, because it is the more surprising result:
**the pilot precomputes no total in Dart.** Multi-level grouping, two levels of
aggregate, group keys derived with `SUBSTRING` off the account code,
`keepTogether`, header reprinting and lazy pagination all carried the hardest
report available to give them. The findings below are at the edges. The core
held.

## Blocking for an accounting consumer

1. **Money is a `double`, so a trial balance did not foot to zero.** *Fixed*
   in [#95](https://github.com/a-urel/jet-print/issues/95) where it showed,
   and the `double` *accepted* for 1.0. `JetNumber` wraps a `double` and every
   accumulator folds in double
   arithmetic. A balance whose columns ought to sum to exactly zero comes out
   around `-6e-8`, and `#,##0.00` renders that as `-0,00` in the grand total —
   the first cell any accountant looks at. The pilot only avoids it by holding
   every amount as a whole number of quarter-lira, because quarters are exact
   in binary; real books cannot choose their own amounts. A decimal-backed
   value, or at minimum a documented rounding policy on aggregates, removes it.

   The sign was the symptom, so formatting now prints a value that rounds to
   zero at the pattern's precision as zero: `-0,00` becomes `0,00`, and a
   negative subpattern's `(0,00)` becomes `0,00`. Every number pattern goes
   through one formatter, so `FORMAT` and the `format` property agree. A
   decimal type would have changed `JetNumber.value` and every function, and
   run markedly slower on the web; compensated summation would have moved the
   low bits of every total. Neither was worth it for a drift that the format
   already rounds away. Comparisons still see the raw double, which the
   `JetNumber` dartdoc says, with the `ROUND` workaround.
   `test/rendering/engine/zero_total_sign_test.dart` foots a column to `0,00`.
   *`src/expression/format/apply_jet_format.dart` → `_formatNumber`;
   `src/expression/value.dart` → `JetNumber`.*

2. **`PageFurniture.columnHeader` was public, exported, and drew nothing.**
   *Fixed* in `2.0.0`
   ([`0014`](decisions/0014-column-and-background-bands.md)): all three reserved
   bands print. For `1.0`, [#96](https://github.com/a-urel/jet-print/issues/96)
   had settled it by rejecting them in `validate`, and the rest of this entry
   records that state. Repeating column captions on every page is the
   defining requirement of a tabular multi-page report. The slot exists,
   `BandType.columnHeader` and `columnFooter` exist, both are exported, and the
   layouter does not lay them out; each one present records an *info*
   diagnostic. The only working route is `pageHeader`, which is record-blind,
   so the captions can never be data-driven. A consumer discovered this at
   render time by going looking for a diagnostic, rather than from a compile
   error or a dartdoc.

   The three reserved slots, `columnHeader`, `columnFooter` and `background`,
   stay in the API and the schema, and `validate` now reports a band in any of
   them as an error (I10). That is what keeps a later implementation additive:
   [`0004`](decisions/0004-what-1-0-must-settle.md) promises output only for
   definitions `validate` accepts, and accepting what it rejected is not
   breaking. Implementing them now would have bought little, since in a
   single-column report a column header is a second page header; its point is
   multi-column pages, which do not exist yet. Removing them would have broken
   the API for the same freedom.
   *`src/domain/report_definition.dart` → `PageFurniture.columnHeader`,
   `.columnFooter`, `.background`.*

3. **A per-page subtotal cannot be expressed.** A Turkish mizan running to
   several pages carries *nakli yekûn* — carried forward at the foot of each
   page, brought forward at the head of the next. Page chrome is evaluated
   against a context whose field resolution always returns null and whose
   variables are only `PAGE_NUMBER` and `PAGE_COUNT`; report variables are not
   visible to chrome; and `columnFooter` is the slot that would carry it (see
   entry 2). The pilot dropped the requirement rather than fake it.
   *`src/rendering/layout/page_eval_context.dart`;
   `src/rendering/fill/page_variables.dart` → `kPageScopedVariables`.*

   **Triage** ([`0004`](decisions/0004-what-1-0-must-settle.md)): *after 1.0,
   additive*. A carried total is something chrome cannot express today. How it
   is carried depends on how entry 2 is settled.

   **Settled in 2.0.0** ([`0011`](decisions/0011-page-totals-and-carried-forward.md)):
   an aggregate in a page header or footer totals its page, and `CARRIED(…)` and
   `BROUGHT(…)` carry it forward. The paragraph above describes 1.x.

4. **A group header cannot carry its own group's total.** Validation makes a
   top-level aggregate in a group header an error, and aggregate expansion
   rewrites only the summary band and root group footers. So the most common
   trial-balance layout — the main-account line showing its four totals with
   sub-accounts indented beneath — is not expressible; totals must follow the
   detail, not head it.
   *`src/domain/report_validation.dart` → `aggregateBand(g.header, supported:
   false)`; `src/expression/aggregate/aggregate_synthesizer.dart` →
   `expandAggregates`.*

   **Triage** ([`0004`](decisions/0004-what-1-0-must-settle.md)): *after 1.0,
   additive*. Validation rejects an aggregate in a group header today, and
   0004's output promise covers only definitions `validate` accepts, so allowing
   it later changes no covered output.

   **Settled in 2.0.0** ([`0012`](decisions/0012-totals-in-a-group-header.md)):
   an aggregate in a root group header is that group's total. The paragraphs
   above describe 1.x.

## Wrong output rather than an error

5. **There is no sort, and an unsorted source failed silently.** *Fixed* in
   the P4 freeze review, by documentation and a warning. A group level breaks
   when its key differs from the previous row's, so a ledger not already
   ordered by account code prints the same class heading five times, and
   nothing said so. Nothing in `ReportDefinition` can express an ordering.
   "Group by X implies already sorted by X" is a defensible design for a report
   engine, and it stays the design; what was wrong was that it was
   undocumented and its failure mode was a plausible-looking wrong report.

   `GroupLevel.key`'s dartdoc now states the rule, and render warns, once per
   group level, the first time a key value comes back within one instance of
   its parent group, naming the group and the key. It had to be settled before
   1.0, because adding that warning later would have changed what a render
   reports. A sort remains *after 1.0, additive*.
   `test/rendering/engine/unsorted_group_key_test.dart` pins it.
   *`src/domain/group_level.dart` → `GroupLevel.key`;
   `src/expression/aggregate/variable_calculator.dart` → `reappearedGroup`.*

6. **`validate()` warned about the natural way to write a derived total.**
   *Fixed* by counting, in the summary band, only the fields an element reads
   outside every aggregate call. `SUM($F{borc}) - SUM($F{alacak})` in a summary
   band drew two record-blind-field warnings, though those are aggregate
   operands and the synthesizer folds them correctly: the exemption fired only
   when the aggregate was the *whole* expression, while the synthesizer lifts an
   aggregate from inside surrounding arithmetic or a scalar call. The two now
   agree. In other record-blind bands an aggregate is not computed, so its
   operand still warns. It was settled before entry 11, as its triage asked.
   *`src/domain/report_validation.dart` → `_recordFieldRefs`;
   `src/expression/aggregate/aggregate_functions.dart` →
   `fieldRefsOutsideAggregates`.*

7. **`UPPER` and `LOWER` were locale-blind, and wrong in Turkish.** *Fixed*
   in [#97](https://github.com/a-urel/jet-print/issues/97), by following the
   render locale. They used Dart's `toUpperCase`/`toLowerCase`, which map
   `i`→`I` and `I`→`i`; Turkish needs `i`→`İ` and `I`→`ı`. `UPPER` on "Kısa
   Vadeli Yabancı Kaynaklar" yielded "KISA VADELI" — a spelling error in the
   report's own language. The engine already took a per-render locale that
   number formatting honoured; the case functions never saw it. They now case
   by `Intl.getCurrentLocale()`, which the engine scopes to
   `RenderOptions.locale` exactly as it does for `FORMAT`, so under `tr` or `az`
   the dotted and dotless `i` keep their dots and every other locale is
   unchanged. Settled before 1.0, as
   [`0004`](decisions/0004-what-1-0-must-settle.md) required, because it
   changes the output of every Turkish report that uppercases an `i`.
   `test/expression/functions/string_functions_test.dart` and
   `test/rendering/engine/render_locale_test.dart` pin it.
   *`src/expression/functions/string_functions.dart` → `_upper`, `_lower`.*

## Correctness of the published contract

8. **The README Quickstart did not compile.** *Fixed.* `TextElement` declares
   `required this.text` and the sample omitted it — a hard compile error in the
   first code a stranger reads. `e901735` fixed the sample, and
   `test/readme_snippets_test.dart` now requires every Dart block in the package
   README to be an excerpt of a file under `example/`, which the analyser
   compiles and the example tests run.

9. **`JetReportPreview` requires a `shadcn_ui` ancestor and says so nowhere.**
   *Fixed* in `158eefa`, by documentation. It calls `ShadTheme.of(context)`, so
   a host wrapping it in `MaterialApp` fails at runtime rather than at compile
   time. Both consumers had to take a direct dependency on a pre-1.0
   third-party UI package for the sole purpose of showing a read-only page
   viewer. The widget's dartdoc now has a *Host requirements* paragraph, and
   the README Quickstart shows the `ShadApp` wrapper from
   `example/jet_print_example.dart` and says that a `ShadTheme` inside a
   `MaterialApp` also works. `test/designer/preview/jet_report_preview_test.dart`,
   *host requirements*, pins both halves of that claim. The requirement itself
   stands: a host still depends on `shadcn_ui` to show the preview. The P4
   freeze review accepted that for 1.0. A theme wrapper that lifted it would
   be a new export, so it remains a known cost.

10. **A stored report could not be operated over a database, though it could be
    saved and loaded.** *Fixed*, in `2.0.0`. `JetReportFormat` is exported and
    does the round trip;
    the playground uses it through the barrel and reaches into no internals. But
    the schema version constant was not exported (since `c4a7f8d` it is, as
    `JetReportFormat.schemaVersion`), and every decode failure
    arrived as one exception type carrying one English string — so a consumer
    could not tell "written by a newer build" from "corrupt row" except by
    substring-matching a sentence. (Malformed documents raising `TypeError` or
    `FormatException` instead of that type was a third gap; `7535890` closed it,
    for #60.) [`serialization-gap.md`](serialization-gap.md) has the full
    analysis, which recommended P3 rather than holding the freeze; the P4
    freeze review recorded it as a known cost instead.

    A decode failure is now one of two subtypes of `ReportFormatException`:
    `NewerReportVersionException`, with `documentVersion` and
    `supportedVersion`, or `MalformedReportException`. Existing `catch` clauses
    still catch both, and the messages are unchanged.
    `test/domain/serialization/malformed_input_test.dart` checks that nothing
    is thrown as the bare supertype.
    *`src/domain/serialization/report_format_exception.dart`.*

11. **`validate()` is opt-in, and the render path never calls it.** *Accepted*
    in [#98](https://github.com/a-urel/jet-print/issues/98) as the 1.0
    behaviour; the missing helper is *fixed*. A host that builds a definition
    in code ships a mis-slotted band silently. There was also a `hasErrors`
    helper on the render-time diagnostics carrier and none on the author-time
    one, so both consumers hand-rolled the same severity predicate for the
    author-time half of an identical question.

    Render keeps not validating. [`0004`](decisions/0004-what-1-0-must-settle.md)
    promises stable output only for definitions `validate` accepts, so
    validation can gain a check after 1.0 without changing any render; merging
    its findings into render diagnostics would make every such check a
    breaking change. `JetReportEngine` now says so in its dartdoc. The
    `DiagnosticQueries` extension gives any `Iterable<Diagnostic>` the same
    `hasErrors`, so the host's check is `validate(definition).hasErrors`.
    `test/rendering/engine/render_does_not_validate_test.dart` pins the
    default, and `test/domain/diagnostic_test.dart` the helper.
    *`src/rendering/engine/jet_report_engine.dart` → `JetReportEngine`;
    `src/domain/diagnostic.dart` → `DiagnosticQueries.hasErrors`.*

12. **One schema, three incompatible spellings.** A consumer needs
    `List<FieldDef>` for the in-memory data source, a `JetDataSchema` for
    `validate`, and a `Set<String>` for `RenderOptions.knownFields`. The data
    source exposes the first; there is no conversion to either of the others, so
    the host writes both. The minimal consumer needed two of the three; the
    pilot needed all three at once. Without the wiring, a mistyped field name
    rendered empty instead of `#ERROR` — the silent option was the default.

    The default is *fixed* in
    [#99](https://github.com/a-urel/jet-print/issues/99): left null,
    `knownFields` is derived from a data source that declares an explicit
    schema (object and paged sources always, in-memory and JSON sources when
    given `fields:`), so the `Set<String>` spelling is no longer needed for
    them. An inferred schema still derives nothing, since inference cannot tell
    a typo from an optional key absent from one batch.
    *`src/data/declared_schema.dart` → `declaredFieldNames`.*

    **Triage** ([`0004`](decisions/0004-what-1-0-must-settle.md)): the default
    was *before 1.0* and is settled; what remains, conversions between
    `List<FieldDef>` and `JetDataSchema`, is *after 1.0, additive*.

## Ergonomics

13. **A group key has no label reachable from an expression.** *Settled* since,
    in `2.0.0`, by [`0009`](decisions/0009-hosts-may-register-expression-functions.md),
    without a new name in the expression language. `GroupLevel.name`
    is display-only and no expression can read it; a header or footer can only
    read fields off a row. To print "3 — Kısa Vadeli Yabancı Kaynaklar" the host
    had to denormalise the class and account names onto all 68 rows, where they
    repeated a 6-entry and a 39-entry lookup. Now the host passes the lookup as
    a function, and the header prints
    `$F{class} + " — " + CLASSNAME($F{class})`, where the class is a text field.
    A variable for the group's name would not have helped: the name belongs to
    the level ("Class") and is the same for every group. A label expression on `GroupLevel` would need a schema
    field and a reserved name, and the host would still supply the lookup.
    *`test/rendering/engine/host_functions_test.dart`.*

14. **`GroupLevel` had both an `id` and a `name`, and which one was the
    reference depended where you stood.** *Fixed* in
    [#100](https://github.com/a-urel/jet-print/issues/100), by making the id the
    only key. The dartdoc said `name` was "display label only (no longer the
    reference key)", but the filler keyed header and footer bands by name, the
    aggregate synthesizer wrote names into the variables it synthesised, and a
    private step translated a variable's `resetGroup` id back to a name. So
    names had to be unique, `resetGroup` resolved against either field, and
    both consumers set `id == name` to stay out of it. Now the filler, the
    layouter, the synthesizer and the crosstab splice all key a group by id;
    `resetGroup` must be an id; a repeated name is not an error, and renaming a
    group changes nothing the report prints unless a print callback reads the
    name, which is still what `ElementPrintContext.bandName` and diagnostics
    show.
    *`src/rendering/fill/report_filler.dart`;
    `src/domain/report_validation.dart` → I2, retired.*

15. **`text` was required even when `expression` is non-null.** *Fixed*, in
    `2.0.0`: an element with an `expression` can leave `text` out, and it is
    then empty. Thirty of the pilot's thirty-six text elements carried both, and
    every render discarded every placeholder. The house idiom was to repeat the
    field name, which reads as duplication to anyone who has not been told why.
    An element with neither is a mistake the compiler used to catch; an
    assertion catches it now.
    *`src/domain/elements/text_element.dart` → `TextElement`.*

16. **The smallest report was five nested constructors.** *Fixed*, in `2.0.0`,
    by `ReportDefinition.singleBand`. It was `ReportDefinition` → `ReportBody` →
    `DetailScope` → `BandNode` → `Band`, by hand, before a single element.
    `test/support/report_builders.dart` had exactly the helper a consumer wants
    and it was not public. The factory covers that one shape and no more: a
    title, a group or a page footer still means writing the tree, where each
    level says something. It cannot be `const`, because a constant constructor
    cannot build a list around its arguments.
    *`src/domain/report_definition.dart` → `ReportDefinition.singleBand`.*

17. **`$V{PAGE_NUMBER}` and `$V{PAGE_COUNT}` were magic strings.** *Fixed*, in
    `2.0.0`, by constants: `JetPageVariables.pageNumber` and
    `JetPageVariables.pageCount`, which the library itself reads. They were
    documented in
    prose, with no exported constants and no helper for the "Page N of M" footer
    nearly every report wants — both consumers spelled the concatenation by hand.
    They are also legal only in page and column header/footer bands, a rule enforced
    at fill time by a diagnostic rather than by any type.

    **Triage** ([`0004`](decisions/0004-what-1-0-must-settle.md)): *after 1.0,
    additive*. The constants are in; a page-footer helper would be one more
    export and remains a known cost. The band rule stays as it is.
    *`src/rendering/fill/page_variables.dart` → `JetPageVariables`.*

18. **A format pattern and the locale that interprets it lived in different
    files, with no cross-reference.** *Fixed* in the P4 freeze review, by
    documentation. `TextElement.format` said "an ICU number/date pattern" and
    did not say the grouping and decimal symbols come from
    `RenderOptions.locale`. `#,##0.00` reads as comma-thousands and renders as
    dot-thousands under `tr`: correct, and surprising. The dartdoc now says the
    symbols are placeholders the locale fills, with that example, and that
    the `FORMAT` function reads the same locale. Since `2.0.0` the string itself
    need not be repeated in every consumer: `JetFormatPatterns.decimal` is `#,##0.00`, which the pilot used, and
    `JetFormatPatterns.currency` is `¤#,##0.00`. The designer's *Decimal* and
    *Currency* presets read the same constants.
    *`src/domain/elements/text_element.dart` → `TextElement.format`;
    `src/domain/format_patterns.dart` → `JetFormatPatterns`.*

19. **`onExportPdf` was a `VoidCallback` while `toPdf` is async.** *Fixed* in
    [#101](https://github.com/a-urel/jet-print/issues/101). The assignment
    compiled silently because `void` is a top type, so there was no diagnostic
    at all: no progress state to drive, nowhere for the widget to catch a
    failure. The workspace variant at least received the report; the preview's
    received nothing, so the callback had to close over it. Both widgets now
    take a `RenderedReportCallback`, `FutureOr<void> Function(RenderedReport)`:
    the preview disables a button while its Future runs and routes a failure to
    a new `JetReportPreview.onError`, which the workspace feeds from its own
    `onError`. That is the designer's convention for host callbacks, now one
    function, `runHostCallback`, for both.
    *`src/designer/preview/jet_report_preview.dart` → `RenderedReportCallback`;
    `src/designer/host_callback.dart` → `runHostCallback`.*

20. **`RenderedReport.fonts` was public but its type is not exported.**
    *Fixed* in [#102](https://github.com/a-urel/jet-print/issues/102), by
    hiding it. `FontRegistry` describes itself as internal, so a consumer could
    not name the type of a field on a public class, yet could call every member
    of it through the field. The field is now private and the constructor no
    longer takes a registry; the engine, preview, exporter and printer reach it
    through `fontsOf` and `renderedReportWithFonts`, which the barrel does not
    export. `test/public_api_test.dart` pins the field's absence, and
    `test/architecture/exported_member_type_test.dart` stops any public member
    of an exported type from exposing an unexported one without a written
    reason — which is how entry 22 was found.
    *`src/rendering/engine/rendered_report.dart` → `fontsOf`.*

## Documentation

21. **Nothing public said where an aggregate may go.** *Fixed* in the P4
    freeze review, in the package README. The five recipes in
    [`README.md`](README.md) cover neither grouping nor subtotals nor
    aggregates; the only guidance was one section of
    [`02-binding-data.md`](02-binding-data.md), written from inside the engine
    and naming private files. The two facts the pilot actually needed were
    stated nowhere a consumer can reach, and both had to be read out of the
    synthesizer: that an aggregate nested inside arithmetic still lifts, and
    that an aggregate over a compound operand is a legal single-argument
    aggregate. The package README's *Bind your data* now names the three
    bands that compute an aggregate, says both facts with examples, and says
    what `validate` does with one anywhere else.
    *`packages/jet_print/README.md` → Bind your data.*

## Found since

Entries found after the two consumers, by a test rather than by building
against the barrel.

22. **`RenderedPage.frame` and `JetReportDesignerController.activeGuides`
    exposed unexported types.** *Fixed* in
    [#105](https://github.com/a-urel/jet-print/issues/105), by hiding both, as
    entry 20 was. The guard added for entry 20 found them on its first run.
    `frame` was a `PageFrame`, the display list every painter and exporter
    reads; neither it nor its primitives are exported, yet
    `pageAt(i).frame.primitives` was walkable, and the playground's
    rendered-example tests walked it with a `src/` import for the primitive
    types. `activeGuides` was a `List<SnapGuide>`, the snap guides the canvas
    overlay draws mid-drag. Exporting the frame would have frozen the whole IR
    at 1.0 for no host use that
    [`0002`](decisions/0002-extension-seam-closed-for-1-0.md) leaves open, so
    the field is private and the engine's readers use `frameOf`; the guides
    are read through `activeGuidesOf`. The barrel exports neither. Tests that
    inspect primitives were already white-box and import `frameOf` the same
    way. A public inspection API, text extraction for instance, would only
    add surface, so it can follow 1.0.
    *`src/rendering/engine/rendered_report.dart` → `frameOf`;
    `src/designer/controller/jet_report_designer_controller.dart` →
    `activeGuidesOf`.*

## The freeze review

Done on 2026-10-12, in P4. Every entry has one of three verdicts:

- **Fixed:** the friction is gone.
- **Accepted:** the behaviour stays for 1.0 and is documented as the
  behaviour.
- **Known cost:** the fix is additive under
  [`0004`](decisions/0004-what-1-0-must-settle.md), so it can land in any
  `1.x` minor release without breaking a host. No release is promised for it.

No entry is left without a verdict.

| Entry | Verdict | Settled by |
|---|---|---|
| 1 — money is a `double` | Fixed where it showed (the `-0,00` sign); the `double` accepted | [#95](https://github.com/a-urel/jet-print/issues/95) |
| 2 — reserved furniture slots drew nothing | Fixed in 2.0.0: all three print | [`0014`](decisions/0014-column-and-background-bands.md) |
| 3 — no per-page carried subtotal | Fixed in 2.0.0: page totals, `CARRIED` and `BROUGHT` | [`0011`](decisions/0011-page-totals-and-carried-forward.md) |
| 4 — no total in a group header | Fixed in 2.0.0 | [`0012`](decisions/0012-totals-in-a-group-header.md) |
| 5 — unsorted source failed silently | Fixed: documented, and render warns | this review |
| 6 — false warning on an aggregate in arithmetic | Fixed | entry 6 above |
| 7 — `UPPER`/`LOWER` locale-blind | Fixed | [#97](https://github.com/a-urel/jet-print/issues/97) |
| 8 — README Quickstart did not compile | Fixed | `e901735` |
| 9 — the preview needs a `shadcn_ui` ancestor | Accepted and documented; a theme wrapper would be a known cost | documented in `158eefa`, accepted in this review |
| 10 — decode failures indistinguishable | Fixed since, in `2.0.0`: exception subtypes | entry 10 above |
| 11 — render does not validate | Accepted; `hasErrors` added | [#98](https://github.com/a-urel/jet-print/issues/98) |
| 12 — three spellings of one schema | Default fixed; conversions a known cost | [#99](https://github.com/a-urel/jet-print/issues/99) |
| 13 — no group label in expressions | Settled since, in `2.0.0`: a host function looks it up; no new name | [`0009`](decisions/0009-hosts-may-register-expression-functions.md), entry 13 above |
| 14 — `GroupLevel` id against name | Fixed | [#100](https://github.com/a-urel/jet-print/issues/100) |
| 15 — `text` required beside `expression` | Fixed since, in `2.0.0` | entry 15 above |
| 16 — five constructors for the smallest report | Fixed since, in `2.0.0`: `ReportDefinition.singleBand` | entry 16 above |
| 17 — page variables are magic strings | Fixed since, in `2.0.0`: constants; a footer helper a known cost | entry 17 above |
| 18 — format pattern and locale apart | Fixed by documentation; money patterns since, in `2.0.0` | this review, entry 18 above |
| 19 — `onExportPdf` was a `VoidCallback` | Fixed | [#101](https://github.com/a-urel/jet-print/issues/101) |
| 20 — `RenderedReport.fonts` exposed an unexported type | Fixed | [#102](https://github.com/a-urel/jet-print/issues/102) |
| 21 — nothing public on where an aggregate goes | Fixed by documentation | this review |
| 22 — `frame` and `activeGuides` exposed unexported types | Fixed | [#105](https://github.com/a-urel/jet-print/issues/105) |

## How to use this list

The freeze review above has been held, so this section now says how the list
is kept rather than how to review it. A new entry needs a verdict before the
release that would freeze it: fixed, accepted and documented, or a known cost
whose fix is additive. An entry that is neither fixed nor deliberately accepted
is the thing 1.0 is supposed to stop happening.

Entries 1 to 4 deserve deciding earlier than that. They are not ergonomics —
they are an accounting library that cannot foot a column to zero, two public
slots that draw nothing, and a layout every trial balance in the country uses.
None of them is a small change, and all of them are cheaper before a semver
promise than after.

Since [`decisions/0004`](decisions/0004-what-1-0-must-settle.md), each open
entry carries a **Triage** line saying when it has to be decided. *Before 1.0*
means a fix after the freeze would change the Dart surface, the output of an
existing report, or a default, and so would need a major version; P3 is met
when every such entry is fixed or deliberately accepted. *After 1.0, additive*
means the fix only adds something. *P3, documentation* or *defect fix* means it
is small enough to close now and blocks nothing. Of entries 1 to 4, only 1 and
2 block the freeze: 3 and 4 add what cannot be expressed today, however soon an
accounting consumer wants them.
