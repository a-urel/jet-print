/// Tree navigation + transformation over a [ReportDefinition].
///
/// The reified model replaces the flat `template.bands` list, so the designer
/// can no longer address a band by integer index or scan one list. These pure
/// helpers are the single place that knows how to walk the furniture + body +
/// scope tree, so commands, panels, the canvas, and id seeding don't each
/// re-implement the recursion. All functions are non-mutating: transforms
/// return a new [ReportDefinition].
library;

import '../../domain/band.dart';
import '../../domain/crosstab/crosstab.dart';
import '../../domain/crosstab/crosstab_group.dart';
import '../../domain/crosstab/crosstab_measure.dart';
import '../../domain/detail_scope.dart';
import '../../domain/group_level.dart';
import '../../domain/report_band.dart' show BandType;
import '../../domain/report_definition.dart';
import '../../domain/report_element.dart';

/// Applies [transform] to **every** [Band] in [def] (furniture slots, body
/// once-bands, group headers/footers, and scope band nodes — recursively),
/// returning a new definition with the same structure.
ReportDefinition mapBands(ReportDefinition def, Band Function(Band) transform) {
  Band? slot(Band? b) => b == null ? null : transform(b);

  // Every rebuild funnels through copyWith so fields this walker doesn't know
  // about (totals, watermark, a future addition) carry over by construction —
  // rebuilding field-by-field here has silently dropped fields before.
  GroupLevel group(GroupLevel g) => g.copyWith(
        header: () => slot(g.header),
        footer: () => slot(g.footer),
      );

  late final DetailScope Function(DetailScope) scope;
  ScopeNode node(ScopeNode n) => switch (n) {
        BandNode(band: final Band b) => BandNode(transform(b)),
        NestedScope(scope: final DetailScope s) => NestedScope(scope(s)),
        CrosstabNode() => n, // a crosstab owns no bands to transform
        // Identity pass-through: this rebuilds DetailScope.children, so a
        // `break` would silently drop the node from the tree instead of
        // preserving it.
        UnknownScopeNode() => n,
      };
  scope = (DetailScope s) => s.copyWith(
        groups: <GroupLevel>[for (final GroupLevel g in s.groups) group(g)],
        children: <ScopeNode>[for (final ScopeNode n in s.children) node(n)],
        // A nested scope's footer is a band too — map it through
        // [transform].
        footer: () => slot(s.footer),
      );

  return def.copyWith(
    furniture: def.furniture.copyWith(
      pageHeader: () => slot(def.furniture.pageHeader),
      pageFooter: () => slot(def.furniture.pageFooter),
      columnHeader: () => slot(def.furniture.columnHeader),
      columnFooter: () => slot(def.furniture.columnFooter),
      background: () => slot(def.furniture.background),
    ),
    body: def.body.copyWith(
      title: () => slot(def.body.title),
      summary: () => slot(def.body.summary),
      noData: () => slot(def.body.noData),
      root: scope(def.body.root),
    ),
  );
}

/// Replaces the band whose id is [bandId] by mapping it through [transform];
/// every other band is preserved referentially. A no-op if no band matches.
ReportDefinition updateBand(
        ReportDefinition def, String bandId, Band Function(Band) transform) =>
    mapBands(def, (Band b) => b.id == bandId ? transform(b) : b);

/// Replaces the element with id [elementId] — in whatever band holds it — by
/// mapping it through [transform], leaving its band's other elements and order
/// intact. The single primitive behind the element-mutation commands (set text,
/// style, binding, format, …); a [transform] that returns its argument
/// unchanged (e.g. wrong element type) yields a value-equal definition, which
/// the controller's commit treats as a no-op.
ReportDefinition updateElement(ReportDefinition def, String elementId,
        ReportElement Function(ReportElement) transform) =>
    mapBands(
        def,
        (Band b) => b.elements.any((ReportElement e) => e.id == elementId)
            ? b.copyWith(elements: <ReportElement>[
                for (final ReportElement e in b.elements)
                  if (e.id == elementId) transform(e) else e,
              ])
            : b);

