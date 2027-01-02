# Working in jet-print

Guidance for AI coding agents and new contributors. This file is canonical;
`CLAUDE.md` points here and adds Claude Code specifics.

Read this before your first edit. For depth, follow the pointers at the bottom —
don't load them until you need them.

## The repo in three sentences

`jet-print` is a Dart pub workspace holding one product and one consumer.
The product is `packages/jet_print`: a Flutter library for building WYSIWYG
report designers — a reified report model, a fill/paginate/render engine,
PDF/PNG export, system printing, and an interactive shadcn-themed designer.
`apps/jet_print_playground` is a desktop/web/mobile app that consumes the
library **only through its public API**, which is how the API stays honest.

```text
packages/jet_print/           the product
  lib/jet_print.dart          the ONLY public entry point (exports, nothing else)
  lib/src/                    private: domain · expression · data · rendering · designer · print
  test/                       ~390 test files
packages/jet_print_google_fonts/   optional font catalog add-on
apps/jet_print_playground/    consumer app + worked samples
```

Toolchain: Flutter **3.44.0+**, Dart **^3.6.0** (pub workspaces need 3.6).
One `flutter pub get` at the root resolves everything into one root
`pubspec.lock`.

## The quality gate

Run all three from the repository root. They mirror CI exactly, and a clean
checkout must pass all three:

```bash
dart format --output=none --set-exit-if-changed .
flutter analyze
flutter test packages/jet_print packages/jet_print_google_fonts apps/jet_print_playground
```

The member packages are listed explicitly on purpose: `flutter analyze` fans out
across workspace members by itself, but `flutter test` at a workspace root only
looks at the root package and would silently test nothing.

Never report work as done without running these and reading the output.

## Hard rules

Each rule names the test that enforces it. If you think a rule is wrong, the
test is the thing to argue with — change it deliberately and say so.

- **The public API is exactly what `lib/jet_print.dart` exports.** Everything
  under `lib/src/` is private to outside consumers. The playground app is a
  strict consumer: it imports `package:jet_print/jet_print.dart` and never
  `package:jet_print/src/...`. The library itself depends on no host app.
  Enforced by `test/encapsulation_test.dart` and `test/public_api_test.dart`.

  The library's *own* tests are a documented exception. White-box seam tests may
  import `src/` — whole directories (`test/domain`, `data`, `expression`,
  `rendering`, `print`, `web`, `designer/template`) plus individually named
  files — mostly designer tests, also the two registration guards in
  `test/architecture` and `example_data_test.dart`. Everything else is
  default-deny. If you add a test that needs an unexported helper, add it to
  the allowlist in `encapsulation_test.dart` **with a comment saying why**; that
  list is the record of what is deliberately white-box, and it only stays
  meaningful if each entry is justified.

- **Dependencies point inward, toward the domain.** Nothing under `lib/src/domain`
  (nor `data`, nor `expression`) may import the rendering or designer seams, or
  any Flutter UI library — `material`, `widgets`, `rendering`, `cupertino`,
  `painting`, `dart:ui`. `package:flutter/foundation.dart` is fine; it is UI-free.
  Enforced by `test/architecture/layer_boundaries_test.dart`.

- **One paint path.** The design canvas, the preview, page thumbnails, the PDF
  export and the PNG rasterizer all draw from the *same* recorded picture. Never
  achieve visual parity by writing a second painter — that is how a designer
  starts lying about what it will print. Enforced by the golden suites in
  `test/goldens/` and `test/designer/goldens/`.

- **Report JSON is versioned and lossless.** The schema carries an explicit
  version. A report written by a *newer* build must round-trip through an older
  one byte-for-byte — that is what `UnknownElement` and `UnknownScopeNode` are
  for; they preserve raw JSON verbatim, and moving, renaming or hiding such a
  node must not rewrite it. A schema change needs a forward migration
  (`lib/src/domain/serialization/migration.dart`) and a CHANGELOG entry.
  Enforced across `test/domain/serialization/`.

- **Tests come first.** Write the failing test, watch it fail, then implement.
  A bug fix starts with a regression test that reproduces the bug. Nothing
  merges with failing or skipped tests.

- **Golden changes are deliberate, never incidental.** If a golden moves, look at
  the diff image before regenerating and say in the change description what moved
  and why. A golden that shifts for a reason you cannot name is a bug you have
  not found yet.

- **Zero analyzer warnings, `dart format` clean.** Not a preference — CI fails on
  either.

- **Third-party packages stay behind one adapter.** `package:barcode` is reachable
  only from `lib/src/rendering/elements/barcode/package_barcode_encoder.dart`,
  and `package:jet_charts_core` and `package:jet_core` only from the directory
  `lib/src/rendering/elements/chart/`.
  Enforced by `test/architecture/barcode_dependency_isolation_test.dart` and
  `test/architecture/jet_charts_dependency_isolation_test.dart`.

