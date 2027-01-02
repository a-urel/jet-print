// The two pagination flags the designer offers beside `startNewPage`, end to
// end: a definition is saved, loaded again and rendered from real rows.
//
// The break rules have their own unit tests over hand-built band streams in
// `report_layouter_test.dart`. These prove the flags survive the whole way from
// a saved document to a page, for the shapes an author can now build with two
// switches: nested groups, a group longer than a page, and both flags at once.
import 'package:flutter_test/flutter_test.dart';
import 'package:jet_print/jet_print.dart';
import 'package:jet_print/src/rendering/engine/rendered_report.dart'
    show frameOf;
import 'package:jet_print/src/rendering/frame/primitive.dart';
import 'package:jet_print/src/rendering/text/text_measurer.dart' show TextLine;

// Every band is 20pt, so a page body holds exactly five.
const PageFormat _page =
    PageFormat(width: 400, height: 120, margins: JetEdgeInsets.all(10));

Band _band(String id, BandType type, String expression) => Band(
      id: id,
      type: type,
      height: 20,
      elements: <ReportElement>[
        TextElement(
          id: id,
          bounds: const JetRect(x: 0, y: 0, width: 360, height: 16),
          text: id,
          expression: expression,
        ),
      ],
    );

GroupLevel _group(String field, {bool keep = false, bool reprint = false}) =>
    GroupLevel(
      id: 'g/$field',
      name: field,
      key: '\$F{$field}',
      keepTogether: keep,
      reprintHeaderOnEachPage: reprint,
      header: _band('${field}H', BandType.groupHeader, '\$F{$field}'),
      footer: _band('${field}F', BandType.groupFooter, '\$F{$field}'),
    );

ReportDefinition _report(List<GroupLevel> groups) => ReportDefinition(
      name: 'flags',
      page: _page,
      body: ReportBody(
        root: DetailScope(
          id: 'root',
          groups: groups,
          children: <ScopeNode>[
            BandNode(_band('row', BandType.detail, r'$F{n}')),
          ],
        ),
      ),
    );

/// What each page prints, top to bottom, after a save and a load of
/// `_report(groups)`. [counts] gives the rows of each region/city.
List<List<String>> _pages(
    List<GroupLevel> groups, List<(String region, String city, int)> counts) {
  final ReportDefinition def = _report(groups);
  final ReportDefinition loaded = JetReportFormat.decodeDefinitionJson(
      JetReportFormat.encodeDefinitionJson(def));
  expect(loaded, def, reason: 'the flags survive a save and a load');

  int n = 0;
  final RenderedReport report = const JetReportEngine().renderDefinition(
    loaded,
    JetInMemoryDataSource(<Map<String, Object?>>[
      for (final (String region, String city, int rows) in counts)
        for (int i = 0; i < rows; i++)
          <String, Object?>{'region': region, 'city': city, 'n': '${++n}'},
    ]),
  );
  return <List<String>>[
    for (int i = 0; i < report.pageCount; i++)
      <String>[
        for (final FramePrimitive p in frameOf(report.pageAt(i)).primitives)
          if (p is TextRunPrimitive)
            '${p.elementId} ${p.lines.map((TextLine l) => l.text).join()}',
      ],
  ];
}

void main() {
  const List<(String, String, int)> twoCities = <(String, String, int)>[
    ('North', 'Oslo', 1),
    ('North', 'Bergen', 2),
  ];

  test('with both flags off a group simply runs on to the next page', () {
    expect(_pages(<GroupLevel>[_group('city')], twoCities), <List<String>>[
      <String>['cityH Oslo', 'row 1', 'cityF Oslo', 'cityH Bergen', 'row 2'],
      <String>['row 3', 'cityF Bergen'],
    ]);
  });

  test('keepTogether moves the group that would split', () {
    expect(
        _pages(<GroupLevel>[_group('city', keep: true)], twoCities),
        <List<String>>[
          <String>['cityH Oslo', 'row 1', 'cityF Oslo'],
          <String>['cityH Bergen', 'row 2', 'row 3', 'cityF Bergen'],
        ]);
  });

  test('reprintHeaderOnEachPage repeats the header where the group runs on',
      () {
    expect(
        _pages(<GroupLevel>[_group('city', reprint: true)], twoCities),
        <List<String>>[
          <String>[
            'cityH Oslo',
            'row 1',
            'cityF Oslo',
            'cityH Bergen',
            'row 2'
          ],
          <String>['cityH Bergen', 'row 3', 'cityF Bergen'],
        ]);
  });

  test('with both flags a moved group prints its header once', () {
    expect(
        _pages(
            <GroupLevel>[_group('city', keep: true, reprint: true)], twoCities),
        <List<String>>[
          <String>['cityH Oslo', 'row 1', 'cityF Oslo'],
          <String>['cityH Bergen', 'row 2', 'row 3', 'cityF Bergen'],
        ]);
  });

  test(
      'with both flags a group longer than a page splits where it stands, '
      'under its header on every page', () {
    expect(
        _pages(<GroupLevel>[
          _group('city', keep: true, reprint: true)
        ], const <(String, String, int)>[
          ('North', 'Oslo', 1),
          ('North', 'Bergen', 6),
        ]),
        <List<String>>[
          <String>[
            'cityH Oslo',
            'row 1',
            'cityF Oslo',
            'cityH Bergen',
            'row 2'
          ],
          <String>['cityH Bergen', 'row 3', 'row 4', 'row 5', 'row 6'],
          <String>['cityH Bergen', 'row 7', 'cityF Bergen'],
        ]);
  });

  test('nested groups: both flags on both levels', () {
    expect(
        _pages(<GroupLevel>[
          _group('region', keep: true, reprint: true),
          _group('city', keep: true, reprint: true),
        ], const <(String, String, int)>[
          // Five bands: North fills the first page.
          ('North', 'Oslo', 1),
          // South is longer than a page, so it splits — between its cities,
          // each of which fits under the repeated region header.
          ('South', 'Rome', 1),
          ('South', 'Bari', 2),
        ]),
        <List<String>>[
          <String>[
            'regionH North',
            'cityH Oslo',
            'row 1',
            'cityF Oslo',
            'regionF North',
          ],
          <String>['regionH South', 'cityH Rome', 'row 2', 'cityF Rome'],
          <String>[
            'regionH South',
            'cityH Bari',
            'row 3',
            'row 4',
            'cityF Bari',
          ],
          // Bari is closed, so only the region's header repeats.
          <String>['regionH South', 'regionF South'],
        ]);
  });
}
