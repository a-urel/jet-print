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
import 'package:jet_print/src/rendering/fill/filled_report.dart';
import 'package:jet_print/src/rendering/frame/page_frame.dart';
import 'package:jet_print/src/rendering/frame/primitive.dart';
import 'package:jet_print/src/rendering/layout/report_layouter.dart';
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

/// A group level whose bands the stream of [_layOut] carries.
GroupLevel _plain(String id,
        {bool keep = false, bool reprint = false, bool start = false}) =>
    GroupLevel(
      id: id,
      name: id,
      key: '\$F{$id}',
      keepTogether: keep,
      reprintHeaderOnEachPage: reprint,
      startNewPage: start,
      header: Band(id: '${id}H', type: BandType.groupHeader, height: 1),
    );

/// What each page of [stream] holds, band by band: `cityH` is a header of group
/// `city`, `cityF` its footer, and any other name a row. Each pair is a band
/// and its height, on a page whose body is [bodyHeight] tall.
List<List<String>> _layOut({
  required List<GroupLevel> groups,
  required double bodyHeight,
  required List<(String, double)> stream,
  bool continuous = false,
}) {
  final PageFormat page = PageFormat(
      width: 400,
      height: bodyHeight,
      margins: const JetEdgeInsets.all(0),
      continuous: continuous);
  final Set<String> ids = <String>{for (final GroupLevel g in groups) g.id};
  FilledBand filled(String name, double height) {
    final String group = name.substring(0, name.length - 1);
    final bool grouped = ids.contains(group);
    return FilledBand(
      type: !grouped
          ? BandType.detail
          : name.endsWith('H')
              ? BandType.groupHeader
              : BandType.groupFooter,
      height: height,
      group: grouped ? group : null,
      variables: const <String, JetValue>{},
      elements: <ReportElement>[
        ShapeElement(
          id: name,
          bounds: const JetRect(x: 0, y: 0, width: 1, height: 0.1),
          kind: ShapeKind.rectangle,
        ),
      ],
    );
  }

  final LayoutResult result = ReportLayouter().layoutDefinition(
    ReportDefinition(
      name: 'heights',
      page: page,
      body: ReportBody(root: DetailScope(id: 'root', groups: groups)),
    ),
    FilledReport(page: page, bands: <FilledBand>[
      for (final (String name, double height) in stream) filled(name, height),
    ]),
  );
  return <List<String>>[
    for (final PageFrame frame in result.pages)
      <String>[
        for (final FramePrimitive p in frame.primitives) p.elementId!,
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

  group('fractional band heights', () {
    // Each of these sums to a page body of 100pt on paper, and to a hair more
    // or less in floating point.
    test('a kept group that fills a page exactly stays on it', () {
      // 0.1 + 0.2 is a hair more than 0.3, so these heights add up to more
      // than the body they were chosen to fill.
      expect(
          _layOut(
            groups: <GroupLevel>[_plain('city', keep: true)],
            bodyHeight: 30.3,
            stream: <(String, double)>[
              ('cityH', 10),
              ('a', 5),
              ('cityH', 10.1),
              ('b', 10.1),
              ('c', 10.1),
            ],
          ),
          <List<String>>[
            <String>['cityH', 'a'],
            <String>['cityH', 'b', 'c'],
          ]);
    });

    test('every height a kept group can be cut into fills its page', () {
      for (int rows = 2; rows <= 40; rows++) {
        for (final double body in <double>[72.3, 100, 285.1, 841.89]) {
          final double height = body / (rows + 1);
          expect(
              _layOut(
                groups: <GroupLevel>[_plain('city', keep: true)],
                bodyHeight: body,
                stream: <(String, double)>[
                  ('cityH', height),
                  ('a', height),
                  for (int g = 0; g < 2; g++) ...<(String, double)>[
                    ('cityH', height),
                    for (int r = 0; r < rows; r++) ('row', height),
                  ],
                ],
              ).map((List<String> page) => page.length),
              <int>[2, rows + 1, rows + 1],
              reason: '${rows + 1} bands of $height on $body');
        }
      }
    });

    test('a page never holds only the repeated headers', () {
      // Under the repeated outer header the inner group fills the rest of the
      // page exactly, so there is no better page to move it to.
      for (int rows = 2; rows <= 40; rows++) {
        for (final double body in <double>[72.3, 100, 285.1, 841.89]) {
          final double height = body / (rows + 2);
          expect(
              _layOut(
                groups: <GroupLevel>[
                  _plain('region', reprint: true),
                  _plain('city', keep: true),
                ],
                bodyHeight: body,
                stream: <(String, double)>[
                  ('regionH', height),
                  for (int g = 0; g < 2; g++) ...<(String, double)>[
                    ('cityH', height),
                    for (int r = 0; r < rows; r++) ('row', height),
                  ],
                ],
              ).map((List<String> page) => page.length),
              <int>[rows + 2, rows + 2],
              reason: '${rows + 2} bands of $height on $body');
        }
      }
    });

    test('a group without keepTogether still breaks where it did', () {
      expect(
          _layOut(
            groups: <GroupLevel>[_plain('city')],
            bodyHeight: 30.3,
            stream: <(String, double)>[
              ('cityH', 10.1),
              ('b', 10.1),
              ('c', 10.1),
              ('d', 10.1),
            ],
          ),
          <List<String>>[
            <String>['cityH', 'b', if (10.1 + 10.1 + 10.1 <= 30.3) 'c'],
            <String>[if (10.1 + 10.1 + 10.1 > 30.3) 'c', 'd'],
          ]);
    });

    test('a kept group too tall by a visible amount still splits', () {
      expect(
          _layOut(
            groups: <GroupLevel>[_plain('city', keep: true)],
            bodyHeight: 30,
            stream: <(String, double)>[
              ('cityH', 10),
              ('b', 10),
              ('c', 10.01),
            ],
          ),
          <List<String>>[
            <String>['cityH', 'b'],
            <String>['c'],
          ]);
    });
  });

  group('an outer header is not left alone at the bottom of a page', () {
    test('when the inner header opens the next page', () {
      expect(
          _layOut(
            groups: <GroupLevel>[_plain('region'), _plain('city')],
            bodyHeight: 100,
            stream: <(String, double)>[
              for (final String b in <String>[
                'regionH',
                'cityH',
                'row',
                'row',
                'regionH',
                'cityH',
                'row',
              ])
                (b, 20),
            ],
          ),
          <List<String>>[
            <String>['regionH', 'cityH', 'row', 'row'],
            <String>['regionH', 'cityH', 'row'],
          ]);
    });

    test('when the first row of a headerless inner group opens the next page',
        () {
      expect(
          _layOut(
            groups: <GroupLevel>[
              _plain('region'),
              const GroupLevel(id: 'city', name: 'city', key: r'$F{city}'),
            ],
            bodyHeight: 60,
            stream: <(String, double)>[
              ('regionH', 20),
              ('row', 20),
              ('regionH', 20),
              ('row', 20),
            ],
          ),
          <List<String>>[
            <String>['regionH', 'row'],
            <String>['regionH', 'row'],
          ]);
    });

    test('when keepTogether moves the inner group', () {
      expect(
          _layOut(
            groups: <GroupLevel>[_plain('region'), _plain('city', keep: true)],
            bodyHeight: 100,
            stream: <(String, double)>[
              for (final String b in <String>[
                'regionH', 'cityH', 'row', //
                'regionH', 'cityH', 'row', 'row',
              ])
                (b, 20),
            ],
          ),
          <List<String>>[
            <String>['regionH', 'cityH', 'row'],
            <String>['regionH', 'cityH', 'row', 'row'],
          ]);
    });

    test('with two outer levels, both move', () {
      expect(
          _layOut(
            groups: <GroupLevel>[
              _plain('region', reprint: true),
              _plain('land'),
              _plain('city'),
            ],
            bodyHeight: 100,
            stream: <(String, double)>[
              for (final String b in <String>[
                'regionH', 'landH', 'cityH', //
                'regionH', 'landH', 'cityH', 'row',
              ])
                (b, 20),
            ],
          ),
          <List<String>>[
            <String>['regionH', 'landH', 'cityH'],
            <String>['regionH', 'landH', 'cityH', 'row'],
          ]);
    });

    test('the header of the only or innermost group stays where it was', () {
      expect(
          _layOut(
            groups: <GroupLevel>[_plain('city')],
            bodyHeight: 60,
            stream: <(String, double)>[
              for (final String b in <String>['cityH', 'row', 'cityH', 'row'])
                (b, 20),
            ],
          ),
          <List<String>>[
            <String>['cityH', 'row', 'cityH'],
            <String>['row'],
          ]);
      expect(
          _layOut(
            groups: <GroupLevel>[_plain('region'), _plain('city')],
            bodyHeight: 80,
            stream: <(String, double)>[
              for (final String b in <String>[
                'regionH', 'cityH', 'row', 'cityH', 'row', //
              ])
                (b, 20),
            ],
          ),
          <List<String>>[
            <String>['regionH', 'cityH', 'row', 'cityH'],
            <String>['row'],
          ]);
    });

    test('nothing moves when the next page has no room for both either', () {
      expect(
          _layOut(
            groups: <GroupLevel>[_plain('region'), _plain('city', keep: true)],
            bodyHeight: 60,
            stream: <(String, double)>[
              for (final String b in <String>[
                'regionH', 'cityH', 'row', //
                'regionH', 'cityH', 'row', 'row',
              ])
                (b, 20),
            ],
          ),
          <List<String>>[
            <String>['regionH', 'cityH', 'row'],
            <String>['regionH'],
            <String>['cityH', 'row', 'row'],
          ]);
    });

    test('a header followed by its own footer does not move', () {
      expect(
          _layOut(
            groups: <GroupLevel>[_plain('region'), _plain('city')],
            bodyHeight: 60,
            stream: <(String, double)>[
              ('regionH', 20),
              ('cityH', 20),
              ('regionH', 20),
              ('regionF', 20),
            ],
          ),
          <List<String>>[
            <String>['regionH', 'cityH', 'regionH'],
            <String>['regionF'],
          ]);
    });

    test('a roll has no page bottom, so nothing moves', () {
      expect(
          _layOut(
            groups: <GroupLevel>[_plain('region'), _plain('city')],
            bodyHeight: 60,
            continuous: true,
            stream: <(String, double)>[
              for (final String b in <String>[
                'regionH', 'cityH', 'regionH', 'cityH', 'row', //
              ])
                (b, 20),
            ],
          ),
          <List<String>>[
            <String>['regionH', 'cityH', 'regionH', 'cityH', 'row'],
          ]);
    });
  });

  group('an inner group that starts a new page takes its outer header along',
      () {
    List<List<String>> pages(List<GroupLevel> groups, List<String> stream,
            {bool continuous = false}) =>
        _layOut(
            groups: groups,
            bodyHeight: 200,
            continuous: continuous,
            stream: <(String, double)>[for (final String b in stream) (b, 20)]);

    const List<String> stream = <String>[
      'title', 'regionH', 'cityH', 'row', //
      'cityH', 'row', //
      'regionH', 'cityH', 'row',
    ];
    const List<List<String>> expected = <List<String>>[
      <String>['title', 'regionH', 'cityH', 'row'],
      <String>['cityH', 'row'],
      <String>['regionH', 'cityH', 'row'],
    ];

    test('where both open on one row, and only there', () {
      expect(
          pages(<GroupLevel>[_plain('region'), _plain('city', start: true)],
              stream),
          expected);
    });

    test('once, when the outer group starts a new page too', () {
      expect(
          pages(<GroupLevel>[
            _plain('region', start: true),
            _plain('city', start: true)
          ], stream),
          expected);
    });

    test('once, when two inner groups start a new page', () {
      expect(
          pages(<GroupLevel>[
            _plain('land'),
            _plain('region', start: true),
            _plain('city', start: true),
          ], <String>[
            'landH', 'regionH', 'cityH', 'row', //
            'landH', 'regionH', 'cityH', 'row',
          ]),
          <List<String>>[
            <String>['landH', 'regionH', 'cityH', 'row'],
            <String>['landH', 'regionH', 'cityH', 'row'],
          ]);
    });

    test('on roll paper as well', () {
      expect(
          pages(<GroupLevel>[
            _plain('region'),
            _plain('city', start: true)
          ], stream, continuous: true),
          expected);
    });

    test('a repeated outer header prints once on that page', () {
      expect(
          pages(<GroupLevel>[
            _plain('region', reprint: true),
            _plain('city', start: true)
          ], stream),
          <List<String>>[
            <String>['title', 'regionH', 'cityH', 'row'],
            <String>['regionH', 'cityH', 'row'],
            <String>['regionH', 'cityH', 'row'],
          ]);
    });

    test('from the outermost header that opens, and from no further out', () {
      expect(
          pages(<GroupLevel>[
            _plain('land'),
            _plain('region'),
            _plain('city', start: true),
          ], <String>[
            'landH', 'regionH', 'cityH', 'row', //
            'regionH', 'cityH', 'row', //
            'landH', 'regionH', 'cityH', 'row',
          ]),
          <List<String>>[
            <String>['landH', 'regionH', 'cityH', 'row'],
            <String>['regionH', 'cityH', 'row'],
            <String>['landH', 'regionH', 'cityH', 'row'],
          ]);
    });

    test('not when a kept inner group leaves no room for it', () {
      // Above the break, the outer header would be alone on its page.
      expect(
          _layOut(
            groups: <GroupLevel>[
              _plain('region'),
              _plain('city', start: true, keep: true)
            ],
            bodyHeight: 100,
            stream: <(String, double)>[
              for (final String b in <String>[
                'regionH', 'cityH', 'row', //
                'regionH', 'cityH', 'row', 'row', 'row', 'row',
              ])
                (b, 20),
            ],
          ),
          <List<String>>[
            <String>['regionH', 'cityH', 'row', 'regionH'],
            <String>['cityH', 'row', 'row', 'row', 'row'],
          ]);
    });

    test('a group inside the one that starts the page changes nothing', () {
      expect(
          pages(<GroupLevel>[_plain('region', start: true), _plain('city')],
              stream),
          <List<String>>[
            <String>['title', 'regionH', 'cityH', 'row', 'cityH', 'row'],
            <String>['regionH', 'cityH', 'row'],
          ]);
    });
  });
}