- **User-visible changes update `packages/jet_print/CHANGELOG.md`** in the same
  change, and public symbols carry dartdoc.

## The layers

| Seam | Files | What it holds |
|---|---:|---|
| `domain/` | ~50 | The serializable report tree: `ReportDefinition`, bands, scopes, elements, styles, codecs, migration. Pure Dart. |
| `expression/` | ~25 | The `{...}` expression language: lexer, parser, AST, evaluator, function registry, aggregates, formatting. Pure Dart. |
| `data/` | ~15 | Data-source seam: `JetDataSource` and its in-memory / JSON / object / paged implementations, `JetDataSchema`, `FieldDef`, `DataSet` cursors. Pure Dart. |
| `rendering/` | ~60 | Fill → layout → paint. `report_filler` binds data, `report_layouter` paginates, `paint/` records pictures, `export/` writes PDF/PNG, `crosstab/` plans pivots, `text/` does fonts and metrics. |
| `designer/` | ~145 | The interactive surface: `canvas/`, `controller/` (commands + undo/redo), `layout/` (panels, inspectors), `preview/`, `interaction/`, `l10n/`, `template/`. |
| `print/` | 3 | `JetReportPrinter` — the injectable system-printing seam — and the browser's own print path. |

Tests mirror this, to the same order of magnitude: `test/domain` (~55),
`test/expression` (~30), `test/data` (~15), `test/rendering` (~100),
`test/designer` (~175), `test/print` (2), `test/goldens` (4), `test/web` (2),
and ~30 in the playground.

These are deliberately approximate. An exact count is wrong the moment the next
file lands, silently, with nothing failing — which is how every number in this
file drifted before — and what the figures are for is relative weight: the
designer dwarfs everything, `print/` is three files. Re-derive with
`find packages/jet_print/test -name '*_test.dart' | wc -l` if you need the
precise number; don't paste it back in.

Two groups stay exact, because there the number is the point rather than the
scale. `test/architecture` holds the whole-repo guards, each worth knowing by
name — and the list is the point, so a new guard belongs in it:

| Guard | Invariant |
|---|---|
| `layer_boundaries_test.dart` | dependencies point inward; only four rendering files touch `dart:ui` |
| `barcode_dependency_isolation_test.dart` | `package:barcode` is reachable from one adapter |
| `jet_charts_dependency_isolation_test.dart` | `package:jet_charts_core` and `package:jet_core` are reachable from one directory, and the barrel exports nothing from it |
| `built_in_element_registration_test.dart` | the two built-in element lists cannot drift apart |
| `canvas_painter_single_construction_test.dart` | one place builds a `CanvasPainter`, so one place releases it |
| `cache_key_isolation_test.dart` | nothing caches on a frame primitive, whose `==` walks its lists |
| `public_extension_export_test.dart` | a public extension on an exported type is exported, or allowlisted with a reason |
| `exported_member_type_test.dart` | a public member of an exported type has no unexported type, or is allowlisted with a reason |
| `expression_function_catalog_registration_test.dart` | the fx palette and the engine's function table cannot drift apart |
| `golden_failure_surfaces_test.dart` | a golden mismatch in a plain `test()` fails rather than being swallowed |
| `documented_claims_test.dart` | the structural claims `docs/` states, each naming the page to update |
| `guard_table_completeness_test.dart` | this table names every guard in `test/architecture`, and only those |
| `agent_rule_copies_test.dart` | the Flutter agent rules exist once, and every per-agent copy matches |
| `shadcn_ui_range_test.dart` | the `shadcn_ui` range in the pubspec is the one CI tests, a run per minor |
| `platform_claim_test.dart` | the pubspec declares the six platforms 1.0 claims, and each has a CI leg that builds it |

And two of the tests at the `test/` root sit there rather than in a seam because
they police the whole package: `encapsulation_test.dart` and
`public_api_test.dart`. The others beside them check the shipped surface rather
than a seam — `example/` runs, README snippets compile, the version agrees with
the pubspec.

Shared helpers live in `test/support/` — `report_builders.dart` builds fixtures,
`workspace.dart` locates the repo root, `test_fonts.dart` loads deterministic
fonts.

## Traps

Real ones, each of which has cost time before.

