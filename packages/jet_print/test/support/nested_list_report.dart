// Orders with lines: the report the nested-group tests print, and what each
// page of it printed.
import 'package:jet_print/jet_print.dart';

/// A text [expression] in a box 10 high.
TextElement cell(
  String id,
  String expression, {
  double y = 0,
  String? format,
  BoolProperty visible = const BoolProperty(),
}) =>
    TextElement(
      id: id,
      bounds: JetRect(x: 0, y: y, width: 400, height: 10),
      text: '',
      expression: expression,
      format: format,
      visible: visible,
    );

/// A band 20 high unless [height] says otherwise.
Band band(
  String id,
  BandType type,
  List<ReportElement> elements, {
  double height = 20,
  BoolProperty visible = const BoolProperty(),
}) =>
    Band(
        id: id,
        type: type,
        height: height,
        elements: elements,
        visible: visible);

/// A group by [key]. Its header is the band `<id>.h`, its footer `<id>.f`.
GroupLevel groupBy(
  String id,
  String key, {
  List<ReportElement>? header,
  List<ReportElement>? footer,
  BoolProperty headerVisible = const BoolProperty(),
  double headerHeight = 20,
  bool keepTogether = false,
  bool reprint = false,
  bool startNewPage = false,
}) =>
    GroupLevel(
      id: id,
      name: 'Group $id',
      key: key,
      keepTogether: keepTogether,
      reprintHeaderOnEachPage: reprint,
      startNewPage: startNewPage,
      header: header == null
          ? null
          : band('$id.h', BandType.groupHeader, header,
              visible: headerVisible, height: headerHeight),
      footer:
          footer == null ? null : band('$id.f', BandType.groupFooter, footer),
    );

/// The nested list `lines`, one detail band `line` per record by default.
NestedScope linesOf({
  List<GroupLevel> groups = const <GroupLevel>[],
  List<ReportElement>? footer,
  List<ScopeNode>? children,
  String id = 'lines',
  String field = 'lines',
}) =>
    NestedScope(DetailScope(
      id: id,
      collectionField: field,
      groups: groups,
      footer: footer == null
          ? null
          : band('$id.footer', BandType.groupFooter, footer),
      children: children ??
          <ScopeNode>[
            BandNode(band('line', BandType.detail,
                <ReportElement>[cell('line', r'$F{n}')])),
          ],
    ));

/// A report whose main rows print [children], on a page with 780 points of room
/// unless [page] says otherwise.
ReportDefinition ordersReport(
  List<ScopeNode> children, {
  List<GroupLevel> groups = const <GroupLevel>[],
  List<ReportVariable> variables = const <ReportVariable>[],
  PageFurniture furniture = const PageFurniture(),
  PageFormat page =
      const PageFormat(width: 500, height: 800, margins: JetEdgeInsets.all(10)),
}) =>
    ReportDefinition(
      name: 'orders',
      page: page,
      variables: variables,
      furniture: furniture,
      body: ReportBody(
        root: DetailScope(id: 'root', groups: groups, children: children),
      ),
    );

/// The fields of the orders below.
const List<FieldDef> orderFields = <FieldDef>[
  FieldDef('no', type: JetFieldType.string),
  FieldDef('amt', type: JetFieldType.double),
  FieldDef('lines', type: JetFieldType.collection, fields: <FieldDef>[
    FieldDef('n', type: JetFieldType.string),
    FieldDef('vat', type: JetFieldType.string),
    FieldDef('kind', type: JetFieldType.string),
    FieldDef('amt', type: JetFieldType.double),
    FieldDef('x', type: JetFieldType.double),
    FieldDef('parts', type: JetFieldType.collection, fields: <FieldDef>[
      FieldDef('p', type: JetFieldType.string),
      FieldDef('w', type: JetFieldType.double),
      FieldDef('x', type: JetFieldType.double),
    ]),
    FieldDef('notes', type: JetFieldType.collection, fields: <FieldDef>[
      FieldDef('w2', type: JetFieldType.double),
      FieldDef('q', type: JetFieldType.double),
    ]),
    FieldDef('marks', type: JetFieldType.collection, fields: <FieldDef>[
      FieldDef('q', type: JetFieldType.double),
    ]),
  ]),
];

/// One line of an order.
Map<String, Object?> line(
  String n,
  String vat,
  Object? amt, {
  String kind = 'k',
  List<(String, num)> parts = const <(String, num)>[],
}) =>
    <String, Object?>{
      'n': n,
      'vat': vat,
      'kind': kind,
      'amt': amt,
      'x': amt,
      'parts': <Map<String, Object?>>[
        for (final (String p, num w) in parts)
          <String, Object?>{'p': p, 'w': w, 'x': w},
      ],
      'notes': const <Map<String, Object?>>[],
      'marks': const <Map<String, Object?>>[],
    };

/// One order. Its own `amt` must never stand in for a line's.
Map<String, Object?> order(String no, List<Map<String, Object?>> lines) =>
    <String, Object?>{'no': no, 'amt': 99.5, 'lines': lines};

/// Everything a render printed.
class Printed {
  /// Creates the record of one render.
  Printed(this.pages, this.diagnostics);

  /// The `(element id, text)` of every text, page by page, top to bottom.
  final List<List<(String, String)>> pages;

  /// What the render reported.
  final List<Diagnostic> diagnostics;

  /// The texts element [id] printed, in page order.
  List<String> texts(String id) => <String>[
        for (final List<(String, String)> page in pages)
          for (final (String i, String text) in page)
            if (i == id) text,
      ];

  /// [texts] as numbers, which read the same on the web.
  List<double?> numbers(String id) => texts(id).map(double.tryParse).toList();

  /// Each page as `id:text` words.
  List<String> get lines => <String>[
        for (final List<(String, String)> page in pages)
          page.map(((String, String) e) => '${e.$1}:${e.$2}').join(' '),
      ];

  /// Every warning and error.
  List<String> get problems => <String>[
        for (final Diagnostic d in diagnostics)
          if (d.severity != DiagnosticSeverity.info) d.message,
      ];
}

/// Renders [def] over [orders] through the public engine.
Printed printOrders(
  ReportDefinition def,
  List<Map<String, Object?>> orders, {
  List<FieldDef>? fields = orderFields,
}) {
  final List<List<(String, String)>> pages = <List<(String, String)>>[];
  final RenderedReport report = const JetReportEngine().renderDefinition(
    def,
    fields == null
        ? JetInMemoryDataSource(orders)
        : JetInMemoryDataSource(orders, fields: fields),
    options: RenderOptions(
      onElementPrint: (ReportElement e, ElementPrintContext c) {
        while (pages.length < c.pageNumber) {
          pages.add(<(String, String)>[]);
        }
        if (e is TextElement) pages[c.pageNumber - 1].add((e.id, e.text));
        return e;
      },
    ),
  );
  for (int p = 0; p < report.pageCount; p++) {
    report.pageAt(p);
  }
  return Printed(pages, report.diagnostics.entries.toList());
}
