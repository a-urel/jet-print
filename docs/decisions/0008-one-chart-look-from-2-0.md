# 0008 — From 2.0.0 every chart has the modern look

**Status:** Proposed — 2026-12-16

## Context

[0007](0007-charts-through-jet-charts-core.md) gave charts a second layout, the
modern look laid out by `jet_charts_core`, and kept the old one, classic, as the
default. It had to: under [0004](0004-what-1-0-must-settle.md) a minor release
may not change what an existing report prints. The cost was two layouts in the
code, a setting a user has to find, and a better chart that nobody gets by
default.

That form was built but never released. The last version on pub.dev is 1.1.0,
which has one look, classic, and no setting. So the choice is still free: no
published version knows `ChartLook`, and no saved customer report contains one.

The owner decided on 2026-12-16 that the next release is 2.0.0, with the modern
charts only. 0004 allows this: a major version may change output. This record
settles how.

## Decision

1. **There is one chart layout.** `jet_charts_core` lays out every chart. The
   classic layout and its code are removed. A chart without data, as on the
   design canvas, keeps the placeholder it has in 1.1.0.

2. **Every saved chart opens and prints with that layout.** A chart saved
   without a look, with `"look": "modern"`, with `"look": "classic"` or with any
   other value opens with no error and no warning. The key is ignored and is
   not written back. There is nothing left to choose, so refusing a file or
   warning about it would only trouble a user who cannot act on it.

3. **`ChartLook` and `ChartElement.look` leave the public API**, with the `look`
   parameter of `setChartOptions` and the designer's *Look* control. One look
   needs no choice, and an enum with one value would promise a second. Code
   written against 1.1.0 is not affected, since 1.1.0 has none of these.

4. **A report with a chart is written at schema version 4.** Every other report
   keeps the version it has: 3 on roll paper, else 2. 1.0.0 reads up to
   version 2 and 1.1.0 up to 3, and both refuse a newer file with a
   `ReportFormatException`. So neither opens a chart report saved by 2.0.0 and
   silently prints another picture of it. 2.0.0 opens every version from 1 to 4.
   Version 5 is not needed: 4 was never in a release.

5. **The layout may improve in a 2.x minor release, and never in a patch.** This
   limits 0004's rule 2 for charts. Each such change has a CHANGELOG entry.
   Three things stay fixed until 3.0: the size of the chart's box, and so the
   page breaks; the values that are drawn; and bars starting at zero.

6. **Two rules of 0007 carry over unchanged.** The dependency stays behind one
   directory with no type of it in the public API (its point 4), and `main`
   never carries a git dependency (its point 6). When this record is accepted,
   0007 becomes `Superseded by 0008`; its reasons for choosing
   `jet_charts_core` still hold.

## Consequences

**Every existing report with a chart prints differently after the upgrade.**
The title is larger and centred. A line chart's axis may start above zero.
Classic prints `0` where the new layout prints `0.12`. A negative bar is drawn
below zero instead of not at all, and a negative pie value gets a slice of its
size. The text, tables and page breaks around the chart do not move. The
CHANGELOG lists the changes in plain words.

**There is no way back inside 2.x.** A host that needs the old picture stays on
1.1.0 or keeps the PDF. With two looks it could have kept classic.

**One file can print two pictures.** A report saved by 1.x stays at version 2 or
3 until 2.0.0 saves it. Until then 1.1.0 prints it classic and 2.0.0 modern.
Nothing in the file can prevent that, since 1.1.0 is already out.

**Saving in 2.0.0 is one-way for a chart report.** A customer with two installed
versions cannot open it in the older one. It is refused with a message, not
damaged. Reports without a chart are not affected.

**Point 5 leaves a chart less fixed than the rest of the page.** Without it,
`jet_print` could take no new minor of `jet_charts_core` before 3.0, and a label
that overlaps would stay so for as long. 0007 allowed this only for those who
chose the modern look; now it holds for all.

**About 500 lines go**, and with them the second sample, the setting and its
strings in three languages.

**A development build of the unreleased form reads version 4 too**, and would
print a chart without a look as classic. Only this project has such builds.

## Alternatives rejected

- **Release both looks in 1.2.0 and remove classic in 2.0.0.** Gentler, but it
  puts an API and a setting into the world in order to remove them. The owner
  was told the cost of one step and chose it.
- **Keep classic for old files and use modern only for new charts.** Keeps both
  layouts forever, and two reports of one customer would not match.
- **Keep `look` as a deprecated parameter that does nothing.** It would be new
  in 2.0.0 and deprecated on the same day.
- **Write chart reports at the old versions.** 1.x would open them and print
  another picture without a word.
- **Freeze the layout for all of 2.x.** See the consequence of point 5.

## What this does not decide

- The date and the version number of the release. It waits for GitHub and for
  this record to be accepted.
- What else joins 2.0.0.
- Export to Word or Excel, new chart types, or several series.
