/// What the fill pass hands to layout so that a page header or footer can total
/// its page (decision 0011): for each aggregate, every row's value and the band
/// that row printed first. Which page a band lands on is known only after
/// pagination, so the folding itself happens there.
library;

import '../../domain/report_definition.dart';
import '../../domain/report_variable.dart';
import '../../expression/value.dart';

/// The per-row inputs of one page-furniture aggregate, in row order.
class PageTotalTrack {
  /// Creates an empty track folding by [calculation]. A non-null [fallback] is
  /// printed instead of any total: the operand was ambiguous.
  PageTotalTrack({required this.calculation, this.fallback});

  /// The fold strategy.
  final JetCalculation calculation;

  /// The value to show instead of a total, or null to fold [values].
  final JetValue? fallback;

  /// For each entry of [values], the index in `FilledReport.bands` of the band
  /// its row belongs to; -1 when the row printed nothing and no band came
  /// before it. Never decreases.
  final List<int> bandIndexes = <int>[];

  /// The operand's value per row. Blank and failed values are left out: they
  /// add nothing to a total, and the fill pass has reported the failures.
  final List<JetValue> values = <JetValue>[];

  /// Makes room for [count] bands inserted at [index] after rows were read.
  void shiftForInsertion(int index, int count) {
    for (int i = 0; i < bandIndexes.length; i++) {
      if (bandIndexes[i] >= index) bandIndexes[i] += count;
    }
  }
}

/// The page aggregates of one fill: the rewritten [furniture] and one track per
/// aggregate, at the index its variable names carry.
class PageTotals {
  /// Creates the page-total inputs.
  const PageTotals({required this.furniture, required this.tracks});

  /// The report's furniture, with each aggregate replaced by a `$V{}` reference.
  final PageFurniture furniture;

  /// One entry per lifted aggregate.
  final List<PageTotalTrack> tracks;
}
