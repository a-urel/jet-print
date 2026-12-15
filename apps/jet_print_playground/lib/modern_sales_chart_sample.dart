/// The playground's sales-chart sample with the modern look: the same three
/// charts over the same data as `sales_chart_sample.dart`, so the two demos
/// can be compared side by side.
///
/// It is built from the classic sample instead of repeating it, which also
/// shows the one change an existing report needs: each chart's
/// [ChartElement.look].
library;

import 'package:jet_print/jet_print.dart';

import 'sales_chart_sample.dart';

/// [salesChartDefinition] with every chart set to [ChartLook.modern]. It binds
/// against the same [salesChartSchema].
ReportDefinition modernSalesChartDefinition() {
  final ReportDefinition classic = salesChartDefinition();
  final DetailScope root = classic.body.root;
  return classic.copyWith(
    name: 'Sales charts, modern look',
    body: classic.body.copyWith(
      root: root.copyWith(
        children: <ScopeNode>[
          for (final ScopeNode node in root.children)
            node is BandNode ? BandNode(_withModernCharts(node.band)) : node,
        ],
      ),
    ),
  );
}

Band _withModernCharts(Band band) => band.copyWith(
      elements: <ReportElement>[
        for (final ReportElement element in band.elements)
          element is ChartElement
              ? element.copyWith(look: ChartLook.modern)
              : element,
      ],
    );