/// Applies [transform] to every [GroupLevel] in [def] (currently the master
/// scope's levels; recurses nested scopes too), returning a new definition.
ReportDefinition mapGroups(
    ReportDefinition def, GroupLevel Function(GroupLevel) transform) {
  // Group mapping touches no bands; copyWith carries every other scope field
  // (footer, totals, …) through unchanged by construction.
  DetailScope scope(DetailScope s) => s.copyWith(
        groups: <GroupLevel>[for (final GroupLevel g in s.groups) transform(g)],
        children: <ScopeNode>[
          for (final ScopeNode n in s.children)
            switch (n) {
              BandNode() => n,
              NestedScope(scope: final DetailScope inner) =>
                NestedScope(scope(inner)),
              CrosstabNode() => n, // not a scope; must survive the rebuild
              // Identity pass-through: this rebuilds DetailScope.children, so
              // a `break` would silently drop the node from the tree instead
              // of preserving it.
              UnknownScopeNode() => n,
            },
        ],
      );
  return def.copyWith(body: def.body.copyWith(root: scope(def.body.root)));
}

/// Replaces the group whose id is [groupId] by mapping it through [transform].
/// A no-op if no group matches.
ReportDefinition updateGroup(ReportDefinition def, String groupId,
        GroupLevel Function(GroupLevel) transform) =>
    mapGroups(def, (GroupLevel g) => g.id == groupId ? transform(g) : g);

/// Every band in [def], in a stable structural order (furniture, body
/// once-bands, then the scope tree). Order is deterministic but not visual —
/// callers that need visual order build it from the structure directly.
Iterable<Band> allBands(ReportDefinition def) sync* {
  final List<Band> out = <Band>[];
  void addScope(DetailScope s) {
    for (final GroupLevel g in s.groups) {
      if (g.header != null) out.add(g.header!);
      if (g.footer != null) out.add(g.footer!);
    }
    for (final ScopeNode n in s.children) {
      switch (n) {
        case BandNode(band: final Band b):
          out.add(b);
        case NestedScope(scope: final DetailScope inner):
          addScope(inner);
        case CrosstabNode():
          break; // a crosstab owns no bands
        case UnknownScopeNode():
          break; // an unknown node's bands, if any, are opaque
      }
    }
    if (s.footer != null) out.add(s.footer!);
  }

  for (final Band? b in <Band?>[
    def.furniture.pageHeader,
    def.furniture.pageFooter,
    def.furniture.columnHeader,
    def.furniture.columnFooter,
    def.furniture.background,
    def.body.title,
    def.body.summary,
    def.body.noData,
  ]) {
    if (b != null) out.add(b);
  }
  addScope(def.body.root);
  yield* out;
}

/// Every stable id in [def] — band ids, element ids, scope ids, group ids, and
/// a crosstab's own id plus its row/column group and measure ids. Used to seed
/// collision-free id minting (a new band/group/scope id — or, once designer
/// authoring mints them, a crosstab group/measure id — must not clash with any
/// existing one).
Iterable<String> allIds(ReportDefinition def) {
  final List<String> out = <String>[];
  for (final Band b in allBands(def)) {
    out.add(b.id);
    for (final ReportElement e in b.elements) {
      out.add(e.id);
    }
  }
  void walk(DetailScope s) {
    out.add(s.id);
    for (final GroupLevel g in s.groups) {
      out.add(g.id);
    }
    for (final ScopeNode n in s.children) {
      switch (n) {
        case BandNode():
          break; // band ids come from allBands above
        case NestedScope(scope: final DetailScope inner):
          walk(inner);
        case CrosstabNode(crosstab: final Crosstab ct):
          out.add(ct.id); // minting must not reuse it
          // Nor may it reuse a group/measure id minted from the same factory —
          // designer authoring mints those from `ElementIdFactory` too.
          for (final CrosstabGroup g in ct.rowGroups) {
            out.add(g.id);
          }
          for (final CrosstabGroup g in ct.columnGroups) {
            out.add(g.id);
          }
          for (final CrosstabMeasure m in ct.measures) {
            out.add(m.id);
          }
        case UnknownScopeNode():
          break; // an unknown node's ids are opaque; minting can't collide
      }
    }
  }

  walk(def.body.root);
  return out;
}

/// The band with id [bandId], or null.
Band? findBand(ReportDefinition def, String bandId) {
  for (final Band b in allBands(def)) {
    if (b.id == bandId) return b;
  }
  return null;
}

/// The band that contains the element with id [elementId], or null.
Band? findBandOfElement(ReportDefinition def, String elementId) {
  for (final Band b in allBands(def)) {
    for (final ReportElement e in b.elements) {
      if (e.id == elementId) return b;
    }
  }
  return null;
}