- **`flutter test` at the root tests nothing.** Always name the member packages.
- **Goldens are macOS-only.** They carry the `golden` tag (see `dart_test.yaml`);
  other CI legs run `--exclude-tags golden`. Host font rasterization and PDF font
  subsetting differ per OS, so a golden regenerated elsewhere is wrong — and
  *elsewhere* includes a Mac on another macOS version than CI's runner. A golden
  that fails locally but passes on the macOS leg at the same commit is a host
  mismatch, not a reason to regenerate (`docs/testing.md`, *Goldens*). That leg
  is one job — format, analyze, build, test, in order — so an earlier step
  failing takes the job red before the goldens run at all. **A red macOS leg is
  not evidence about the goldens**: they may never have executed. Fix the earlier
  step and read the leg again; only a green one means they ran.
- **A new enum variant hits several exhaustive switches.** Adding a `ShapeKind`,
  for instance, means the geometry switch in `rendering/elements/shape_path.dart`
  *and* the designer's thumbnail painter *and* the inspector gallery. Dart will
  fail the build on the ones it can see; grep for the enum name to find the rest.
- **Localization is three ARB files plus regeneration.** Strings live in
  `lib/src/designer/l10n/jet_print_{en,de,tr}.arb`. Editing the generated
  `jet_print_localizations*.dart` directly is a silent break — the next `gen-l10n`
  run discards it. English must stay the first supported locale so a missing key
  falls back to English. Note German strings are the widest; they are what makes
  toolbars overflow.
- **On the web, numbers behave differently — this has caused three bugs here.**
  JavaScript has one number type, so a whole-valued `double` is indistinguishable
  from an `int`: `10.0 is int` is `true`, and `30.0.toString()` is `"30"`, not
  `"30.0"`. Never assert on a stringified double or on int-vs-double typing
  without pinning the representation (`toStringAsFixed`) or choosing a fractional
  value. Two of the three bugs were tests asserting a distinction the platform
  cannot make; the third was real output. The chrome CI leg is what catches
  these, so run `flutter test --platform chrome` from the package directory
  before trusting anything numeric.
- **`copyWith` uses thunks, so it *can* clear nullable fields.** See
  `domain/copy_support.dart`: omit a parameter to keep the current value, pass
  `field: () => null` to clear it, `field: () => v` to set it. Any older comment
  claiming "copyWith cannot clear, build directly" is obsolete.
- **Rebuilders drop fields silently.** Several places reconstruct a scope, band or
  element field-by-field rather than with `copyWith`. When you add a field to one
  of those types, grep for every construction site — a dropped field is data loss
  that no type error catches.
- **Four god-files are split with `part` + `extension`.** `properties_panel.dart`,
  `design_canvas.dart`, `jet_report_designer_controller.dart` and
  `outline_panel.dart` each spread across part files. Two consequences: `setState`
  and `notifyListeners` are `@protected` and unreachable from an extension, hence
  the `_rebuild()` / `_notify()` proxies; and an extension carrying methods a
  *consumer* is meant to call must be named in the barrel's `export ... show`
  list, or those methods are uncallable through
  `package:jet_print/jet_print.dart`. `public` does not settle which kind an
  extension is: one can be public solely for cross-library reach, and is then
  correctly *absent* from that list — so say which kind it is where it is
  written. Why the two are indistinguishable is `docs/10-designer-seams.md`,
  *Four files split with `part`*.
- **A long engine file may be long on purpose — apply the test, not a roster.**
  `rendering/fill/report_filler.dart` (bind, walk, accumulate) and
  `rendering/layout/report_layouter.dart` (measure, break, place) are each *one*
  algorithm whose steps share mutable state across the whole pass, which is why
  neither joined the four designer files split above: no seam can be cut without
  threading that state through it by hand. **The test is shape, not size.** A
  long file that is one such pass stays long, and its length wants a comment
  saying so. A long file that is several things sitting together is not
  protected by this rule and probably does have a seam. Either way, find the
  seam before you split.
- **A test that opens a file must not use a bare relative path.** The documented
  command runs from the workspace root, so `Directory.current` is the root, not
  the package — a path like `sample_data/x.json` then resolves to nothing. Locate
  the file relative to the package (the library's tests use
  `findWorkspaceRoot()` from `test/support/workspace.dart`). Golden paths are
  exempt: `matchesGoldenFile` resolves relative to the test file.
- **Per-package lockfiles are not committed** — only the root `pubspec.lock`.
  Resolve it with the Flutter version CI pins (3.50.1, kept on the
  maintainers' own minor so the lockfile they write is the one CI accepts;
  the 3.44.0 floor the pubspecs declare has a `floor` job of its own, which
  re-resolves instead of enforcing): each SDK pins its own
  versions of packages such as `intl` and `meta`, so a lockfile written by a
  newer Flutter cannot be satisfied by CI's. CI runs
  `flutter pub get --enforce-lockfile`, which fails on that drift rather than
  silently resolving something other than what is committed. Locally it is the
  other way round: under a newer SDK, any `flutter` command that resolves
  packages rewrites the lockfile to that SDK's pins without asking. That is
  `flutter pub get`, and also `flutter test`, `analyze` and `run`, which run an
  implicit `pub get` unless given `--no-pub`. Don't commit that diff.
