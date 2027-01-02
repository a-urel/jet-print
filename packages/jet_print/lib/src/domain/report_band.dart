/// Horizontal bands — the vertical structure of a banded report.
library;

/// The role a band plays in the report's vertical flow. The renderer
/// decides repetition/placement per type; here it is pure structure.
enum BandType {
  /// Printed once at the very start of the report.
  title,

  /// Repeated at the top of every page.
  pageHeader,

  /// Repeated on every page below the page header, above each column.
  columnHeader,

  /// Printed when a group's key changes (before its details).
  groupHeader,

  /// Repeated once per data row.
  detail,

  /// Printed when a group ends (after its details).
  groupFooter,

  /// Repeated on every page above the page footer, below each column.
  columnFooter,

  /// Repeated at the bottom of every page.
  pageFooter,

  /// Printed once at the very end of the report.
  summary,

  /// Drawn behind everything else on every page, such as a frame or a
  /// letterhead. For a watermark use `PageFurniture.watermark`.
  background,

  /// Printed instead of details when the data set is empty.
  noData,
}