/// The [GroupLevel] with id [groupId], or null.
GroupLevel? findGroup(ReportDefinition def, String groupId) {
  GroupLevel? search(DetailScope s) {
    for (final GroupLevel g in s.groups) {
      if (g.id == groupId) return g;
    }
    for (final ScopeNode n in s.children) {
      switch (n) {
        case BandNode():
          break; // a band holds no groups
        case NestedScope(scope: final DetailScope inner):
          final GroupLevel? found = search(inner);
          if (found != null) return found;
        case CrosstabNode():
          break; // a crosstab owns no groups
        case UnknownScopeNode():
          break; // an unknown node's contents are opaque; it holds no groups
      }
    }
    return null;
  }

  return search(def.body.root);
}

/// The [DetailScope] with id [scopeId], or null.
DetailScope? findScope(ReportDefinition def, String scopeId) {
  DetailScope? search(DetailScope s) {
    if (s.id == scopeId) return s;
    for (final ScopeNode n in s.children) {
      switch (n) {
        case BandNode():
          break; // a band is not a nested scope
        case NestedScope(scope: final DetailScope inner):
          final DetailScope? found = search(inner);
          if (found != null) return found;
        case CrosstabNode():
          break; // a crosstab is not a nested scope
        case UnknownScopeNode():
          break; // an unknown node is opaque; it is not a nested scope
      }
    }
    return null;
  }

  return search(def.body.root);
}

/// The [DetailScope] that owns band [bandId] — the scope holding it as a per-row
/// [BandNode], or whose group header/footer it is — or null if the band is not
/// in the scope tree (furniture or a body once-band live outside it).
DetailScope? findScopeOfBand(ReportDefinition def, String bandId) {
  DetailScope? search(DetailScope s) {
    for (final GroupLevel g in s.groups) {
      if (g.header?.id == bandId || g.footer?.id == bandId) return s;
    }
    if (s.footer?.id == bandId) return s;
    for (final ScopeNode n in s.children) {
      switch (n) {
        case BandNode(band: final Band b):
          if (b.id == bandId) return s;
        case NestedScope(scope: final DetailScope inner):
          final DetailScope? found = search(inner);
          if (found != null) return found;
        case CrosstabNode():
          break; // a crosstab owns no bands
        case UnknownScopeNode():
          break; // an unknown node's bands, if any, are opaque
      }
    }
    return null;
  }

  return search(def.body.root);
}

/// The [GroupLevel] whose header or footer is band [bandId], or null when the
/// band is not a group band. Lets the Properties panel resolve a band's group
/// from its position alone — no role inference from `type` + group name.
GroupLevel? findGroupOfBand(ReportDefinition def, String bandId) {
  GroupLevel? search(DetailScope s) {
    for (final GroupLevel g in s.groups) {
      if (g.header?.id == bandId || g.footer?.id == bandId) return g;
    }
    for (final ScopeNode n in s.children) {
      switch (n) {
        case BandNode():
          break; // a band cannot hold a group
        case NestedScope(scope: final DetailScope inner):
          final GroupLevel? found = search(inner);
          if (found != null) return found;
        case CrosstabNode():
          break; // a crosstab cannot hold a group
        case UnknownScopeNode():
          break; // an unknown node's contents are opaque; it holds no groups
      }
    }
    return null;
  }

  return search(def.body.root);
}

/// Whether the band [bandId] is the footer of a list, [DetailScope.footer],
/// rather than of a group: both have the type [BandType.groupFooter].
bool isListFooter(ReportDefinition def, String bandId) {
  final List<DetailScope> path = scopePathToBand(def, bandId);
  return path.isNotEmpty && path.last.footer?.id == bandId;
}

/// The chain of scopes from the root down to (and including) the scope that
/// owns band [bandId], outermost-first. Empty when the band is not in the scope
/// tree (furniture / once-bands, which resolve against the root/master schema).
/// Used to compute the data fields in scope for a band (each scope's
/// `collectionField` descends the schema one level).
List<DetailScope> scopePathToBand(ReportDefinition def, String bandId) {
  final List<DetailScope> result = <DetailScope>[];
  bool search(DetailScope s, List<DetailScope> trail) {
    final List<DetailScope> here = <DetailScope>[...trail, s];
    for (final GroupLevel g in s.groups) {
      if (g.header?.id == bandId || g.footer?.id == bandId) {
        result.addAll(here);
        return true;
      }
    }
    if (s.footer?.id == bandId) {
      result.addAll(here);
      return true;
    }
    for (final ScopeNode n in s.children) {
      switch (n) {
        case BandNode(band: final Band b):
          if (b.id == bandId) {
            result.addAll(here);
            return true;
          }
        case NestedScope(scope: final DetailScope inner):
          if (search(inner, here)) return true;
        case CrosstabNode():
          break; // a crosstab owns no bands
        case UnknownScopeNode():
          break; // an unknown node's bands, if any, are opaque
      }
    }
    return false;
  }

  search(def.body.root, const <DetailScope>[]);
  return result;
}

