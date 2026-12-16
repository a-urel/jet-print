# 0009 — A host may register its own expression functions

**Status:** Accepted — 2026-12-16

## Context

[0002](0002-extension-seam-closed-for-1-0.md) kept two seams closed for 1.0:
custom element types and custom expression functions. Its reasons are about
element types. A new type key in a file touches migration, the preservation of
unknown nodes and every switch in the designer. A function does none of that: a
report stores an expression as text, and a function's name is part of that text.
A build that lacks the function opens the report, keeps the text and saves it
unchanged.

Issue #135 gives the need: the total in words on an invoice, a check digit, a
unit name. A host can write each of these in a few lines, but today it must
prepare the text in its data, which fails for a total the report itself sums.

The owner decided on 2026-12-16 that #135 joins 2.0.0. This record settles how.

## Decision

1. **One new public class, `JetFunction`**, holds a name, the least and the most
   arguments, and the host's Dart function. That function takes the evaluated
   arguments as `JetValue`s and returns a `JetValue`. The internal registry, its
   function type and the evaluation context stay private.

2. **The host passes a list to `RenderOptions.functions`**, and the same list to
   `JetReportDesigner.functions` or `JetReportWorkspace.functions`, as it does
   with `fonts`. The render options reach the preview, the PDF and the print,
   since all three show the same rendered report. The designer offers the
   functions in the expression editor, in a group of their own.

3. **A function is host code and is never saved in the report.** Only its name
   is, inside the expression. The file format does not change.

4. **A name is `A`–`Z`, digits and `_`, and starts with a letter.** The designer
   writes every function name in capitals, so a name in another form could never
   be called from it.

5. **The names of 2.0.0 are reserved**: the sixteen built-in functions and the
   aggregates `SUM`, `AVG` and `COUNT` (`MIN` and `MAX` are in both groups). A
   host function with such a name, a malformed name, the same name twice or an
   impossible argument range throws an `ArgumentError` when the render starts or
   the designer is built. This is a mistake in the host's code, found on the
   first run, as a malformed font is.

6. **The reserved list does not grow within 2.x.** When a later version adds a
   built-in, a host function of that name wins over it. So a host's `SPELLNUMBER`
   prints the same after an upgrade that brings one.

7. **At render nothing escapes.** A wrong number of arguments, an error the
   function returns and an exception it throws all end as today's failed
   expression: the element prints `!ERR`, the diagnostics name the function, and
   the rest of the report prints. The type of an argument is the function's own
   check, since only the host knows what it accepts.

8. **An unknown function stays what it is now at render**: `!ERR` and
   `Unknown function "X"`. The expression editor now says so while the author
   types. `validate` gets an optional `functions` list: with it, a call to a name
   that is neither built in nor in the list is an error. Without it `validate`
   says nothing about names, because it cannot know what the host will pass.

9. **Custom element types stay closed.** When this record is accepted, its
   points replace 0002 for expression functions, and 0002's reasons and decision
   on element types continue here unchanged. 0002 then becomes
   `Superseded by 0009`.

## Consequences

**A report can depend on the app that prints it.** Opened in an app without the
function, it prints `!ERR` in that place. Nothing is lost from the file, and the
diagnostics say which name is missing. This is the cost of the seam, and the
reason a function worth sharing should be proposed as a built-in.

**Output is only as stable as the host's function.** Preview, PDF and print are
the same render, but two renders match only when the function gives the same
answer for the same arguments. The documentation asks for that, as it does for
`onElementPrint`.

**`JetFunction` enters the semver promise**, and with it the rule that arguments
are positional and evaluated first. A function cannot read fields or the locale
by itself; the host that needs the locale already holds it when it builds the
options.

**A new aggregate in 2.x needs care.** Aggregates are folded before functions
are called, so a host function cannot win over one. Adding one under a name a
host may use is a question for a major version.

## Alternatives rejected

- **Export `JetFunctionRegistry`.** It is mutable, lets a host replace `ROUND`
  in silence, and would publish the evaluation context.
- **Let the host's function win over every built-in.** The same report would
  compute differently in two apps, with nothing to show it.
- **Refuse new built-in names too, as they come.** A minor upgrade would then
  stop a working app.
- **Pass plain Dart values instead of `JetValue`s.** Shorter to write, but there
  is no value for a failure, and on the web `10.0 is int` is true.
- **A built-in `SPELLNUMBER`.** Each language needs its own rules and its own
  tests. It stays a later option, and point 6 keeps the way open.

## What this does not decide

- Custom element types, which stay as 0002 left them.
- Saving functions in a report, or any scripting language.
- The built-in `SPELLNUMBER`.
