/// Where the groups of a row sequence end, decided from their keys alone.
///
/// Shared by the main rows, which [VariableCalculator] feeds one at a time, and
/// the rows of a nested list, which the filler feeds as a whole
/// (`docs/decisions/0015`), so that both break and warn by the same rule.
library;

import '../value.dart';

/// Compares each row's group keys with the previous row's.
///
/// Feed it with [advance], once per row in order. [start] begins a new
/// sequence, such as the next order's lines.
class GroupBreaks {
  /// Creates a tracker for [levels] nested groups, outermost first.
  GroupBreaks(this.levels)
      : _seen = <Set<JetValue>>[
          for (int i = 0; i < levels; i++) <JetValue>{},
        ];

  /// How many nested groups there are.
  final int levels;

  /// Per level, the keys seen since its parent group last broke (the whole
  /// sequence, for the outermost): one found here again means the rows are not
  /// ordered by that level's key (api-friction entry 5).
  final List<Set<JetValue>> _seen;
  List<JetValue>? _previous;
  int? _repeatedLevel;

  /// Forgets every row, so that the next one is a first row again.
  void start() {
    _previous = null;
    _repeatedLevel = null;
    for (final Set<JetValue> seen in _seen) {
      seen.clear();
    }
  }

  /// Takes the next row's [keys], one per level, and returns the outermost
  /// level at which a group opens: every level from there on opens with it. A
  /// first row returns 0, and a row that opens none returns [levels].
  int advance(List<JetValue> keys) {
    final List<JetValue>? previous = _previous;
    int opened = 0;
    if (previous != null) {
      while (opened < levels && keys[opened] == previous[opened]) {
        opened++;
      }
    }
    // Only the outermost opened level can see a repeat: every level inside it
    // has a parent that just broke, so its seen keys start over.
    _repeatedLevel = null;
    for (int level = opened; level < levels; level++) {
      if (level > opened) _seen[level].clear();
      if (!_seen[level].add(keys[level]) && level == opened) {
        _repeatedLevel = level;
      }
    }
    _previous = keys;
    return opened;
  }

  /// The level whose key, on the last [advance], took a value it already had
  /// earlier within its parent group, or null. That group prints twice.
  int? get repeatedLevel => _repeatedLevel;

  /// The key [repeatedLevel] took again, or null.
  JetValue? get repeatedKey =>
      _repeatedLevel == null ? null : _previous![_repeatedLevel!];
}