/// The chain of scopes from the root down to (and including) the scope with id
/// [scopeId], outermost-first. Empty when no scope matches. Lets the designer
/// compute a nested scope's parent field scope (its valid collection bindings).
List<DetailScope> scopePathToScope(ReportDefinition def, String scopeId) {
  final List<DetailScope> result = <DetailScope>[];
  bool search(DetailScope s, List<DetailScope> trail) {
    final List<DetailScope> here = <DetailScope>[...trail, s];
    if (s.id == scopeId) {
      result.addAll(here);
      return true;
    }
    for (final ScopeNode n in s.children) {
      switch (n) {
        case BandNode():
          break; // a band is not a nested scope
        case NestedScope(scope: final DetailScope inner):
          if (search(inner, here)) return true;
        case CrosstabNode():
          break; // a crosstab is not a nested scope
        case UnknownScopeNode():
          break; // an unknown node is opaque; it is not a nested scope
      }
    }
    return false;
  }

  search(def.body.root, const <DetailScope>[]);
  return result;
}

/// Applies [transform] to **every** [DetailScope] in [def] (bottom-up: each
/// scope's nested children are rebuilt before the scope itself is transformed),
/// returning a new definition. The single place structural scope edits — adding
/// a group/child, removing one — are expressed.
ReportDefinition mapScopes(
    ReportDefinition def, DetailScope Function(DetailScope) transform) {
  DetailScope visit(DetailScope s) {
    final List<ScopeNode> children = <ScopeNode>[
      for (final ScopeNode n in s.children)
        switch (n) {
          BandNode() => n,
          NestedScope(scope: final DetailScope inner) =>
            NestedScope(visit(inner)),
          CrosstabNode() => n, // not a scope; must survive the rebuild
          // Identity pass-through: this rebuilds DetailScope.children, so a
          // `break` would silently drop the node from the tree instead of
          // preserving it.
          UnknownScopeNode() => n,
        },
    ];
    return transform(s.copyWith(children: children));
  }

  return def.copyWith(body: def.body.copyWith(root: visit(def.body.root)));
}

/// Appends [group] to scope [scopeId]'s group levels. A no-op if no scope
/// matches.
ReportDefinition addGroup(
        ReportDefinition def, String scopeId, GroupLevel group) =>
    mapScopes(
        def,
        (DetailScope s) => s.id == scopeId
            ? s.copyWith(groups: <GroupLevel>[...s.groups, group])
            : s);

/// Removes the group [groupId] from whichever scope owns it. A no-op if absent.
ReportDefinition removeGroup(ReportDefinition def, String groupId) => mapScopes(
    def,
    (DetailScope s) => s.groups.any((GroupLevel g) => g.id == groupId)
        ? s.copyWith(
            groups: <GroupLevel>[
              for (final GroupLevel g in s.groups)
                if (g.id != groupId) g,
            ],
          )
        : s);

/// Appends [child] to scope [scopeId]'s children. A no-op if no scope matches.
ReportDefinition addScopeChild(
        ReportDefinition def, String scopeId, ScopeNode child) =>
    mapScopes(
        def,
        (DetailScope s) => s.id == scopeId
            ? s.copyWith(children: <ScopeNode>[...s.children, child])
            : s);

/// The [Crosstab] with id [crosstabId], or null.
Crosstab? findCrosstab(ReportDefinition def, String crosstabId) {
  Crosstab? search(DetailScope s) {
    for (final ScopeNode n in s.children) {
      switch (n) {
        case BandNode():
          break; // a band is not a crosstab
        case NestedScope(scope: final DetailScope inner):
          final Crosstab? found = search(inner);
          if (found != null) return found;
        case CrosstabNode(crosstab: final Crosstab ct):
          if (ct.id == crosstabId) return ct;
        case UnknownScopeNode():
          break; // opaque to this build
      }
    }
    return null;
  }

  return search(def.body.root);
}

