# 0011 — A page header or footer can total its page and carry a total forward

**Status:** Accepted — 2027-01-02

## Context

A ledger or an invoice that runs to several pages carries its total: each page
ends with the total so far, and the next one starts with it. In Turkish
accounting this is *nakli yekûn*. `jet_print` cannot express it
([`api-friction.md`](../api-friction.md), entry 3; issue #139).

Today `{SUM([amount])}` in a page footer prints `!ERR`, and `validate` rejects
it. `{$V{running}}` prints nothing. The reason is the order of work: rows are
read and folded first, and only then does the layouter decide where pages end.

Issue #139 proposes `VariableResetScope.page`. It does not fit, for two reasons.
A variable is folded before any page exists. And it is folded once per row of
the main data source, while an invoice's lines are usually a nested list: when
one invoice with four lines breaks after the third, a running total is already
the whole invoice on the first line.

What makes this possible is that fill emits a flat list of bands, and knows
which row it is printing when it adds each one. After pagination, every band has
a page, so every row has one too.

## Decision

1. **An aggregate in a page header or footer totals the rows on that page.**
   `{SUM([amount])}` in the page footer is the page's own total. This is the
   rule the other bands already follow: in the summary the same text is the
   report's total, and in a group footer the group's.

2. **Two new functions wrap an aggregate there.**

   | Written | Value |
   |---|---|
   | `{SUM([amount])}` | the rows on this page |
   | `{CARRIED(SUM([amount]))}` | the rows up to the end of this page |
   | `{BROUGHT(SUM([amount]))}` | the rows before this page |

   All five aggregates work, inside arithmetic, `FORMAT` and a visibility
   condition too. The result is a number, so the element's format applies.

3. **The operand is found as in the summary band**: a field of the main rows, or
   one in a nested list. A name that occurs in two lists is an error, as there.

4. **A row belongs to the page of the first band it prints.** A row that prints
   nothing belongs to the page of the band before it, so that the last
   `CARRIED` always equals the summary's total. A group header printed again on
   a new page adds nothing.

5. **Carrying starts over where a group starts a new page.** A group with
   `startNewPage` is how a report prints one invoice or one account per sheet,
   and its total must not run into the next customer's. The pages from one such
   break to the next are called a *section*. Without such a group the whole
   report is one section.

6. **Two page variables tell where in the section a page is**:
   `$V{SECTION_PAGE_NUMBER}` and `$V{SECTION_PAGE_COUNT}`, text like
   `$V{PAGE_NUMBER}`. "Carried forward" is hidden on the last page of each
   invoice with `$V{SECTION_PAGE_NUMBER} != $V{SECTION_PAGE_COUNT}`, and the
   same pair prints "Page 2 of 3" per invoice.

7. **It ships in 2.0.0.** [0009](0009-hosts-may-register-expression-functions.md)
   freezes the reserved function names at 2.0.0 and says an aggregate added
   later cannot be told apart from a host's function of that name. `CARRIED` and
   `BROUGHT` are resolved like aggregates, so they join the reserved list before
   it freezes. The two variable names are reserved for the same reason.

8. **The schema version does not change.** The file holds an ordinary text
   expression. An older version opens it, keeps it on save, and prints `!ERR`
   in that place, which nobody mistakes for a total. A section page number by itself prints
   blank there.

## Consequences

**No report that prints a value there today prints another.** An aggregate over a
field in page furniture prints `!ERR` today, alone or inside arithmetic. `MIN` and `MAX` are ordinary functions
too, so one whose operand reads no field, such as `ROUND(MAX($P{a}), 0)`, keeps
its present result. `SUM`, `AVG` and `COUNT` are always aggregates: `COUNT(1)`
counts rows.

**It works with the page header and footer as they are.** The reserved column
bands are not needed: on a page with one column they would be a second header.

**The cost is paid only by a report that uses it**: one value and one band index
per row and aggregate during fill, and three results per page and aggregate
after pagination. Pages stay lazy, since any page can then be built alone.
Measured at 100,000 rows and 2,703 pages, three such texts made no difference
beyond the noise between runs: 0.6 to 0.7 s with and without them.

**The header's height is fixed.** A page that hides its "brought forward" line
keeps the empty space, as hidden page furniture does today.

**A row whose bands break across two pages counts in full on the first.** That
is where its amount is normally printed; a report that prints it in a later band
of the row sees it one page early.

**Two names are taken from hosts.** An app that registers its own `CARRIED` or
`BROUGHT` gets an `ArgumentError`. No released version has host functions, so no
such app exists.

**A crosstab at the top of a report is inserted after the rows are read** and
moves every band index behind it. The recorded positions must move with it, and
need a test of their own.

## Alternatives rejected

- **`VariableResetScope.page`**, for the reasons above. 1.x would also refuse the
  file, since it does not know the value.
- **Reading the running variable from the page's last band.** Almost free, since
  each band keeps its variables, but wrong for every nested list.
- **`{SUM([amount], "carried")}`.** Aggregates take one argument everywhere, and
  a misspelt word in quotes would be found only by reading the page.
- **Never starting over.** Simpler to state, but a run of invoices would print
  one customer's amounts on another's page.
- **A ready-made "carried forward" element.** Less to write, but it would fix the
  wording, the position and the one number shown.

## What this does not decide

- Carrying across sections on purpose, for a report that starts a new page per
  group and still wants one running total. It can be added later.
- Totals in a group header, which 0012 covers.
- Page totals in any other band, and multi-column pages.
