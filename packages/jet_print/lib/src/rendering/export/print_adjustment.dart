/// One printer's correction to where a page lands on the paper.
library;

import '../../domain/value_equality.dart';

/// Moves and scales what is printed, to match how one printer feeds its paper.
///
/// Pass it to `JetReportExporter.toPdf` or `JetReportPrinter.printReport`. It
/// belongs to a printer and not to a report, so it is never saved in the report
/// file: the app keeps one for each printer.
///
/// ```dart
/// // This printer prints 2 mm too far left and 1.5 mm too low.
/// printer.printReport(report,
///     adjustment: const PrintAdjustment.mm(x: 2, y: -1.5));
/// ```
///
/// The page keeps its size, and what is moved past its edge is cut off.
class PrintAdjustment with ValueEquality {
  /// Creates an adjustment from an offset in points, 1/72 inch.
  const PrintAdjustment({this.dx = 0, this.dy = 0, this.scale = 1});

  /// Creates an adjustment from an offset in millimetres: [x] to the right and
  /// [y] down.
  const PrintAdjustment.mm({double x = 0, double y = 0, this.scale = 1})
      : dx = x * 72 / 25.4,
        dy = y * 72 / 25.4;

  /// Prints the page as it is.
  static const PrintAdjustment none = PrintAdjustment();

  /// How far to move the content to the right, in points; negative for left.
  final double dx;

  /// How far to move the content down, in points; negative for up.
  final double dy;

  /// The factor to scale the content by, about the top left corner of the page,
  /// before it is moved. 1 keeps its size. It must be above zero.
  final double scale;

  @override
  List<Object?> get props => <Object?>[dx, dy, scale];

  @override
  String toString() => 'PrintAdjustment($dx, $dy, x$scale)';
}
