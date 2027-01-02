// The column header, column footer and background bands (decision 0014): where
// they print, over which columns, in which paint order, and what they can read.
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:jet_print/jet_print.dart';
import 'package:jet_print/src/rendering/engine/rendered_report.dart'
    show frameOf;
import 'package:jet_print/src/rendering/frame/page_frame.dart';
import 'package:jet_print/src/rendering/frame/primitive.dart';
import 'package:jet_print/src/rendering/text/text_measurer.dart' show TextLine;

// A printable area of 380 x 180 from (10, 10) to (390, 190).
const PageFormat _page =
    PageFormat(width: 400, height: 200, margins: JetEdgeInsets.all(10));

Band _band(
  BandType type,
  double height, {
  String? expression,
  BoolProperty visible = const BoolProperty(),
}) =>
    Band(
      id: type.name,
      type: type,
      height: height,
      visible: visible,
      elements: <ReportElement>[
        TextElement(
          id: type.name,
          bounds: JetRect(x: 5, y: 0, width: 80, height: height),
          text: type.name,
          expression: expression,
        ),
      ],
    );

Band _header([double height = 15, String? expression]) =>
    _band(BandType.columnHeader, height, expression: expression);
Band _footer([double height = 12, String? expression]) =>
    _band(BandType.columnFooter, height, expression: expression);

const ColumnLayout _threeColumns = ColumnLayout(
    columnCount: 3, columnWidth: 100, columnSpacing: 20, rowSpacing: 5);

ReportDefinition _report({
  PageFurniture furniture = const PageFurniture(),
  PageFormat page = _page,
  ColumnLayout? columns,
  Band? title,
  List<GroupLevel> groups = const <GroupLevel>[],
}) =>
    ReportDefinition(
      name: 'bands',
      page: page,
      furniture: furniture,
      body: ReportBody(
        title: title,
        root: DetailScope(
          id: 'root',
          groups: groups,
          children: <ScopeNode>[
            BandNode(_band(BandType.detail, 20, expression: r'$F{n}')
                .copyWith(columnLayout: () => columns)),
          ],
        ),
      ),
    );

RenderedReport _render(ReportDefinition def, int rows,
        {RenderOptions options = const RenderOptions()}) =>
    const JetReportEngine().renderDefinition(
      def,
      JetInMemoryDataSource(<Map<String, Object?>>[
        for (int i = 1; i <= rows; i++) <String, Object?>{'n': i},
      ]),
      options: options,
    );

List<FramePrimitive> _primitives(RenderedReport r, int page) =>
    frameOf(r.pageAt(page)).primitives;

/// Every `(x, y)` the element of [type] has on [page].
List<(double, double)> _at(RenderedReport r, int page, BandType type) =>
    <(double, double)>[
      for (final FramePrimitive p in _primitives(r, page))
        if (p.elementId == type.name) (p.bounds.x, p.bounds.y),
    ];

String _text(RenderedReport r, int page, BandType type) => _primitives(r, page)
    .whereType<TextRunPrimitive>()
    .firstWhere((TextRunPrimitive p) => p.elementId == type.name)
    .lines
    .map((TextLine l) => l.text)
    .join();

