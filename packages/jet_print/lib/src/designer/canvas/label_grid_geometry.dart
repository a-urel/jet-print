/// Design-time geometry of a label grid's cells, for the canvas cue.
///
/// Pure data: given a definition and its [DesignTimeLayout], it produces the
/// first editable cell rect plus the read-only ghost cell rects that cue the
/// repeated grid. The active band's design rect spans the full content width
/// (the canvas does NOT narrow it — element drag/resize stay unchanged);
/// this overlay draws a cell at `columnWidth` and `columnCount - 1` ghosts at
/// pitch, clipped to the content's right edge. Nothing here changes layout.
library;

import 'dart:math' as math;

import '../../domain/band.dart';
import '../../domain/column_bands.dart';
import '../../domain/column_layout.dart';
import '../../domain/geometry.dart';
import '../../domain/report_definition.dart';
import 'design_time_layout.dart';

/// The first (editable) cell rect plus the read-only ghost cell rects.
typedef LabelGridCue = ({JetRect cell, List<JetRect> ghosts});

/// Computes the [LabelGridCue] for [def]'s active label band, or null when no
/// grid is active — i.e. the body is not a pure single-detail body, the sole
/// detail band has no [ColumnLayout], the layout has a non-positive cell width,
/// or the band has no design rect.
LabelGridCue? labelGridCue(ReportDefinition def, DesignTimeLayout layout) {
  final Band? band = def.soleDetailBand;
  final ColumnLayout? cl = band?.columnLayout;
  return band == null || cl == null ? null : _cue(band, cl, layout);
}

/// The same cue for the column header and footer, which print once over each of
/// the grid's columns (decision 0014). Empty with one column.
List<LabelGridCue> columnBandCues(
    ReportDefinition def, DesignTimeLayout layout) {
  final ColumnLayout? cl = multiColumnLayout(def);
  return <LabelGridCue>[
    if (cl != null)
      for (final Band? band in <Band?>[
        def.furniture.columnHeader,
        def.furniture.columnFooter,
      ])
        if (band != null)
          if (_cue(band, cl, layout) case final LabelGridCue cue) cue,
  ];
}

LabelGridCue? _cue(Band band, ColumnLayout cl, DesignTimeLayout layout) {
  if (cl.columnWidth <= 0) return null;
  final JetRect? rect = layout.bandRect(band.id);
  if (rect == null) return null;

  final double contentRight = rect.x + rect.width;
  final JetRect cell = JetRect(
    x: rect.x,
    y: rect.y,
    width: math.min(cl.columnWidth, rect.width),
    height: rect.height,
  );
  final List<JetRect> ghosts = <JetRect>[];
  final double pitch = cl.columnWidth + cl.columnSpacing;
  for (int i = 1; i < cl.columnCount; i++) {
    final double x = rect.x + i * pitch;
    if (x >= contentRight) break;
    final double w = math.min(cl.columnWidth, contentRight - x);
    if (w <= 0) break;
    ghosts.add(JetRect(x: x, y: rect.y, width: w, height: rect.height));
  }
  return (cell: cell, ghosts: ghosts);
}