- **`package:flutter/material.dart` is deprecated, and stays.** Flutter 3.47
  moved Material and Cupertino to `material_ui` and `cupertino_ui` on pub.dev.
  Each import here carries an `ignore` instead of moving: the packages would be
  a new runtime dependency of `jet_print`, they need Dart 3.12 where the pubspec
  promises `^3.6.0`, and their releases since September 2026 need Flutter 3.47,
  above the 3.44 floor. The ignores are per line on purpose, so that any other
  deprecation still fails `flutter analyze`.
- **Run `git` from the repo root.** `flutter` commands leave the shell inside a
  package directory.

## Outside review of a document

`/spec-review <doc>` (`.claude/skills/spec-review/SKILL.md`) runs an independent,
read-only review of a spec, plan or doc page by up to three CLIs (Codex, Copilot,
Claude) through `scripts/ai_review.sh`, then merges, re-verifies and folds the
findings back into the document. Each run is archived, never overwritten, in
`docs/reviews/<date>-<slug>/`; git-ignored documents are archived in
`docs/superpowers/reviews/` and never committed. The repository-specific settings
are the config block at the top of the script. The script's self-test needs no
network and no real CLI: `scripts/ai_review/selftest.sh`.

## Where to read it

`docs/` carries the mechanism behind these rules, `docs/recipes/` the procedure.
Take the row, not the front door.

| You are about to | Read |
|---|---|
| Change the report model — definitions, bands, scopes, elements | [`docs/01-smallest-report.md`](docs/01-smallest-report.md) |
| Touch a binding, a `$F{}` / `{…}` expression, or an aggregate | [`docs/02-binding-data.md`](docs/02-binding-data.md) |
| Change page breaks, furniture, or page numbers | [`docs/03-pagination.md`](docs/03-pagination.md) |
| Draw something new, or change how anything is painted or exported | [`docs/04-the-frame.md`](docs/04-the-frame.md), [`05`](docs/05-painting.md) |
| Bump `schemaVersion`, write a migration, or handle an unknown node | [`docs/06-round-tripping.md`](docs/06-round-tripping.md) |
| Add a designer edit, an undo step, a canvas gesture, an inspector or the fx dialog | [`docs/07-designer-loop.md`](docs/07-designer-loop.md), [`08`](docs/08-the-canvas.md), [`09`](docs/09-the-panels.md) |
| Use a designer scope, a value template, or the barrel's `show` list | [`docs/10-designer-seams.md`](docs/10-designer-seams.md) |
| **Add an element type** | [`docs/recipes/add-element-type.md`](docs/recipes/add-element-type.md) |
| **Add an expression function** | [`docs/recipes/add-expression-function.md`](docs/recipes/add-expression-function.md) |
| **Add a localized string** | [`docs/recipes/add-localized-string.md`](docs/recipes/add-localized-string.md) |
| **Add a playground demo** | [`docs/recipes/add-playground-demo.md`](docs/recipes/add-playground-demo.md) |
| **A golden failed** | [`docs/recipes/update-goldens.md`](docs/recipes/update-goldens.md) |

The element registry is first-party: no host can register a type, so adding one
is a change to this repository
([`decisions/0002`](docs/decisions/0002-extension-seam-closed-for-1-0.md)). A
host does add its own expression functions, through `RenderOptions.functions`
([`decisions/0009`](docs/decisions/0009-hosts-may-register-expression-functions.md));
the recipe above is for a function the library itself ships.

## Going deeper

- [`docs/README.md`](docs/README.md) — the wiki's index, and the conventions its
  pages are written to: read it before you write a page rather than read one.
- [`docs/testing.md`](docs/testing.md) — the test taxonomy, golden discipline,
  tags, and the per-platform CI legs.
- [`docs/workflow.md`](docs/workflow.md) — how a change moves from idea to merge,
  and *Agent tooling*: where each coding agent's Dart/Flutter skills, rules and
  MCP wiring live.
- [`docs/roadmap.md`](docs/roadmap.md) and [`docs/decisions/`](docs/decisions/) —
  the plan to 1.0, and the recorded reasons behind calls that should not be
  re-argued. Read the relevant record before undoing a decision.
- [`README.md`](README.md) — user-facing quickstart.
- [`packages/jet_print/README.md`](packages/jet_print/README.md) — library
  quickstart and public API tour.