void main() {
  group('with one column', () {
    test('the header sits below the page header, the footer above the page\'s',
        () {
      final RenderedReport r = _render(
          _report(
            furniture: PageFurniture(
              pageHeader: _band(BandType.pageHeader, 30),
              columnHeader: _header(),
              columnFooter: _footer(),
              pageFooter: _band(BandType.pageFooter, 18),
            ),
          ),
          8);
      // 180 - 30 - 15 - 12 - 18 = 105pt of body: five rows of 20.
      expect(r.pageCount, 2);
      for (int page = 0; page < 2; page++) {
        expect(_at(r, page, BandType.pageHeader), <(double, double)>[(15, 10)]);
        expect(
            _at(r, page, BandType.columnHeader), <(double, double)>[(15, 40)]);
        expect(_at(r, page, BandType.detail).first, (15.0, 55.0));
        expect(
            _at(r, page, BandType.columnFooter), <(double, double)>[(15, 160)]);
        expect(
            _at(r, page, BandType.pageFooter), <(double, double)>[(15, 172)]);
      }
      expect(_at(r, 0, BandType.detail), hasLength(5));
      expect(_at(r, 1, BandType.detail), hasLength(3));
      expect(r.diagnostics.entries, isEmpty);
    });

    test('the title stays on top of page one', () {
      final RenderedReport r = _render(
          _report(
            title: _band(BandType.title, 25),
            furniture: PageFurniture(
              pageHeader: _band(BandType.pageHeader, 30),
              columnHeader: _header(),
            ),
          ),
          1);
      expect(_at(r, 0, BandType.title), <(double, double)>[(15, 10)]);
      expect(_at(r, 0, BandType.pageHeader), <(double, double)>[(15, 35)]);
      expect(_at(r, 0, BandType.columnHeader), <(double, double)>[(15, 65)]);
      expect(_at(r, 0, BandType.detail), <(double, double)>[(15, 80)]);
    });

    test('a repeated group header prints below the column header', () {
      final RenderedReport r = _render(
          _report(
            furniture: PageFurniture(columnHeader: _header()),
            groups: <GroupLevel>[
              GroupLevel(
                id: 'g',
                name: 'g',
                key: '1',
                reprintHeaderOnEachPage: true,
                header: _band(BandType.groupHeader, 20),
              ),
            ],
          ),
          10);
      expect(r.pageCount, 2);
      expect(_at(r, 1, BandType.columnHeader), <(double, double)>[(15, 10)]);
      expect(_at(r, 1, BandType.groupHeader), <(double, double)>[(15, 25)]);
    });

    test('a hidden band keeps its height', () {
      final RenderedReport r = _render(
          _report(
            furniture: PageFurniture(
              columnHeader: _header().copyWith(
                  visible: const BoolProperty(
                      expression: r'$V{PAGE_NUMBER} == "2"')),
            ),
          ),
          12);
      expect(_at(r, 0, BandType.columnHeader), isEmpty);
      expect(_at(r, 0, BandType.detail).first, (15.0, 25.0));
      expect(_at(r, 1, BandType.columnHeader), <(double, double)>[(15, 10)]);
    });

    test('a page without rows still has its bands', () {
      final RenderedReport r = _render(
          _report(
              furniture: PageFurniture(
                  columnHeader: _header(),
                  background: _band(BandType.background, 180))),
          0);
      expect(_at(r, 0, BandType.columnHeader), hasLength(1));
      expect(_at(r, 0, BandType.background), hasLength(1));
    });
  });

  group('with several columns', () {
    final PageFurniture furniture = PageFurniture(
      columnHeader: _header(),
      columnFooter: _footer(),
      background: _band(BandType.background, 180),
    );

    test('each column has its copy, also an empty one', () {
      // 180 - 27 = 153pt: six rows of 20 + 5, so 18 labels a page.
      final RenderedReport r =
          _render(_report(furniture: furniture, columns: _threeColumns), 19);
      expect(r.pageCount, 2);
      expect(_at(r, 1, BandType.detail), <(double, double)>[(15, 25)]);
      for (int page = 0; page < 2; page++) {
        expect(_at(r, page, BandType.columnHeader),
            <(double, double)>[(15, 10), (135, 10), (255, 10)]);
        expect(_at(r, page, BandType.columnFooter),
            <(double, double)>[(15, 178), (135, 178), (255, 178)]);
        expect(_at(r, page, BandType.background), <(double, double)>[(15, 10)]);
      }
    });

    test('without any label the columns are still marked', () {
      final RenderedReport r =
          _render(_report(furniture: furniture, columns: _threeColumns), 0);
      expect(_at(r, 0, BandType.columnHeader), hasLength(3));
    });

    test('a layout that is not in effect does not repeat them', () {
      // A title makes the body no label grid, so the rows run in one column.
      final RenderedReport r = _render(
          _report(
              furniture: furniture,
              columns: _threeColumns,
              title: _band(BandType.title, 20)),
          2);
      expect(_at(r, 0, BandType.columnHeader), hasLength(1));
    });

    test('onElementPrint sees every copy with its band type', () {
      final List<(BandType, int)> seen = <(BandType, int)>[];
      final RenderedReport r =
          _render(_report(furniture: furniture, columns: _threeColumns), 1,
              options: RenderOptions(
                  onElementPrint: (ReportElement e, ElementPrintContext c) {
        if (c.bandType != BandType.detail) seen.add((c.bandType, c.pageNumber));
        return e;
      }));
      r.pageAt(0);
      expect(seen, <(BandType, int)>[
        (BandType.background, 1),
        (BandType.columnHeader, 1),
        (BandType.columnHeader, 1),
        (BandType.columnHeader, 1),
        (BandType.columnFooter, 1),
        (BandType.columnFooter, 1),
        (BandType.columnFooter, 1),
      ]);
    });

    test('a total in a column band prints !ERR, in the background the total',
        () {
      final RenderedReport r = _render(
          _report(
              columns: _threeColumns,
              furniture: PageFurniture(
                columnFooter: _footer(12, r'SUM($F{n})'),
                background: _band(BandType.background, 180,
                    expression: r'FORMAT(SUM($F{n}), "0")'),
              )),
          3);
      expect(_text(r, 0, BandType.columnFooter), '!ERR');
      expect(_text(r, 0, BandType.background), '6');
      expect(
          r.diagnostics.entries
              .where((Diagnostic d) => d.elementId == 'columnFooter'),
          isNotEmpty);
    });
  });

  group('the background', () {
    test('takes no room and repeats on every page', () {
      final ReportDefinition without = _report();
      final ReportDefinition with_ = _report(
          furniture:
              PageFurniture(background: _band(BandType.background, 180)));
      final RenderedReport a = _render(without, 12);
      final RenderedReport b = _render(with_, 12);
      expect(b.pageCount, a.pageCount);
      for (int page = 0; page < a.pageCount; page++) {
        final List<FramePrimitive> withBackground = _primitives(b, page);
        expect(withBackground.first.elementId, 'background');
        expect(withBackground.skip(1), _primitives(a, page));
      }
    });

    test('a design-only scan over the whole page shows, and is not exported',
        () {
      final PageFormat page =
          _page.copyWith(margins: const JetEdgeInsets.all(0));
      final RenderedReport r = _render(
          _report(
              page: page,
              furniture: PageFurniture(
                pageHeader: _band(BandType.pageHeader, 30),
                background: Band(
                  id: 'form',
                  type: BandType.background,
                  height: page.height,
                  elements: <ReportElement>[
                    ImageElement(
                      id: 'scan',
                      bounds: JetRect(
                          x: 0, y: 0, width: page.width, height: page.height),
                      source: BytesImageSource(Uint8List.fromList(<int>[1, 2])),
                      printable: false,
                    ),
                  ],
                ),
              )),
          10);
      expect(r.pageCount, 2);
      for (int i = 0; i < r.pageCount; i++) {
        final PageFrame frame = frameOf(r.pageAt(i));
        expect(frame.primitives.first, isA<ImagePrimitive>());
        expect(frame.primitives.first.elementId, 'scan');
        expect(frame.primitives.first.bounds,
            const JetRect(x: 0, y: 0, width: 400, height: 200));
        expect(frame.printed.primitives, frame.primitives.skip(1));
        expect(frame.printed.primitives.whereType<ImagePrimitive>(), isEmpty);
      }
    });

    test('paints first, then the watermark, the body and the chrome', () {
      final RenderedReport r = _render(
          _report(
            furniture: PageFurniture(
              pageHeader: _band(BandType.pageHeader, 10),
              columnHeader: _header(),
              columnFooter: _footer(),
              pageFooter: _band(BandType.pageFooter, 10),
              background: _band(BandType.background, 180),
              watermark: const Watermark(text: 'DRAFT'),
            ),
          ),
          1);
      expect(
          _primitives(r, 0)
              .map((FramePrimitive p) => p.elementId ?? 'watermark'),
          <String>[
            'background',
            'watermark',
            'detail',
            'pageHeader',
            'columnHeader',
            'columnFooter',
            'pageFooter',
          ]);
    });

    test('can be a letterhead for the first page only', () {
      final RenderedReport r = _render(
          _report(
              furniture: PageFurniture(
                  background: _band(BandType.background, 180,
                      visible: const BoolProperty(
                          expression: r'$V{PAGE_NUMBER} == "1"')))),
          12);
      expect(_at(r, 0, BandType.background), hasLength(1));
      expect(_at(r, 1, BandType.background), isEmpty);
    });
  });

  group('what they can read', () {
    test('page variables and parameters', () {
      const String expression =
          r'CONCAT($P{who}, " ", $V{PAGE_NUMBER}, "/", $V{PAGE_COUNT})';
      final RenderedReport r = _render(
          _report(
            furniture: PageFurniture(
              columnHeader: _header(15, expression),
              columnFooter: _footer(12, expression),
              background:
                  _band(BandType.background, 180, expression: expression),
            ),
          ),
          10,
          options:
              const RenderOptions(parameters: <String, Object?>{'who': 'Ada'}));
      for (final BandType type in <BandType>[
        BandType.columnHeader,
        BandType.columnFooter,
        BandType.background,
      ]) {
        expect(_text(r, 1, type), 'Ada 2/2', reason: type.name);
      }
    });

    test('page totals, carried on from page to page', () {
      final RenderedReport r = _render(
          _report(
            furniture: PageFurniture(
              columnHeader: _header(20, r'FORMAT(BROUGHT(SUM($F{n})), "0")'),
              columnFooter: _footer(20, r'FORMAT(CARRIED(SUM($F{n})), "0")'),
              background: _band(BandType.background, 180,
                  expression: r'FORMAT(SUM($F{n}), "0")'),
            ),
          ),
          10);
      // 140pt of body: seven rows.
      expect(r.pageCount, 2);
      expect(_text(r, 0, BandType.columnFooter), '28');
      expect(_text(r, 1, BandType.columnHeader), '28');
      expect(_text(r, 1, BandType.columnFooter), '55');
      expect(_text(r, 1, BandType.background), '27');
      expect(r.diagnostics.entries, isEmpty);
    });

    test('a field has no value, with one warning however many pages', () {
      final RenderedReport r = _render(
          _report(
              furniture: PageFurniture(columnHeader: _header(15, r'$F{n}'))),
          20);
      for (int page = 0; page < r.pageCount; page++) {
        r.pageAt(page);
      }
      expect(r.diagnostics.entries, hasLength(1));
      expect(r.diagnostics.entries.single.elementId, 'columnHeader');
    });
  });

  group('on roll paper', () {
    test('the footer follows the content and the page grows by both', () {
      final PageFormat roll = _page.copyWith(height: 40, continuous: true);
      final RenderedReport r = _render(
          _report(
            page: roll,
            furniture: PageFurniture(
              columnHeader: _header(),
              columnFooter: _footer(),
              pageFooter: _band(BandType.pageFooter, 18),
              background: _band(BandType.background, 500),
            ),
          ),
          12);
      expect(r.pageCount, 1);
      // 10 + 15 + 12 * 20 = 265, then 12 + 18 and the margin of 10.
      expect(frameOf(r.pageAt(0)).page.height, 305);
      expect(_at(r, 0, BandType.columnHeader), <(double, double)>[(15, 10)]);
      expect(_at(r, 0, BandType.columnFooter), <(double, double)>[(15, 265)]);
      expect(_at(r, 0, BandType.pageFooter), <(double, double)>[(15, 277)]);
      expect(_at(r, 0, BandType.background), <(double, double)>[(15, 10)]);
    });
  });
}
