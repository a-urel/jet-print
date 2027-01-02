// A report with a chart is written at schema version 4, wherever in the report
// the chart sits, so a 1.x build, which draws charts another way, refuses it
// with a ReportFormatException instead of silently printing another picture.
// Every other report keeps the version it had: 2 for a sheet, 3 on roll paper.
import 'package:flutter_test/flutter_test.dart';
import 'package:jet_print/jet_print.dart';

const ChartElement _chart = ChartElement(
  id: 'chart',
  bounds: JetRect(x: 0, y: 0, width: 200, height: 120),
  chartType: ChartType.bar,
  collectionField: 'months',
  valueExpression: r'$F{revenue}',
);

Band _band(BandType type, {bool chart = true}) => Band(
      id: 'band',
      type: type,
      height: 120,
      elements: <ReportElement>[if (chart) _chart],
    );

ReportDefinition _report({
  PageFormat page = PageFormat.a4Portrait,
  PageFurniture furniture = const PageFurniture(),
  Band? title,
  Band? summary,
  Band? noData,
  DetailScope root = const DetailScope(id: 'root'),
}) =>
    ReportDefinition(
      name: 'Charts',
      page: page,
      furniture: furniture,
      body: ReportBody(
          title: title, summary: summary, noData: noData, root: root),
    );

/// A report for each place a band can live, holding one chart, or
/// nothing when [chart] is false.
Map<String, ReportDefinition> _homes({bool chart = true}) {
  DetailScope root({
    List<GroupLevel> groups = const <GroupLevel>[],
    List<ScopeNode> children = const <ScopeNode>[],
  }) =>
      DetailScope(id: 'root', groups: groups, children: children);
  return <String, ReportDefinition>{
    'page header': _report(
        furniture: PageFurniture(
            pageHeader: _band(BandType.pageHeader, chart: chart))),
    'page footer': _report(
        furniture: PageFurniture(
            pageFooter: _band(BandType.pageFooter, chart: chart))),
    'column header': _report(
        furniture: PageFurniture(
            columnHeader: _band(BandType.columnHeader, chart: chart))),
    'column footer': _report(
        furniture: PageFurniture(
            columnFooter: _band(BandType.columnFooter, chart: chart))),
    'background': _report(
        furniture: PageFurniture(
            background: _band(BandType.background, chart: chart))),
    'title': _report(title: _band(BandType.title, chart: chart)),
    'summary': _report(summary: _band(BandType.summary, chart: chart)),
    'no data': _report(noData: _band(BandType.noData, chart: chart)),
    'group header': _report(
        root: root(groups: <GroupLevel>[
      GroupLevel(
          id: 'g',
          name: 'g',
          key: r'$F{g}',
          header: _band(BandType.groupHeader, chart: chart)),
    ])),
    'group footer': _report(
        root: root(groups: <GroupLevel>[
      GroupLevel(
          id: 'g',
          name: 'g',
          key: r'$F{g}',
          footer: _band(BandType.groupFooter, chart: chart)),
    ])),
    'detail': _report(
        root: root(children: <ScopeNode>[
      BandNode(_band(BandType.detail, chart: chart))
    ])),
    'nested scope': _report(
        root: root(children: <ScopeNode>[
      NestedScope(DetailScope(
          id: 'lines',
          collectionField: 'lines',
          children: <ScopeNode>[
            BandNode(_band(BandType.detail, chart: chart))
          ])),
    ])),
    'nested scope footer': _report(
        root: root(children: <ScopeNode>[
      NestedScope(DetailScope(
          id: 'lines',
          collectionField: 'lines',
          footer: _band(BandType.groupFooter, chart: chart))),
    ])),
  };
}

/// The [_homes] that 1.x does not print at all.
const Set<String> _newIn2 = <String>{
  'column header',
  'column footer',
  'background',
};

Object? _version(ReportDefinition def) =>
    JetReportFormat.encodeDefinition(def)['schemaVersion'];

void main() {
  test('this build reads and writes up to schema version 4', () {
    expect(JetReportFormat.schemaVersion, 4);
  });

  for (final MapEntry<String, ReportDefinition> home in _homes().entries) {
    test('a chart in the ${home.key} stamps version 4', () {
      expect(_version(home.value), 4);
    });
  }

  test('a report without a chart is still written at version 2', () {
    for (final MapEntry<String, ReportDefinition> home
        in _homes(chart: false).entries) {
      if (_newIn2.contains(home.key)) continue;
      expect(_version(home.value), 2, reason: home.key);
    }
  });

  // 1.x opens these and prints the page without the band (decision 0014).
  for (final String slot in _newIn2) {
    test('a $slot band stamps version 4, and removing it returns to 2', () {
      final ReportDefinition def = _homes(chart: false)[slot]!;
      final Map<String, Object?> json = JetReportFormat.encodeDefinition(def);
      expect(json['schemaVersion'], 4);
      expect(JetReportFormat.decodeDefinition(json), def);
      expect(_version(def.copyWith(furniture: const PageFurniture())), 2);
    });
  }

  test('a roll report with a chart is version 4, without one 3', () {
    final PageFormat roll = PageFormat.a4Portrait.copyWith(continuous: true);
    ReportDefinition onRoll({required bool chart}) =>
        _homes(chart: chart)['detail']!.copyWith(page: roll);
    expect(_version(onRoll(chart: true)), 4);
    expect(_version(onRoll(chart: false)), 3);
  });

  test('deleting the last chart returns to version 2', () {
    final ReportDefinition def = _homes()['title']!;
    final ReportDefinition without = def.copyWith(
        body: def.body.copyWith(
            title: () =>
                def.body.title!.copyWith(elements: const <ReportElement>[])));
    expect(JetReportFormat.encodeDefinition(without),
        JetReportFormat.encodeDefinition(_homes(chart: false)['title']!));
  });

  test('a report with a chart round-trips', () {
    final ReportDefinition def = _homes()['nested scope']!;
    final Map<String, Object?> json = JetReportFormat.encodeDefinition(def);
    final ReportDefinition back = JetReportFormat.decodeDefinition(json);
    expect(back, def);
    expect(JetReportFormat.encodeDefinition(back), equals(json));
  });

  test('a document newer than version 4 is still refused', () {
    final Map<String, Object?> json =
        JetReportFormat.encodeDefinition(_homes()['detail']!);
    json['schemaVersion'] = 5;
    expect(() => JetReportFormat.decodeDefinition(json),
        throwsA(isA<ReportFormatException>()));
  });
}