/// The [DetailScope] holding crosstab [crosstabId] as a child, or null.
DetailScope? findScopeOfCrosstab(ReportDefinition def, String crosstabId) {
  DetailScope? search(DetailScope s) {
    for (final ScopeNode n in s.children) {
      switch (n) {
        case BandNode():
          break; // a band is not a crosstab
        case NestedScope(scope: final DetailScope inner):
          final DetailScope? found = search(inner);
          if (found != null) return found;
        case CrosstabNode(crosstab: final Crosstab ct):
          if (ct.id == crosstabId) return s;
        case UnknownScopeNode():
          break; // opaque to this build
      }
    }
    return null;
  }

  return search(def.body.root);
}

/// Rewrites every crosstab in the tree through [transform], leaving every other
/// node kind untouched. The single edit seam designer crosstab commands go
/// through (spec B), mirroring [mapBands] / [mapScopes].
ReportDefinition mapCrosstabs(
    ReportDefinition def, Crosstab Function(Crosstab) transform) {
  DetailScope visit(DetailScope s) => s.copyWith(
        children: <ScopeNode>[
          for (final ScopeNode n in s.children)
            switch (n) {
              BandNode() => n,
              NestedScope(scope: final DetailScope inner) =>
                NestedScope(visit(inner)),
              CrosstabNode(crosstab: final Crosstab ct) =>
                CrosstabNode(transform(ct)),
              // Identity pass-through: this rebuilds DetailScope.children, so
              // a `break` would silently drop the node from the tree.
              UnknownScopeNode() => n,
            },
        ],
      );

  return def.copyWith(body: def.body.copyWith(root: visit(def.body.root)));
}

/// Removes the crosstab [crosstabId] from whichever scope holds it. A no-op if
/// absent.
ReportDefinition removeCrosstab(ReportDefinition def, String crosstabId) =>
    mapScopes(
        def,
        (DetailScope s) => s.copyWith(
              children: <ScopeNode>[
                // Predicate, not dispatch: any other node kind correctly fails
                // this test.
                for (final ScopeNode n in s.children)
                  if (!(n is CrosstabNode && n.crosstab.id == crosstabId)) n,
              ],
            ));

/// Removes the nested scope [scopeId] from its parent's children. A no-op if
/// absent.
ReportDefinition removeScope(ReportDefinition def, String scopeId) => mapScopes(
    def,
    (DetailScope s) => s.copyWith(
          children: <ScopeNode>[
            // Predicate, not dispatch: any other node kind correctly fails
            // this test.
            for (final ScopeNode n in s.children)
              if (!(n is NestedScope && n.scope.id == scopeId)) n,
          ],
        ));

// --- Band lifecycle slot helpers -----------------

/// Whether [type] names a record-blind furniture slot (a page-level singleton).
bool isFurnitureType(BandType type) =>
    type == BandType.pageHeader ||
    type == BandType.pageFooter ||
    type == BandType.columnHeader ||
    type == BandType.columnFooter ||
    type == BandType.background;

/// Whether [type] names a body once-band slot (title / summary / no-data).
bool isOnceType(BandType type) =>
    type == BandType.title ||
    type == BandType.summary ||
    type == BandType.noData;

/// Whether [type] occupies a single slot addressable by type alone (furniture
/// or a body once-band) — the slots band add/remove/retype target directly.
bool isSingletonSlotType(BandType type) =>
    isFurnitureType(type) || isOnceType(type);

/// The band currently occupying the singleton slot for [type], or null when the
/// slot is empty (or [type] is not a singleton-slot type).
Band? bandInSlot(ReportDefinition def, BandType type) => switch (type) {
      BandType.pageHeader => def.furniture.pageHeader,
      BandType.pageFooter => def.furniture.pageFooter,
      BandType.columnHeader => def.furniture.columnHeader,
      BandType.columnFooter => def.furniture.columnFooter,
      BandType.background => def.furniture.background,
      BandType.title => def.body.title,
      BandType.summary => def.body.summary,
      BandType.noData => def.body.noData,
      _ => null,
    };

/// Sets (or, when [band] is null, clears) the singleton slot for [type]. The
/// slot thunks are always supplied, so a null [band] genuinely clears the
/// slot. A no-op for a non-singleton [type].
ReportDefinition setSlotBand(ReportDefinition def, BandType type, Band? band) {
  Band? Function()? put(BandType slot) => type == slot ? () => band : null;
  if (isFurnitureType(type)) {
    return def.copyWith(
      furniture: def.furniture.copyWith(
        pageHeader: put(BandType.pageHeader),
        pageFooter: put(BandType.pageFooter),
        columnHeader: put(BandType.columnHeader),
        columnFooter: put(BandType.columnFooter),
        background: put(BandType.background),
      ),
    );
  }
  if (isOnceType(type)) {
    return def.copyWith(
      body: def.body.copyWith(
        title: put(BandType.title),
        summary: put(BandType.summary),
        noData: put(BandType.noData),
      ),
    );
  }
  return def;
}

