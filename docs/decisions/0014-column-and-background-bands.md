# 0014 — Column header, column footer and background print

**Status:** Accepted — 2027-01-02

## Context

`PageFurniture` has had three slots since 1.0 that print nothing:
`columnHeader`, `columnFooter` and `background`. `validate` reports a band in
one as an error (I10), and the layouter skips it with an info diagnostic
([`api-friction.md`](../api-friction.md), entry 2; issue #96).

Entry 2 gave two reasons to wait. In a report with one column a column header is
a second page header, and multi-column pages did not exist. `ColumnLayout` now
prints label grids with several columns, and those have no way to repeat a
caption over each column. And nothing can draw a frame or a letterhead behind
the body: the watermark is one faint text or image.

Rejecting the slots was meant to keep this step open: accepting what `validate`
rejected is not breaking ([0004](0004-what-1-0-must-settle.md)).

## Decision

1. **The column header prints on every page, below the page header and above the
   body. The column footer prints above the page footer**, at a fixed place at
   the bottom of the body, not below the last row. Both take their height from
   the body on every page. On page one the title stays on top, as it does today:
   title, page header, column header, body.

2. **With several columns they print once over each column**, at the column's
   left edge. That is the case when the report is a label grid with
   `ColumnLayout.columnCount` above 1. Every column gets its copy, also one
   that the last page leaves empty, so a page looks the same however many labels
   it holds. With one column they print once.

3. **The background prints on every page, behind everything.** It starts at the
   top left corner of the printable area, like every other band, and takes no
   room: the body starts and ends where it does without it. It is drawn once per
   page, also with several columns.

4. **The order from back to front is background, watermark, body, page chrome.**
   Chrome is page header, column header, column footer, page footer. The
   watermark lies over the background, because a filled background would
   otherwise hide "DRAFT" on exactly the pages that need it. Everything after
   the background keeps its present order.

5. **On roll paper** the column header prints once per page, so once per ticket,
   and the column footer follows the content, above the page footer. The
   background starts at the top at its own height. It neither stretches with the
   page nor makes it longer, and a page shorter than it cuts it off; the page's
   `height`, which is the shortest a roll page may be, prevents that.

6. **All three are page furniture and read what the page header reads.** That is
   parameters, `$V{PAGE_NUMBER}`, `$V{PAGE_COUNT}` and the two section
   variables, in texts and in `visible`. So a background with
   `$V{PAGE_NUMBER} == "1"` is a letterhead for the first page only. A hidden
   column band keeps its height. A field has no value there, as in a page
   header.

7. **Page totals ([0011](0011-page-totals-and-carried-forward.md)) work in all
   three when the page has one column**: an aggregate is the page's total, and
   `CARRIED` and `BROUGHT` carry it on. **With several columns an aggregate in a
   column header or footer is an error**, and prints `!ERR`. The reader would
   take the number under a column for that column's total, and labels run across
   the columns, so "carried to the next column" has no meaning. The page footer
   has the page's total. The background is drawn once, so there it still works.

8. **A report with a band in one of the slots is written at schema version 4.**
   1.x opens such a report and prints it without the band, in another layout,
   and version 4 is the mark for that
   ([0008](0008-one-chart-look-from-2-0.md), [0010](0010-a-watermark-can-be-an-expression.md)).
   The JSON keeps its shape, and no migration is needed. It works only because
   2.0.0 is not released; later it would take version 5.

9. **The designer offers all three**, in the Outline's add and change-type menus.
   The column bands already have their place on the canvas. The background is
   drawn there behind the other bands and is added as tall as the printable
   area. See *On the canvas*.

## On the canvas

The background shares its area with every other band, so a click or a drop has to
choose one.

- A click on an element selects the topmost one, as now, so an element of the
  background can be picked wherever nothing covers it.
- A click on an empty place selects the band there, and the background only
  where there is no other band. Its caption tab stands above all others, at the
  top edge of the printable area, and always selects it, as does its row in the
  Outline.
- A drop goes to the band under it, and to the background while the background
  or one of its elements is selected.

## Consequences

**Reports that leave the slots empty do not change**, neither on paper nor in
the file.

**A saved report that carries such a band now prints it.** Only a host could
build one: the designer never offered the slots, and `validate` called it an
error. A file from before the version 2 format can carry one too. The changelog
says so.

**The scan of a pre-printed form has its place.** A design-only image
([0013](0013-pre-printed-forms.md)) in the background lies under the whole page
in the designer and the preview, and is left out of what is printed. For a scan
up to the paper's edge the page has zero margins.

**One paint path stays one.** The bands are placed by the code that places the
page header, and the preview, PNG, PDF and the thumbnails show the same frame.

**`onElementPrint` runs once per copy** for a column band, with the band type
`columnHeader` or `columnFooter`.

## Alternatives rejected

- **The column footer right below the last row.** JasperReports offers it as an
  option. It would move from page to page, and a total at a fixed place is what
  a printed form needs. It can be added as a setting.
- **Copies only over columns that hold a label.** The last page of a label sheet
  would then look different from the others for no reason a reader can see.
- **A background that starts at the paper's edge.** It suits a scanned form, but
  it would be the only band with its own origin, and the same element would move
  when its band changes type. A page with zero margins gives the same result.
- **A background that stretches with a roll page.** Elements have fixed places,
  so only some would stretch, and which ones is a setting of its own.
- **Background over watermark.** A filled background would hide the watermark.
- **Keep version 2 or 3.** 1.x would print another layout without a word.

## What this does not decide

- Columns in any report but a label grid, where rows would fill one column and
  then the next.
- Totals per column.
- A background per section, or one that only some groups have.
