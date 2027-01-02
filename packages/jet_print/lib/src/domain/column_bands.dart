/// How many columns a page has, for the code that lays out or checks the column
/// header and footer (`docs/decisions/0014`).
library;

import 'column_layout.dart';
import 'report_definition.dart';

/// The column layout [def]'s pages are divided by, or null when the rows run in
/// one column: [def] is no label grid, or its grid has a single column.
ColumnLayout? multiColumnLayout(ReportDefinition def) {
  final ColumnLayout? layout = def.soleDetailBand?.columnLayout;
  return layout != null && layout.columnCount > 1 ? layout : null;
}
