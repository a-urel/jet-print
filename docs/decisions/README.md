# Decisions

Records of calls that were made once and should not have to be re-argued.

A decision record is not a plan and not a page of the wiki. It is the reasoning
behind one choice, written at the moment the choice was made, kept afterwards
whether or not it still looks right. [`../workflow.md`](../workflow.md), *Plans
and specs*, routes durable knowledge to five homes — the CHANGELOG, a doc
comment, `AGENTS.md` plus a test, the wiki, the trap list. Each of those answers
*what is true now*. None of them holds *why this was chosen, and what was
rejected*, which is the one thing that stops a later session quietly undoing the
call. Roughly 40,000 lines of plan documents were deleted from this repo for
drifting out of sync with the code; a record here avoids that failure by not
tracking the code at all.

## The convention

**Numbering.** `NNNN-kebab-title.md`, four digits, allocated in order and never
reused. A number identifies a record for the rest of the repo's life.

**Status.** Carried near the top of the record, before the Context, as one of
three values. An accepted record dates its acceptance; one that belongs to a
phase of the run to 1.0 may name the phase alongside it.

| Status | Meaning |
|---|---|
| `Proposed` | written, not yet decided — open for argument |
| `Accepted` | decided, and in force |
| `Superseded by NNNN` | no longer in force; the named record says what replaced it |

**A record is never edited after acceptance.** Not to correct it, not to soften
it, not to bring it up to date. If the decision changes, write a new record that
states the new decision and why the old one no longer holds, and set the old
one's status to `Superseded by NNNN` — that one line is the only permitted edit.
This is the whole value of the directory: an accepted record is evidence about
what was known and believed on its date, and an edited one is evidence about
nothing.

Two things follow from that, and both are deliberate:

- **Facts in a record are as of its date, and are not maintained.** A record
  that says the barrel exports 123 public names is stating a measurement taken
  the day it was written. It will go stale. It is not a bug when it does, and
  no test pins it. Live counts belong in `AGENTS.md` and the wiki, which are
  maintained; a record cites what it measured so the reasoning can be checked
  against the world as it then was.
- **A record that turned out wrong stays.** Superseding it says so in public.
  Deleting it loses the reason the mistake was reasonable at the time, which is
  the part worth having.

## The shape of a record

Title line, `Status`, then: **Context** — what was true that forced a choice;
**Decision** — the call, stated as a decision and not as a description;
**Consequences** — both directions, the cost stated as plainly as the benefit;
and, where a record is likely to be read as deciding more than it does, **What
this does not decide**. A record that lists only benefits has not finished
thinking. Roughly 60 to 120 lines.

Anchors are file and symbol, never `file:line`, for the reason
[`README.md`](../README.md), *Writing a page*, gives: a renamed symbol breaks
the anchor loudly, a moved line points silently at the wrong code.

## The records

| # | Record | Status |
|---|---|---|
| 0001 | [Publish `0.1.0` to pub.dev as a preview](0001-publish-0-1-0-as-a-preview.md) | Accepted 2026-09-21 |
| 0002 | [The extension seam stays closed for 1.0](0002-extension-seam-closed-for-1-0.md) | Superseded by 0009 |
| 0003 | [Full mobile support, including the designer, is in 1.0 scope](0003-mobile-in-1-0-scope.md) | Superseded by 0005 |
| 0004 | [What 1.0 must settle](0004-what-1-0-must-settle.md) | Accepted 2026-10-10 |
| 0005 | [On iOS and Android, 1.x claims viewing and export; the designer waits for a device pass](0005-mobile-designer-claim-narrowed.md) | Accepted 2026-10-13 |
| 0006 | [Exporting an unmapped character as .notdef is an accepted output change in 1.x](0006-unmapped-glyph-pdf-fix-is-an-exception.md) | Accepted 2026-10-13 |
| 0007 | [Charts can be laid out by jet_charts_core, one chart at a time](0007-charts-through-jet-charts-core.md) | Superseded by 0008 |
| 0008 | [From 2.0.0 every chart has the modern look](0008-one-chart-look-from-2-0.md) | Accepted 2026-12-16 |
| 0009 | [A host may register its own expression functions](0009-hosts-may-register-expression-functions.md) | Accepted 2026-12-16 |
| 0010 | [A watermark's text can be an expression over the parameters](0010-a-watermark-can-be-an-expression.md) | Accepted 2026-12-16 |
| 0011 | [A page header or footer can total its page and carry a total forward](0011-page-totals-and-carried-forward.md) | Accepted 2027-01-02 |
| 0012 | [A group header can show its own group's totals](0012-totals-in-a-group-header.md) | Accepted 2027-01-02 |
| 0013 | [Printing on pre-printed forms: copies, design-only elements, a print adjustment](0013-pre-printed-forms.md) | Accepted 2027-01-02 |
| 0014 | [Column header, column footer and background print](0014-column-and-background-bands.md) | Accepted 2027-01-02 |
| 0015 | [The groups of a nested list print like the report's own](0015-groups-in-a-nested-list.md) | Accepted 2027-01-02 |
| 0016 | [Amounts in words, and functions named as in DevExpress Reporting](0016-words-dates-and-more-functions.md) | Accepted 2027-01-02 |

The directory itself is authoritative; this table is a convenience, and a record
that is present but unlisted is still in force.
