/// The flat list of a report's bands, for code that asks something of each one
/// wherever it lives.
library;

import 'band.dart';
import 'detail_scope.dart';
import 'group_level.dart';
import 'report_definition.dart';

/// Every [Band] in [def], in document order (furniture, body once-bands, then
/// the scope tree).
List<Band> bandsOf(ReportDefinition def) {
  final List<Band> bands = <Band>[];
  void add(Band? b) {
    if (b != null) bands.add(b);
  }

  add(def.furniture.pageHeader);
  add(def.furniture.pageFooter);
  add(def.furniture.columnHeader);
  add(def.furniture.columnFooter);
  add(def.furniture.background);
  add(def.body.title);
  add(def.body.summary);
  add(def.body.noData);
  void walk(DetailScope s) {
    for (final GroupLevel g in s.groups) {
      add(g.header);
      add(g.footer);
    }
    add(s.footer);
    for (final ScopeNode node in s.children) {
      switch (node) {
        case BandNode(band: final Band b):
          add(b);
        case NestedScope(scope: final DetailScope child):
          walk(child);
        case CrosstabNode():
          break; // a crosstab owns no bands
        case UnknownScopeNode():
          break; // an unknown node's bands, if any, are opaque
      }
    }
  }

  walk(def.body.root);
  return bands;
}
