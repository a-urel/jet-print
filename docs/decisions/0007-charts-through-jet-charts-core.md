# 0007 — Charts can be laid out by jet_charts_core, one chart at a time

**Status:** Accepted — 2026-12-15

## Context

`jet_print` lays out bar, line and pie charts itself, in
`src/rendering/elements/chart/chart_geometry.dart` and
`src/rendering/elements/renderers/chart_element_renderer.dart` →
`ChartElementRenderer`. The layout is simple: fixed gutters, 7 pt labels that
print over each other when they crowd, values rounded to whole numbers,
negative bars not drawn. The jet-office repository now has `jet_charts_core`, a
pure-Dart chart layout that handles all of these and is checked against Excel.
[`../jet-office-integration-analysis.md`](../jet-office-integration-analysis.md)
recommended using it.

Three facts shape how.

**The output would change.** With the same data, title, bars, axis range,
markers and pie size all move: both chart goldens change. Under
[0004](0004-what-1-0-must-settle.md) a change to the output of an existing
report needs a major version. The exception in
[0006](0006-unmapped-glyph-pdf-fix-is-an-exception.md) is for output nobody
asked for; a legible chart is not that.

**There is one paint path.** Canvas, preview, thumbnails, PNG and PDF replay the
same frame primitives. `jet_charts_flutter` has a ready widget, `JetChart`, with
its own painter and its own text measurer.

**`jet_print` is on pub.dev and the jet-office packages are not.** pub.dev
rejects a package that has a git dependency. `dart pub publish --dry-run` only
warns, so the rejection comes at upload.

## Decision

1. **`jet_charts_core` lays the chart out; the frame stays the only picture.**
   `ChartElementRenderer` calls core's `layoutChart` with the engine's own
   `TextMeasurer`, so text is measured from the font bytes the PDF embeds, and
   converts the result into frame primitives. Core's opaque background is left
   out, so a watermark or shape behind the chart stays visible as it does today.
   `jet_charts_flutter` is not a dependency: neither `JetChart` nor
   `paintChartPrimitives` is used, in the designer or anywhere else.

2. **The look is chosen per chart and saved in the report.** `ChartElement`
   gains `look`, `ChartLook.classic` or `ChartLook.modern`. Absent means
   classic, which is today's layout, unchanged. Only a modern chart goes through
   `jet_charts_core`. A chart newly placed in the designer is classic.

3. **A report with a modern chart is written at schema version 4.** Every other
   report keeps the version it has today. A build that does not know `look`
   would drop it on save and change what prints, so it must refuse the file
   instead, as 1.0.0 refuses a roll-paper report.

4. **The dependency sits behind one directory.** Only
   `src/rendering/elements/chart/` imports `package:jet_charts_core` or
   `package:jet_core`, a guard in `test/architecture` enforces it, and no type of
   theirs is in the public API.

5. **The modern look may improve in a minor release.** This limits 0004's
   rule 2 for `ChartLook.modern` only: its layout may change in a minor version,
   with a CHANGELOG entry, and never in a patch. The dartdoc of the value says
   so. Classic keeps the full promise.

6. **`main` never carries a git dependency.** The work stays on its branch until
   `jet_core` and `jet_charts_core` are on pub.dev as stable versions.

## Consequences

**Saved reports are untouched.** The same file prints the same page, and 1.1.0
keeps opening it, as long as nobody chooses the modern look in it.

**Two chart layouts live side by side** until a major version. That is the cost
of 0004, paid here in about 500 lines that stay frozen. A user has to find the
setting to benefit.

**A saved modern chart can look different after a minor upgrade.** Without
point 5 it would freeze on the day it ships, and `jet_print` 1.x could never
take the next `jet_charts_core` minor. The user who chooses the look accepts
that; one who needs a fixed page keeps classic.

**A modern chart leaves out text that has no room.** Classic prints labels over
each other instead. A title, legend entry or value that is left out is reported
as a render warning; thinned category labels are not.

**A report that uses the modern look does not open in 1.1.0.** It is refused
with a message, not damaged, but a customer with two installed versions will
meet it.

**Part of the output promise now lives in another repository.** A
`jet_charts_core` patch that moves a label changes a modern chart on a host that
merely ran `pub upgrade`, against point 5. The version range stops at the next 0.x minor, and
jet-office is asked to treat layout output as part of its version number. If it
does not agree, this record needs revisiting before the modern look ships.

**The release waits for the other repository.** Until its two packages are
published, the feature is finished work that nobody can install.

**The two looks disagree on some numbers.** A negative value is left out of a
classic pie and counted by its size in a modern one, as Excel does; a classic
bar chart prints `0` where a modern one prints `0.12`. The modern behaviour is
the one a later Excel export has to match.

**Modern bars start at zero, unlike Excel's.** Excel's automatic axis leaves
zero out when the values lie close together, and the bars then overstate the
differences. The owner chose a fixed zero for bar charts; lines keep the
automatic axis. The bound is set in the chart's model, so an export carries it.

## Alternatives rejected

- **Replace the layout in 1.x.** Breaks 0004 for every saved chart.
- **Wait for 2.0.0 and replace it then.** Less code, but nothing ships until a
  major version exists for other reasons, and every saved chart changes at once.
- **A `RenderOptions` flag.** The report would not carry its own look, and two
  hosts would print one file in two ways.
- **`JetChart` in the designer.** The design canvas has no chart data, and a
  second painter could show a chart that is not the one that prints.
- **A separate add-on package.** The element registry is closed to other
  packages ([0002](0002-extension-seam-closed-for-1-0.md)).

## What this does not decide

- When 2.0.0 comes, and whether classic is removed or only stops being the
  default there.
- Whether and how reports export to Word or Excel. That needs the chart's model,
  not its picture, and is its own decision.
- New chart types, several series, or sharing a formula engine with jet-office.
- How and when jet-office publishes. That is its own record, in its repository.
