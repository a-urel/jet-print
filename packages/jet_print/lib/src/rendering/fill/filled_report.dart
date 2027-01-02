/// The Fill output IR: an ordered stream of resolved band instances,
/// each carrying a frozen variable snapshot. Pure data with value equality, so a
/// fill is a snapshot-testable data golden. INTERNAL and intentionally incomplete
/// — 007c extends the stream with group bands.
library;

import '../../domain/group_level.dart';
import '../../domain/page_format.dart';
import '../../domain/report_band.dart';
import '../../domain/report_element.dart';
import '../../expression/value.dart';
import 'page_totals.dart';

/// One resolved band instance: its [type], designed [height], resolved
/// [elements] (copies), and the [variables] snapshot as of when it was emitted.
class FilledBand {
  /// Creates a filled band, defensively freezing [elements] and [variables] so
  /// the snapshot is genuinely immutable (callers cannot mutate it after fill).
  FilledBand({
    required this.type,
    required this.height,
    required List<ReportElement> elements,
    required Map<String, JetValue> variables,
    Map<String, JetValue> fields = const <String, JetValue>{},
    this.group,
  })  : elements = List<ReportElement>.unmodifiable(elements),
        variables = Map<String, JetValue>.unmodifiable(variables),
        fields = Map<String, JetValue>.unmodifiable(fields);

  /// The band's role (title/groupHeader/detail/groupFooter/summary/noData).
  final BandType type;

  /// The band's designed height, in points.
  final double height;

  /// The resolved element copies (unmodifiable).
  final List<ReportElement> elements;

  /// The calculator's frozen variable values at this instance (unmodifiable).
  final Map<String, JetValue> variables;

  /// The originating row's field values, keyed by field name;
  /// `{}` for rowless bands (chrome/static). Carry-through for the
  /// `onElementPrint` hook — intentionally excluded from `==`/`hashCode`/
  /// `toString`: a band's identity is its type/height/elements/variables/group,
  /// and equal designs over equal data already imply equal source rows, so
  /// including `fields` would only churn fill-snapshot goldens.
  final Map<String, JetValue> fields;

  /// The [ReportGroup] name this band belongs to (008b); set for
  /// `groupHeader`/`groupFooter` bands, null otherwise. Lets the layout engine
  /// track open group instances. Not persisted — this is the internal IR.
  final String? group;

  @override
  bool operator ==(Object other) =>
      other is FilledBand &&
      other.type == type &&
      other.height == height &&
      other.group == group &&
      _listEquals(other.elements, elements) &&
      _mapEquals(other.variables, variables);

  @override
  int get hashCode {
    // Order-independent over the variables map, to match the order-insensitive
    // _mapEquals — equal bands must hash equally regardless of insertion order.
    // Object.hashAllUnordered combines per-entry hashes commutatively without the
    // XOR-cancellation footgun (two equal per-entry hashes would cancel to zero).
    final int varsHash = Object.hashAllUnordered(
      <int>[
        for (final MapEntry<String, JetValue> e in variables.entries)
          Object.hash(e.key, e.value),
      ],
    );
    return Object.hash(type, height, group, Object.hashAll(elements), varsHash);
  }

  @override
  String toString() => 'FilledBand(${type.name}'
      '${group == null ? '' : ' [$group]'}, ${elements.length} elements)';
}

/// Where one group of a nested list begins and ends in [FilledReport.bands]
/// (decision 0015).
///
/// The bands alone do not say it. A root group runs until the next band of its
/// level or the summary, but any band can follow a nested one: its list's
/// footer, another list, the next order.
class NestedGroupSpan {
  /// Creates a span over the bands from [start] up to, not including, [end].
  const NestedGroupSpan({
    required this.level,
    required this.start,
    required this.end,
    required this.hasInner,
    required this.pageStart,
  });

  /// The group this is one instance of.
  final GroupLevel level;

  /// The index of the group's header band.
  final int start;

  /// The index after the group's last band.
  final int end;

  /// Whether its list has another group inside this one.
  final bool hasInner;

  /// Where the page this group starts begins: at the outermost header that opened
  /// on the same record, or [start] when that is its own. Null when it starts
  /// none, as on the first record of a list.
  final int? pageStart;
}

/// The full resolved report: a [page] and an ordered list of [bands].
class FilledReport {
  /// Creates a filled report.
  FilledReport({
    required this.page,
    required List<FilledBand> bands,
    Map<String, JetValue> params = const <String, JetValue>{},
    List<GroupLevel> syntheticGroups = const <GroupLevel>[],
    this.pageTotals,
    List<NestedGroupSpan> nestedGroups = const <NestedGroupSpan>[],
    List<({int at, int level})> groupEnds = const <({int at, int level})>[],
  })  : bands = List<FilledBand>.unmodifiable(bands),
        params = Map<String, JetValue>.unmodifiable(params),
        syntheticGroups = List<GroupLevel>.unmodifiable(syntheticGroups),
        nestedGroups = List<NestedGroupSpan>.unmodifiable(nestedGroups),
        groupEnds = List<({int at, int level})>.unmodifiable(groupEnds);

  /// The page the report lays out onto.
  final PageFormat page;

  /// The ordered resolved band instances.
  final List<FilledBand> bands;

  /// The report parameters in effect for this fill, normalized to [JetValue]
  /// (008c). Carried so Layout can resolve `$P{}` in page chrome. Not persisted —
  /// this is the internal IR.
  final Map<String, JetValue> params;

  /// Group levels contributed by planner-built band runs (crosstabs), appended
  /// to the definition's own groups when the layouter builds its group table.
  /// Excluded from `==`/`hashCode` for the same reason as [FilledBand.fields]:
  /// equal designs over equal data imply equal synthetic groups, so including
  /// them would only churn fill-snapshot goldens.
  final List<GroupLevel> syntheticGroups;

  /// The inputs of the page header's and footer's aggregates, or null when they
  /// have none. Excluded from `==`/`hashCode` like [syntheticGroups].
  final PageTotals? pageTotals;

  /// Every group a nested list printed with a header, in band order and so the
  /// outer before the inner. Excluded from `==`/`hashCode` like
  /// [syntheticGroups].
  final List<NestedGroupSpan> nestedGroups;

  /// Where root groups end: those from `level` inward, before the band at index
  /// `at`, in ascending order. The bands do not say it when the group that
  /// follows prints no header. Excluded from `==`/`hashCode` like
  /// [syntheticGroups].
  final List<({int at, int level})> groupEnds;

  @override
  bool operator ==(Object other) =>
      other is FilledReport &&
      other.page == page &&
      _listEquals(other.bands, bands) &&
      _mapEquals(other.params, params);

  @override
  int get hashCode {
    final int paramsHash = Object.hashAllUnordered(
      <int>[
        for (final MapEntry<String, JetValue> e in params.entries)
          Object.hash(e.key, e.value),
      ],
    );
    return Object.hash(page, Object.hashAll(bands), paramsHash);
  }

  @override
  String toString() => 'FilledReport(${bands.length} bands)';
}

bool _listEquals<T>(List<T> a, List<T> b) {
  if (a.length != b.length) return false;
  for (int i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

bool _mapEquals(Map<String, JetValue> a, Map<String, JetValue> b) {
  if (a.length != b.length) return false;
  for (final MapEntry<String, JetValue> e in a.entries) {
    if (!b.containsKey(e.key) || b[e.key] != e.value) return false;
  }
  return true;
}
