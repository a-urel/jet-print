// A modern chart is written at schema version 4, wherever in the report it
// sits, so a build that does not know `look` refuses the report with a
// ReportFormatException instead of opening it, dropping the key on save and
// changing what prints. Every other report keeps the version it had: 2 for a
// sheet, 3 on roll paper.
import 'package:flutter_test/flutter_test.dart';
import 'package:jet_print/jet_print.dart';

ChartElement _chart(ChartLook look) => ChartElement(
      id: 'chart',
      bounds: const JetRect(x: 0, y: 0, width: 200, height: 120),
      chartType: ChartType.bar,
      collectionField: 'months',
      valueExpression: r'$F{revenue}',
      look: look,
    );

Band _band(BandType type, ChartLook look) => Band(
      id: 'band',
      type: type,
      height: 120,
      elements: <ReportElement>[_chart(look)],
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

/// A report for each place a band can live, holding one chart with [look].
Map<String, ReportDefinition> _homes(ChartLook look) {
  DetailScope root({
    List<GroupLevel> groups = const <GroupLevel>[],
    List<ScopeNode> children = const <ScopeNode>[],
  }) =>
      DetailScope(id: 'root', groups: groups, children: children);
  return <String, ReportDefinition>{
    'page header': _report(
        furniture: PageFurniture(pageHeader: _band(BandType.pageHeader, look))),
    'page footer': _report(
        furniture: PageFurniture(pageFooter: _band(BandType.pageFooter, look))),
    'column header': _report(
        furniture:
            PageFurniture(columnHeader: _band(BandType.columnHeader, look))),
    'column footer': _report(
        furniture:
            PageFurniture(columnFooter: _band(BandType.columnFooter, look))),
    'background': _report(
        furniture: PageFurniture(background: _band(BandType.background, look))),
    'title': _report(title: _band(BandType.title, look)),
    'summary': _report(summary: _band(BandType.summary, look)),
    'no data': _report(noData: _band(BandType.noData, look)),
    'group header': _report(
        root: root(groups: <GroupLevel>[
      GroupLevel(
          id: 'g',
          name: 'g',
          key: r'$F{g}',
          header: _band(BandType.groupHeader, look)),
    ])),
    'group footer': _report(
        root: root(groups: <GroupLevel>[
      GroupLevel(
          id: 'g',
          name: 'g',
          key: r'$F{g}',
          footer: _band(BandType.groupFooter, look)),
    ])),
    'detail': _report(
        root: root(
            children: <ScopeNode>[BandNode(_band(BandType.detail, look))])),
    'nested scope': _report(
        root: root(children: <ScopeNode>[
      NestedScope(DetailScope(
          id: 'lines',
          collectionField: 'lines',
          children: <ScopeNode>[BandNode(_band(BandType.detail, look))])),
    ])),
    'nested scope footer': _report(
        root: root(children: <ScopeNode>[
      NestedScope(DetailScope(
          id: 'lines',
          collectionField: 'lines',
          footer: _band(BandType.groupFooter, look))),
    ])),
  };
}

Object? _version(ReportDefinition def) =>
    JetReportFormat.encodeDefinition(def)['schemaVersion'];

void main() {
  test('this build reads and writes up to schema version 4', () {
    expect(JetReportFormat.schemaVersion, 4);
  });

  for (final MapEntry<String, ReportDefinition> home
      in _homes(ChartLook.modern).entries) {
    test('a modern chart in the ${home.key} stamps version 4', () {
      expect(_version(home.value), 4);
    });
  }

  test('a report of classic charts is still written at version 2', () {
    for (final MapEntry<String, ReportDefinition> home
        in _homes(ChartLook.classic).entries) {
      expect(_version(home.value), 2, reason: home.key);
    }
  });

  test('a roll report with a modern chart is version 4, without one 3', () {
    final PageFormat roll = PageFormat.a4Portrait.copyWith(continuous: true);
    ReportDefinition onRoll(ChartLook look) =>
        _homes(look)['detail']!.copyWith(page: roll);
    expect(_version(onRoll(ChartLook.modern)), 4);
    expect(_version(onRoll(ChartLook.classic)), 3);
  });

  test('switching the last modern chart back to classic returns to version 2',
      () {
    final ReportDefinition modern = _homes(ChartLook.modern)['title']!;
    final Band title = modern.body.title!;
    final ChartElement chart = title.elements.single as ChartElement;
    final ReportDefinition classic = modern.copyWith(
        body: modern.body.copyWith(
            title: () => title.copyWith(elements: <ReportElement>[
                  chart.copyWith(look: ChartLook.classic)
                ])));
    expect(JetReportFormat.encodeDefinition(classic),
        JetReportFormat.encodeDefinition(_homes(ChartLook.classic)['title']!));
  });

  test('a report with a modern chart round-trips', () {
    final ReportDefinition def = _homes(ChartLook.modern)['nested scope']!;
    final Map<String, Object?> json = JetReportFormat.encodeDefinition(def);
    final ReportDefinition back = JetReportFormat.decodeDefinition(json);
    expect(back, def);
    expect(JetReportFormat.encodeDefinition(back), equals(json));
  });

  test('a document newer than version 4 is still refused', () {
    final Map<String, Object?> json =
        JetReportFormat.encodeDefinition(_homes(ChartLook.modern)['detail']!);
    json['schemaVersion'] = 5;
    expect(() => JetReportFormat.decodeDefinition(json),
        throwsA(isA<ReportFormatException>()));
  });
}
