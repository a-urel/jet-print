/// A data-iteration scope and its ordered, heterogeneous contents.
///
/// Part of the reified report model. A [DetailScope] is either the
/// master/root scope (`collectionField == null`) or a nested scope iterating a
/// child collection. Its [children] are an **ordered** list of [ScopeNode]s, so
/// the authored interleaving of per-row bands and sub-scopes (e.g. "meta band →
/// lines scope → total band") is preserved through migration and editing.
library;

import 'band.dart';
import 'copy_support.dart';
import 'crosstab/crosstab.dart';
import 'group_level.dart';
import 'scope_total.dart';
import 'value_equality.dart';

part 'unknown_scope_node.dart';

/// One entry in a [DetailScope]'s ordered contents: a per-row [Band] (wrapped
/// in [BandNode]), a nested [DetailScope] (wrapped in [NestedScope]), a
/// crosstab block (wrapped in [CrosstabNode]), or a node whose `kind` this
/// build does not recognize (wrapped in [UnknownScopeNode]).
/// Sealed, so traversal pattern-matches exhaustively with no default arm.
sealed class ScopeNode {
  /// Const base constructor.
  const ScopeNode();
}

/// A per-row band rendered within the owning scope.
final class BandNode extends ScopeNode with ValueEquality {
  /// Wraps [band] as a scope child.
  const BandNode(this.band);

  /// The band rendered once per row of the owning scope.
  final Band band;

  @override
  List<Object?> get props => <Object?>[band];

  @override
  String toString() => 'BandNode(${band.id})';
}

/// A nested collection scope rendered within the owning scope.
final class NestedScope extends ScopeNode with ValueEquality {
  /// Wraps [scope] as a scope child.
  const NestedScope(this.scope);

  /// The nested scope iterating a child collection.
  final DetailScope scope;

  @override
  List<Object?> get props => <Object?>[scope];

  @override
  String toString() => 'NestedScope(${scope.id})';
}

/// A crosstab block rendered within the owning scope.
///
/// Unlike a [BandNode], a crosstab is **not** per-row: it folds the scope's rows
/// as they stream and prints once — before the row loop when it precedes every
/// row-producing sibling, otherwise after it.
final class CrosstabNode extends ScopeNode with ValueEquality {
  /// Wraps [crosstab] as a scope child.
  const CrosstabNode(this.crosstab);

  /// The crosstab printed once within the owning scope.
  final Crosstab crosstab;

  @override
  List<Object?> get props => <Object?>[crosstab];

  @override
  String toString() => 'CrosstabNode(${crosstab.id})';
}

/// An immutable data-iteration scope: the master/root (`collectionField` null)
/// or a nested collection. Owns its [groups] and an ordered list of [children].
class DetailScope with ValueEquality {
  /// Creates a scope identified by [id]. A non-null [collectionField] makes it a
  /// nested scope iterating that child collection.
  const DetailScope({
    required this.id,
    this.collectionField,
    this.groups = const <GroupLevel>[],
    this.children = const <ScopeNode>[],
    this.footer,
    this.totals = const <ScopeTotal>[],
  });

  /// Stable identity.
  final String id;

  /// The nested-collection field this scope iterates, or null for the root.
  final String? collectionField;

  /// Group levels owned by this scope, outermost-first.
  ///
  /// They group this scope's own rows: the report's on the root, and on a nested
  /// scope one parent record's, such as an invoice's lines by VAT rate. Those
  /// start over with every parent record, and their rows must already be ordered
  /// by [GroupLevel.key]. A `ReportVariable` can reset only on a root group.
  final List<GroupLevel> groups;

  /// Ordered, heterogeneous contents — per-row bands, nested scopes, and
  /// crosstab blocks (plus any node kind this build doesn't recognize,
  /// preserved verbatim), preserving authored interleaving.
  final List<ScopeNode> children;

  /// Emitted once after this scope's rows — the structural home of a collection
  /// total. Null on the root scope.
  final Band? footer;

  /// Named roll-up totals this scope publishes onto its parent row;
  /// empty on the root.
  final List<ScopeTotal> totals;

  /// Returns a copy with the given fields replaced.
  ///
  /// [collectionField] and [footer] are nullable slots, so they take a thunk:
  /// omit to preserve, pass `() => value` to replace (`() => null` clears).
  DetailScope copyWith({
    String? id,
    String? Function()? collectionField,
    List<GroupLevel>? groups,
    List<ScopeNode>? children,
    Band? Function()? footer,
    List<ScopeTotal>? totals,
  }) =>
      DetailScope(
        id: id ?? this.id,
        collectionField: pick(collectionField, this.collectionField),
        groups: groups ?? this.groups,
        children: children ?? this.children,
        footer: pick(footer, this.footer),
        totals: totals ?? this.totals,
      );

  @override
  List<Object?> get props =>
      <Object?>[id, collectionField, groups, children, footer, totals];

  @override
  String toString() => 'DetailScope($id'
      '${collectionField == null ? '' : ', collection: $collectionField'}, '
      '${groups.length} group(s), ${children.length} child(ren)'
      '${footer == null ? '' : ', footer: ${footer!.id}'}'
      '${totals.isEmpty ? '' : ', ${totals.length} total(s)'})';
}
