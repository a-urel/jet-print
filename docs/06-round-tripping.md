# Round-tripping

What survives when a report is written as JSON by one build and read back by another.

Pages 01–05 took a definition through data, pagination, the frame and the ink — all in
memory, on a value a host handed the engine. This page is about the file: authored by
a designer someone shipped last year, opened by one shipped today, or the reverse. The
contract is *Report JSON is versioned and lossless*, an `AGENTS.md` hard rule; below is
the machinery under it, and where it is narrower than the sentence sounds.

## One integer decides everything

[`domain/serialization/report_format.dart`](../packages/jet_print/lib/src/domain/serialization/report_format.dart)
→ `JetReportFormat` is the whole public surface: `encodeDefinition` /
`decodeDefinition`, their JSON-text conveniences, and the `schemaVersion` constant. It touches no files — a host
owns save and open — and pre-wires the built-in element codecs and the migration list.

The version is `domain/serialization/report_definition_codec.dart` →
`kReportDefinitionSchemaVersion`, currently `4`: the newest this build reads and writes.
It is stamped as the first key of every document, but each document carries the *lowest*
version that holds it, from `schemaVersionFor`. Version 3 is version 2 plus roll paper
(`PageFormat.continuous`), and version 4 marks a report with a chart, a watermark
expression, an aggregate in a root group header, a column header, column footer or
background band, a band of a nested list's group, an aggregate that is only part of an
expression in a nested list's footer, or a design-only element. So a report with one of
these is stamped `4`, any other report on roll paper `3`,
and every other report `kReportDefinitionBaselineSchemaVersion`, `2`, byte-for-byte as a build
before roll paper wrote it, and such a build still opens it. A roll report, which that
build could only open as a sheet and flatten on save, is refused there instead. Version 4
marks what a 1.x build would open and print another way. For a chart it adds no key: the
layout changed in 2.0.0
([`decisions/0008`](decisions/0008-one-chart-look-from-2-0.md)). A watermark's
`expression` is a key 1.x ignores, so it would print the page without its mark
([`decisions/0010`](decisions/0010-a-watermark-can-be-an-expression.md)). In a group
header 1.x prints the first row's value for `MIN` and `MAX`
([`decisions/0012`](decisions/0012-totals-in-a-group-header.md)). An element's
`"printable": false` is another key 1.x ignores: it would print the scanned form onto
the form ([`decisions/0013`](decisions/0013-pre-printed-forms.md)). The column bands and
the background it reads and leaves out of the page
([`decisions/0014`](decisions/0014-column-and-background-bands.md)). It leaves out the
bands of a nested list's groups too, and prints an error for the footer's larger expression
([`decisions/0015`](decisions/0015-groups-in-a-nested-list.md)). Justified
text is not marked: 1.x prints the same words on the same lines, left-aligned.
Nor is a whole number without a format, which 1.x prints as `5.0`, or a text and a number
joined with `+`, which it prints as an error: whether a report has one depends on the data. The stamp covers what
this build can read: a chart inside an unknown scope node does not raise it, and need
not, since an older build draws nothing for that node and keeps it verbatim too.
`decodeDefinition` reads the version before anything else, and the three branches are
not symmetric. Not an `int` — missing, a string, a double — is a
`MalformedReportException`; greater than this build's is a
`NewerReportVersionException` carrying both numbers, nothing else attempted. Both
extend `ReportFormatException`. And only *less than the baseline* reaches
`runMigrations`, since versions 2 to 4 share one shape.

An older file opens; a newer-versioned one does not. Which is how to read the rule: the
promise about a newer build's work surviving is not about a bumped `schemaVersion` at
all. It covers what a newer build adds *without* bumping it — a new element type, a new
scope-node kind — which still writes `schemaVersion: 2` and lands in this decoder. A new
*field* on a known object is the case that promise does not cover: an older build has
nowhere to keep a key it does not know, and drops it on save. When losing it would
silently change what prints, as losing `continuous` would, stamp the
documents that use it with a new version, as `schemaVersionFor` does, rather than every
document.

## The registry that decides what a type means

Element dispatch is one map keyed by `typeKey`, in
[`domain/serialization/element_codec.dart`](../packages/jet_print/lib/src/domain/serialization/element_codec.dart)
→ `ElementCodecRegistry`. `register` is a plain `_codecs[typeKey] = codec`, so a later
registration for the same key replaces an earlier one — last write wins, the same rule
`rendering/elements/element_renderer_registry.dart` states for renderers.

