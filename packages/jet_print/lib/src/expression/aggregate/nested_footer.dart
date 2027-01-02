/// Aggregate preparation for the bands of a nested collection scope: its own
/// footer, and the headers and footers of its groups.
///
/// These bands may hold inline aggregates (Phase A grammar) that sum over the
/// scope's OWN collection, or one group's run of it. Unlike master-scope aggregates
/// (which `expandAggregates` turns into `ReportVariable`s for the master
/// calculator), these are folded by the filler over the scope's child rows.
/// This pure helper rewrites each aggregate call to a `$V{__naggN}` reference and
/// returns the specs the filler evaluates per child row.
library;

import '../../domain/band.dart';
import '../../domain/group_level.dart';
import '../../domain/report_variable.dart';
import '../expression.dart';
import 'aggregate_synthesizer.dart';

/// One nested-footer aggregate: the synth variable [name] its elements now
/// reference, the [calculation], and the [argument] expression folded over
/// each child row.
class NestedAgg {
  /// Creates a nested-footer aggregate spec.
  const NestedAgg(this.name, this.calculation, this.argument);

  /// The synthesized variable name (`__naggN`) the rewritten element references.
  final String name;

  /// The fold strategy (SUM / AVG / COUNT / MIN / MAX).
  final JetCalculation calculation;

  /// The inner expression evaluated per child row before folding.
  final Expression argument;
}

/// The result of preparing a footer: the [band] with aggregate elements
/// rewritten to `$V{__naggN}`, and the [aggs] to fold. Returns the input band
/// unchanged (identical) and empty [aggs] when no element holds an aggregate.
class PreparedFooter {
  /// Creates a prepared-footer result.
  const PreparedFooter(this.band, this.aggs);

  /// The footer band, with aggregate elements rewritten (or the input band
  /// unchanged when there were none).
  final Band band;

  /// The aggregate specs the filler folds over the scope's child rows.
  final List<NestedAgg> aggs;
}

/// Prepares [footer] for filler-local folding: returns the band with each inline
/// aggregate, wherever it stands in an element's expression, rewritten to
/// `$V{__naggN}` and the matching [NestedAgg] specs in [PreparedFooter.aggs];
/// returns [footer] unchanged with no specs when it holds no aggregate. Pure.
PreparedFooter prepareNestedFooter(Band footer) {
  final List<NestedAgg> aggs = <NestedAgg>[];
  return PreparedFooter(liftBandAggregates(footer, _registrar(aggs)), aggs);
}

/// A nested list's group, prepared like a footer: the [header] and [footer] read
/// one shared set of [aggs], so the same text is the same total in both.
class PreparedGroup {
  /// Creates a prepared-group result.
  const PreparedGroup(this.header, this.footer, this.aggs);

  /// The header band with its aggregates rewritten, or null without one.
  final Band? header;

  /// The footer band with its aggregates rewritten, or null without one.
  final Band? footer;

  /// The aggregate specs the filler folds over each run of the group.
  final List<NestedAgg> aggs;
}

/// Prepares the bands of [group], a group of a nested list (decision 0015), as
/// [prepareNestedFooter] does a footer. Pure.
PreparedGroup prepareNestedGroup(GroupLevel group) {
  final List<NestedAgg> aggs = <NestedAgg>[];
  final String Function(JetCalculation, String) register = _registrar(aggs);
  Band? lift(Band? band) =>
      band == null ? null : liftBandAggregates(band, register);
  return PreparedGroup(lift(group.header), lift(group.footer), aggs);
}

/// Adds each distinct aggregate to [aggs] once, and names it.
String Function(JetCalculation, String) _registrar(List<NestedAgg> aggs) {
  final Map<String, String> nameByKey = <String, String>{};
  return (JetCalculation calc, String inner) =>
      nameByKey.putIfAbsent('${calc.name}\x00$inner', () {
        final String name = '__nagg${aggs.length}';
        aggs.add(NestedAgg(name, calc, Expression.parse(inner)));
        return name;
      });
}
