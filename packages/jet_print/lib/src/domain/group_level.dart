/// A first-class group level of a scope that *owns* its header/footer bands and
/// pagination flags.
///
/// Part of the reified report model. Replaces [ReportGroup] +
/// loose `groupHeader`/`groupFooter` bands: the group is a single addressable
/// entity, so its flags have exactly one home (fixing the 023 "same flag on
/// both header and footer band" smell). Variables reference a group by its
/// stable [id], not its [name].
library;

import 'band.dart';
import 'copy_support.dart';
import 'value_equality.dart';

/// An immutable group definition keyed by [key]; when the key changes between
/// consecutive rows the group "breaks", its [footer] then [header] reprint, and
/// its group-scoped variables reset. Outermost-first within a scope.
class GroupLevel with ValueEquality {
  /// Creates a group identified by [id], named [name], keyed by [key].
  const GroupLevel({
    required this.id,
    required this.name,
    required this.key,
    this.header,
    this.footer,
    this.keepTogether = false,
    this.reprintHeaderOnEachPage = false,
    this.startNewPage = false,
  });

  /// Stable identity and the group's only key: unique across the report
  /// (validation invariant I1), **the reference target for
  /// `ReportVariable.resetGroup`**, and what the engine matches a group's
  /// header, footer and breaks by.
  final String id;

  /// Display label only: shown in the designer, in diagnostics and as
  /// `ElementPrintContext.bandName`, never matched. It may repeat, and
  /// renaming a group changes nothing the report prints (#100) — unless a
  /// host's `onElementPrint` callback prints from `bandName`.
  final String name;

  /// The grouping-key expression (005a syntax); must parse.
  ///
  /// The group breaks whenever the key differs from the previous row's, and
  /// nothing sorts the rows: **the data source must already be ordered by
  /// this key** (within its parent group's key, for an inner level). Unsorted,
  /// the group prints once per run of equal keys, so a key that comes back
  /// prints its group again. Render reports that case as a warning, once per
  /// group level, naming the key; it does not reorder anything.
  final String key;

  /// The band printed when the group opens, or null.
  ///
  /// An aggregate such as `SUM($F{amount})` here is the total of the whole group,
  /// as in [footer]. Every other field has its value from the group's first row,
  /// and so has every variable in a root group; a variable does not change
  /// within a nested list.
  final Band? header;

  /// The band printed when the group closes, or null.
  final Band? footer;

  /// Keep this group's whole instance on one page when it fits a fresh page.
  final bool keepTogether;

  /// Reprint [header] atop each continuation page the group spans.
  final bool reprintHeaderOnEachPage;

  /// Start every instance after the first on a fresh page.
  ///
  /// The page starts at the group's [header], so a group that prints none starts
  /// no page; the same holds for [keepTogether] and [reprintHeaderOnEachPage].
  ///
  /// For a group of a nested list that is the first of each parent record, so
  /// the first VAT rate stays below its invoice's heading. Only a root group's
  /// page starts a new section, where carried totals and section page numbers
  /// start over.
  final bool startNewPage;

  /// Returns a copy with the given fields replaced.
  ///
  /// [header] and [footer] are nullable slots, so they take a thunk: omit to
  /// preserve, pass `() => band` to replace (`() => null` clears).
  GroupLevel copyWith({
    String? id,
    String? name,
    String? key,
    Band? Function()? header,
    Band? Function()? footer,
    bool? keepTogether,
    bool? reprintHeaderOnEachPage,
    bool? startNewPage,
  }) =>
      GroupLevel(
        id: id ?? this.id,
        name: name ?? this.name,
        key: key ?? this.key,
        header: pick(header, this.header),
        footer: pick(footer, this.footer),
        keepTogether: keepTogether ?? this.keepTogether,
        reprintHeaderOnEachPage:
            reprintHeaderOnEachPage ?? this.reprintHeaderOnEachPage,
        startNewPage: startNewPage ?? this.startNewPage,
      );

  @override
  List<Object?> get props => <Object?>[
        id,
        name,
        key,
        header,
        footer,
        keepTogether,
        reprintHeaderOnEachPage,
        startNewPage,
      ];

  @override
  String toString() => 'GroupLevel($id, "$name", key: "$key"'
      '${keepTogether ? ', keepTogether' : ''}'
      '${reprintHeaderOnEachPage ? ', reprintHeaderOnEachPage' : ''}'
      '${startNewPage ? ', startNewPage' : ''})';
}