```dart
// domain/serialization/element_codec.dart → ElementCodecRegistry.decode
// ... cut above: the `_codecs` field, `register` (the one-line map assignment),
// `typeKeys`, and `encode`, whose unknown-element arm is quoted in the next section.
ReportElement decode(Map<String, Object?> json) {
  final Object? typeKey = json['type'];
  if (typeKey is! String) {
    throw const MalformedReportException('Element JSON missing string "type".');
  }
  final ElementCodec<ReportElement>? codec = _codecs[typeKey];
  if (codec == null) {
    return UnknownElement(typeKey: typeKey, rawJson: _deepCopyJsonMap(json));
  }
  try {
    return codec.fromJson(json);
  } on ReportFormatException {
    rethrow;
  } catch (error) {
    throw MalformedReportException('Malformed "$typeKey" element: $error');
  }
}
```

A structural fault — no `type` string, or a codec that throws on its own fields — is
fatal; an unrecognized type is not a fault at all. The registry is also the only
extension point for a new element type, and today it extends the library rather than a
consumer: `lib/jet_print.dart` exports `JetReportFormat`, `ReportFormatException`,
`UnknownElement` and `UnknownScopeNode` but neither codec type, and `JetReportFormat`
builds its registry privately.

What that extension point buys is proven, and it is narrower than it sounds:
`test/rendering/elements/persisted_extension_test.dart` gives a `StarElement` its
own `ElementCodec` and `ElementRenderer`, registers both on an
`ElementTypeRegistry`, then round-trips it through `encodeDefinition` /
`decodeDefinition` and paints it — with **no edit anywhere under `lib/src/`**. It
reaches those registries through `package:jet_print/src/…` imports, which a
consumer cannot. No edits required; not open to everyone.

## What "preserved verbatim" preserves

Two types carry unrecognized JSON, and they preserve it differently.

```dart
// domain/serialization/element_codec.dart → ElementCodecRegistry.encode
if (element is UnknownElement) {
  return _deepCopyJsonMap(element.rawJson);
}

// domain/serialization/report_definition_codec.dart → _encodeNode
UnknownScopeNode(rawJson: final Map<String, Object?> raw) =>
  Map<String, Object?>.of(raw),
```

[`domain/unknown_element.dart`](../packages/jet_print/lib/src/domain/unknown_element.dart)
→ `UnknownElement` keeps the map, and `ElementCodecRegistry` deep-copies it on
decode *and* on encode, so a caller mutating the map it decoded from cannot reach the
preserved copy. It reads `id`, `bounds` and `name` best-effort, falling back to `''`,
`JetRect.zero` and `null`, only so the thing can be drawn as
`rendering/elements/renderers/unknown_element_renderer.dart`'s placeholder.

The three edits the rule names are inert, and inert the same way: `withBounds`,
`withName` and `withVisible` — the polymorphic move/resize, rename and hide
primitives every designer command goes through — are each `=> this`. No path writes a
new position into the preserved map, because no path writes anything into it.

`domain/unknown_scope_node.dart` → `UnknownScopeNode` is the same idea one level up,
for an unrecognized `kind`, and preserves less tightly: the decoder hands it
`Map.unmodifiable(json)`, which freezes only the top level, and the encoder returns
`Map.of(raw)`, a shallow copy whose source comment gives the reason — handing back
`raw` would throw `UnsupportedError` in any caller post-processing the output. Nested
containers are the decoder's own objects; the dartdoc says do not mutate them.

Nothing offers to edit one, either. It carries no id this build can read, so
`designer/controller/band_walker.dart` → `reorderScopeNode` never matches it (it keeps
its relative position while siblings move around it) and the Outline's `rows.dart` adds
no row; every tree-rebuilding switch there passes it through as `=> n`, with a comment
recording why that arm is not a `break` — a `break` would delete the node on the next
designer edit. `validate()` reports it as **info**.

One clarification on the phrase, which the rule, several dartdocs and three test names
all use. The round-trip tests in `test/domain/serialization/` compare *maps* — the
re-encoded definition against the original under `equals`, deep value equality,
insensitive to key order — with one exception that matters: `written_by_1_1_0_test.dart`
compares JSON text, against two chart reports 1.1.0 itself wrote. For unknown nodes key
order survives mechanically, both copy paths rebuilding the map in iteration order; it
is not what is pinned.

## Forward only

`domain/serialization/migration.dart` → `SchemaMigration` is two members: the version
it upgrades *from*, and a pure `upgrade` map→map that must not mutate its input.
`runMigrations` loops one version at a time, picks the migration whose `fromVersion`
matches the step, and throws a `MalformedReportException` naming the step when none is
registered. There is no downgrade direction: `to` is always the current constant.

