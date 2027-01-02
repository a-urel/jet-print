# 0013 — Printing on pre-printed forms: copies, design-only elements, a print adjustment

**Status:** Accepted — 2027-01-02

## Context

An app that prints on paper with a form already on it needs four things that
`jet_print` does not offer (issue #139). Page totals, the first, are
[0011](0011-page-totals-and-carried-forward.md). The other three:

- **Copies.** One job prints an invoice as "Original" and "Copy 1". Today the
  host renders twice and has to join two PDFs itself.
- **The form as a guide.** The scanned form should be visible while designing and
  in the preview, and must not be printed, because the paper already has it.
- **The printer's own error.** Each printer feeds the sheet a little off. Moving
  the print by 2 mm must not mean editing the template.

There is one paint path (`AGENTS.md`), existing reports must print as before, and
2.0.0 is unreleased, so schema version 4 may still gain content
([`../06-round-tripping.md`](../06-round-tripping.md)).

## Decision

1. **`RenderOptions.copies` is a list with one entry per copy: the parameter
   values that differ in it.**

   ```dart
   RenderOptions(copies: [
     {'copyLabel': 'Original'},
     {'copyLabel': 'Copy 1'},
   ])
   ```

   The report prints the label with `{$P{copyLabel}}`, under whatever name it
   declares. Each map is laid over `RenderOptions.parameters`. The result is one
   `RenderedReport` with the copies one after another, so the preview, the PDF and
   the print job hold all of them. An empty list, the default, renders once.

2. **Each copy is a report of its own.** `$V{PAGE_NUMBER}`, `$V{PAGE_COUNT}`, the
   section numbers and carried totals start again in each, so a copy of two pages
   says "Page 1 of 2". `RenderedReport.pageCount` counts all pages.

3. **The data is read once.** With two or more copies the rows are kept from one
   `open` and replayed, so the copies cannot differ because the data changed in
   between, and a source that is a query runs once. `open` receives the first
   copy's parameters.

4. **`ReportElement.printable`, default `true`.** With `false` the element is
   drawn in the designer and the preview and is absent from the PDF, the PNG and
   the print job. It is a plain switch, saved as `"printable": false`, and takes
   part in layout as any other element, so the pages break in the same places.

5. **It is a filter on the frame.** The layouter records which primitives came
   from such an element. `PageFrame.printed` is the same frame without them, and
   the exporter paints that through the same painters.

6. **A report with such an element is written at schema version 4.** 1.x ignores
   the key, so it would print the form over the form. It refuses version 4.

7. **`PrintAdjustment` moves and scales the print, and is passed to `toPdf` and
   `printReport`.** `PrintAdjustment.mm(x: 2, y: -1.5, scale: 0.99)`: positive is
   right and down, and the scale is about the top left corner of the page. The
   page keeps its size. It is never part of the report JSON.

## Consequences

**A label works everywhere.** A parameter can be read in any band, in a
visibility condition and in a watermark, so "COPY" can be printed across the
copies only, or the terms on the original only. It adds no name to the expression
language, and 1.x prints such a report as it prints any parameter.

**Copies cost a fill and a layout each**, and with two or more all rows stay in
memory. They may differ in length, which is the price of a label that can appear
in the body.

**Same problem, one message.** A diagnostic that every copy repeats is reported
once.

**A preview can now show more than the printed page**, for the first time. Only
where the author asked for it, and a host that wants to see the exact output
shows the PDF.

**A full-page scan needs a band that is painted first.** A page header is painted
after the body, so an opaque scan there would cover it in the preview. The
`background` band is the place, and it does not render yet; that is separate
work. Logos and single boxes of the form work in any band now.

**The preview does not show the adjustment.** It belongs to the printer, not to
the page. Content moved past the paper's edge is cut off.

**An app that implements `JetReportExporter` or `JetReportPrinter` itself** must
add the optional parameter to its method.

## Alternatives rejected

- **A reserved variable `$V{COPY_LABEL}`**, filled in per page after one layout.
  Cheaper, but only the page header and footer could read it, not a title band, a
  watermark or a body condition. It also takes a name from every report.
- **`toPdf` over several `RenderedReport`s.** The preview would show one copy, the
  host would read the data once per copy, and every copy's fonts would have to be
  merged.
- **A copy class with a label and parameters.** The label would need a reserved
  parameter name, and the map already says it.
- **`printable` as an expression.** `visible` is already the condition. Two would
  raise the question of which wins, for no known use.
- **`printable` on a band.** An element covers the need. It can be added later in
  the same way.
- **`RenderOptions.printOffset`**, as the issue proposes. The same rendered report
  may go to two printers, and the preview would move too.
- **An adjustment for PNG.** An image is not fed through a printer by this
  library, and a host that prints one places it itself.

## What this does not decide

- Where a host keeps the adjustment of each printer, or a page to measure it with.
- Collating (1, 1, 2, 2), which the system's print dialog does.
- Marking a design-only element in the designer's canvas or outline.