/// Sets (or, when [band] is null, clears) group [groupId]'s [header]/footer
/// band. The slot thunk is always supplied, so a null [band] clears the slot.
ReportDefinition setGroupBand(ReportDefinition def, String groupId,
        {required bool header, required Band? band}) =>
    updateGroup(
      def,
      groupId,
      (GroupLevel g) => header
          ? g.copyWith(header: () => band)
          : g.copyWith(footer: () => band),
    );

/// Removes the band with id [bandId] wherever it lives — a furniture slot, a
/// body once-band, a group header/footer, or a scope per-row [BandNode] —
/// returning the new definition. A no-op if no band matches.
ReportDefinition removeBandFromTree(ReportDefinition def, String bandId) {
  // Every rebuild funnels through copyWith: a matching slot is cleared with a
  // `() => null` thunk, everything else carries over by construction.
  Band? drop(Band? slot) => slot?.id == bandId ? null : slot;

  final PageFurniture f = def.furniture;
  if (f.pageHeader?.id == bandId ||
      f.pageFooter?.id == bandId ||
      f.columnHeader?.id == bandId ||
      f.columnFooter?.id == bandId ||
      f.background?.id == bandId) {
    return def.copyWith(
      furniture: f.copyWith(
        pageHeader: () => drop(f.pageHeader),
        pageFooter: () => drop(f.pageFooter),
        columnHeader: () => drop(f.columnHeader),
        columnFooter: () => drop(f.columnFooter),
        background: () => drop(f.background),
      ),
    );
  }
  final ReportBody b = def.body;
  if (b.title?.id == bandId ||
      b.summary?.id == bandId ||
      b.noData?.id == bandId) {
    return def.copyWith(
      body: b.copyWith(
        title: () => drop(b.title),
        summary: () => drop(b.summary),
        noData: () => drop(b.noData),
      ),
    );
  }
  // A group header/footer or a scope per-row band: rebuild each scope.
  // Removal may target the scope's own footer band.
  return mapScopes(def, (DetailScope s) {
    return s.copyWith(
      groups: <GroupLevel>[
        for (final GroupLevel g in s.groups)
          if (g.header?.id == bandId || g.footer?.id == bandId)
            g.copyWith(
              header: () => drop(g.header),
              footer: () => drop(g.footer),
            )
          else
            g,
      ],
      children: <ScopeNode>[
        // Predicate, not dispatch: any other node kind correctly fails this
        // test.
        for (final ScopeNode n in s.children)
          if (!(n is BandNode && n.band.id == bandId)) n,
      ],
      footer: () => drop(s.footer),
    );
  });
}

/// Moves the child node [nodeId] by [delta] positions within scope [scopeId]'s
/// ordered [DetailScope.children] (negative = toward the front), clamped to the
/// list bounds. A no-op if that scope has no such child, or the move clamps to
/// its current position.
///
/// Every node kind moves, addressed by its own id: a [BandNode] by its band id,
/// a [NestedScope] by its scope id, and a [CrosstabNode] by its crosstab id —
/// whose position is semantic, since a crosstab above the first row-producing
/// sibling prints once before the row loop and below it once after. An
/// [UnknownScopeNode] carries no id this build can read, so it never matches
/// (it still rides along in the list, keeping its relative position).
ReportDefinition reorderScopeNode(
        ReportDefinition def, String scopeId, String nodeId, int delta) =>
    mapScopes(def, (DetailScope s) {
      if (s.id != scopeId) return s;
      final int idx = s.children.indexWhere((ScopeNode n) => switch (n) {
            BandNode(band: final Band b) => b.id == nodeId,
            NestedScope(scope: final DetailScope inner) => inner.id == nodeId,
            CrosstabNode(crosstab: final Crosstab ct) => ct.id == nodeId,
            UnknownScopeNode() => false,
          });
      if (idx < 0) return s;
      final int target = (idx + delta).clamp(0, s.children.length - 1);
      if (target == idx) return s;
      final List<ScopeNode> children = <ScopeNode>[...s.children];
      final ScopeNode node = children.removeAt(idx);
      children.insert(target, node);
      // Reordering touches only [children]; copyWith carries every other
      // scope field through unchanged by construction.
      return s.copyWith(children: children);
    });