One migration exists, `V1ToV2Migration`, which page 01 already cited for what it
reveals about the pre-tree model. As a *format* change it is pure map surgery: element
maps are carried into their new band positions undecoded, and the output is stamped
`'schemaVersion': 2`. It is also where "lossless" stops being a property of migration
— it keeps the *first* band of each chrome slot and the first header/footer per group
name, rebuilding each band from `height` and `elements` alone, so a v1 document with
two page headers loses one. An upgrade, not a round-trip.

Adding a schema version means bumping `kReportDefinitionSchemaVersion` — the newest
version `decodeDefinition` accepts — and recording it in
`packages/jet_print/CHANGELOG.md`. A version that keeps the shape, as `3` and `4` did,
needs no migration: `schemaVersionFor` stamps it on the documents it is for, which
`test/domain/serialization/continuous_schema_version_test.dart` pins for `3` and
`chart_schema_version_test.dart`, beside it, for `4`. Give each such version a
constant of its own there: returning the newest one would restamp every roll report at
the next bump. A version that changes the shape needs the `N → N+1` migration, added to
`JetReportFormat`'s `_definitionMigrations`, *and* raising
`kReportDefinitionBaselineSchemaVersion` to the new shape: the decoder migrates only
documents below the baseline, and migrates them *to* it, so with the baseline left where
it was the new step never runs. No standing test catches a forgotten baseline; the new
migration's own decode test does, written the way
`test/domain/serialization/migration_v1_to_v2_test.dart` decodes each v1 fixture through
`JetReportFormat`, not through the migration alone. `runMigrations` then walks every
step from the document's version, so the `2 → 3` and `3 → 4` steps that roll paper and
charts never needed must exist too, as identities — a missing step throws, as
`test/domain/serialization/migration_test.dart` pins — and `schemaVersionFor` must stamp
the new version on every document. The rule names the migration and the entry.

## Why it is like this, and the alternative rejected

The short alternative is to reject what you do not understand: no `type` in the
registry, no `kind` in the switch, throw. Defensible for a wire protocol, wrong for a
document — the file is the user's work, and a build that refuses it turns a
colleague's newer designer, or a plugin someone uninstalled, into a file nobody can
open. The softer version — drop the node, open the rest — is worse: it opens cleanly,
looks right, and deletes on the next save, which is the `band_walker.dart` comment's
point at a smaller scale.

The cost is paid in editability, openly rather than approximated. An unknown element
could plausibly be moved — `bounds` is right there, and rewriting two numbers looks
harmless — but nothing here knows whether that map holds a second copy of its geometry
or a constraint tying it to a sibling. The no-op is the only edit that cannot be wrong.

## Run it

```bash
flutter test packages/jet_print/test/domain/serialization/
flutter test packages/jet_print/test/designer/controller/band_walker_test.dart
```

The first directory is what the rule names as its enforcement, and the interesting
cases are negative: a missing `schemaVersion` and a version one greater than the build
both throw; an unregistered `type` decodes to an `UnknownElement` and re-encodes to the
map it came from, even after that source map's nested list and bounds were mutated
underneath it. The second pins survival through a real *designer edit* — `addGroup`,
through the tree rebuilders — with the node's `rawJson` intact afterwards.

## Trap

**The built-in element types are enumerated twice, and adding one to a single list
fails an architecture test.**
`domain/serialization/built_in_element_codecs.dart` → `registerBuiltInElementCodecs`
is codec-only, and is what the persistence paths use: `JetReportFormat`'s registry,
and `designer/controller/element_clone.dart` → `cloneElement`, the duplicate/paste
primitive that round-trips an element through a registry of its own.
`rendering/elements/built_in_element_renderers.dart` → `registerBuiltInElementTypes`
pairs each codec with a renderer under one explicitly-typed `register<E>` call, and is
what the render paths use. The two cannot be collapsed, because `domain/` may not
import `rendering/`, so
`test/architecture/built_in_element_registration_test.dart` compares their key sets
instead and its failure names the direction you missed: a type absent from the paired
list saves but draws as the Unknown placeholder, and one absent from the codec-only
list renders, previews and exports yet throws on save and on duplicate — which is how
`chart` once shipped.

## Next

That closes the spine: a report defined, bound, paginated, framed, painted, and now
written and read back. What it has not covered is the surface a person actually touches
— the canvas, the command stack behind undo/redo, the inspectors, and how an edit
becomes a new definition without the designer forming a second opinion about how a
report looks. That sequence begins at `07-designer-loop.md`.
