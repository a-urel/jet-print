# 0010 — A watermark's text can be an expression over the parameters

**Status:** Accepted — 2026-12-16

## Context

A watermark's text is fixed in the report. A host that prints "DRAFT",
"CANCELLED" or "COPY" by the state of a document has to change the report before
each render, or keep one report per state. Issue #136 asks for `$P{…}` in
`Watermark.text`.

Doing it in that field has two costs. A watermark saved today with the text
`$P{status}`, or anything in braces, prints those characters, and would print
something else after the upgrade. And 1.x, which reads the same field, would
print the raw expression across the page of a real document.

The owner decided on 2026-12-16 that #136 joins 2.0.0. This record settles how.

## Decision

1. **A new optional field, `Watermark.expression`**, beside `text`, as a text
   element has both. `text` keeps its meaning: it is drawn exactly as written,
   whatever characters it holds. When both are set the expression is drawn.

2. **An expression reads the report's parameters only.** It may use every
   operator, every built-in function and the host's own
   ([0009](0009-hosts-may-register-expression-functions.md)). A field, a
   variable or a page number is an error: a page has no data row, and the mark
   is worked out once and is the same on every page.

3. **An empty result draws no watermark**, not even an image set beside the
   expression. So `$P{status}` with an empty status prints a clean page.

4. **A failure is loud.** An expression that does not parse or evaluate, or that
   reads something other than parameters, prints `!ERR` as the mark, with one
   diagnostic. A parameter that is neither declared nor passed leaves the page
   without a mark, as an empty one does, so it gives a warning that names it.
   `validate` reports the same before a render.

5. **A report with a watermark expression is written at schema version 4**, the
   version charts already use in 2.0.0
   ([0008](0008-one-chart-look-from-2-0.md)). 1.x then refuses the file. At a
   lower version it would open it, ignore the key it does not know, print a
   cancelled document without its mark and drop the key on save. Every other
   report keeps its version, including one whose fixed `text` looks like an
   expression.

6. **In the designer the watermark's one text field takes both.** A whole value
   in braces, `{$P{status}}`, is an expression, as in a text element; anything
   else is the text as typed. A saved text that is itself in braces is shown as
   `\{…}` and stays the same text. The design canvas does not draw the
   watermark, before this change or after it.

## Consequences

**Nothing that prints today changes.** The new field is absent from every saved
report, and no existing text is reinterpreted.

**A host chooses the mark with one parameter**, and the preview, the PDF and the
print agree, since all three show the same render.

**`[name]` in the watermark field is text, not a field**, unlike in the value
field of a text element. A field could never resolve there.

## Alternatives rejected

- **Expressions inside `text`, as the issue proposes.** It changes what an
  existing report prints, and needs an escape for every text that should not
  change.
- **Expressions inside `text`, read only in files of version 4 or later.** The
  same `Watermark` would then mean two things by the file it came from, and one
  built in code would have no version at all.
- **Schema version 5.** Both changes ship in the same release, so no build reads
  4 without knowing this field. A second number would tell nobody anything.
- **Evaluate per page, with `$V{PAGE_NUMBER}`.** Useful for "COPY" on the second
  page only, but nobody asked. Point 2 makes it an error now, so it can be added
  in a minor release.

## What this does not decide

- An image watermark chosen by a parameter.
- A watermark per page or per section.
- An expression editor button for the watermark field.
