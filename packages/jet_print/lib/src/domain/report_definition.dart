/// The reified root of a report definition — replaces
/// [ReportTemplate].
///
/// A [ReportDefinition] states every band's role structurally instead of
/// inferring it from `type` + group-name + `collectionField` + position:
///
/// * [furniture] — record-blind, per-page chrome ([PageFurniture]).
/// * [body] — the data-driven content ([ReportBody]): once-bands plus a
///   [DetailScope] tree of first-class groups and ordered scope nodes.
///
/// Pure domain layer: no Flutter UI / rendering / designer imports
/// (`package:flutter/foundation.dart` for `listEquals` only, as elsewhere in
/// the domain seam).
library;

import 'band.dart';
import 'copy_support.dart';
import 'detail_scope.dart';
import 'page_format.dart';
import 'report_band.dart' show BandType;
import 'report_element.dart';
import 'report_parameter.dart';
import 'report_variable.dart';
import 'value_equality.dart';
import 'watermark.dart';

/// Record-blind, per-page chrome. Every slot is laid out against a page-scoped
/// context (`PAGE_NUMBER`/`PAGE_COUNT`/params) with no data row — so a furniture
/// band carries no `$F{}` field bindings (validated), except inside an
/// aggregate.
///
/// In any of its bands an aggregate totals the rows on the page:
/// `SUM($F{amount})`. `CARRIED(SUM($F{amount}))` is the total up to the end of
/// the page and `BROUGHT(SUM($F{amount}))` the total before it. Both start over
/// on each page that a group with `startNewPage` opens, and
/// `$V{SECTION_PAGE_NUMBER}` and `$V{SECTION_PAGE_COUNT}` count the pages from
/// one such page to the next.
///
/// The one exception is [columnHeader] and [columnFooter] in a label grid with
/// several columns, where an aggregate prints `!ERR` and `validate` reports it:
/// a page's total under one column would pass for that column's.
///
/// From back to front a page paints [background], [watermark], the body, then
/// the headers and footers.
class PageFurniture with ValueEquality {
  /// Creates page furniture with the given (all optional) slots.
  const PageFurniture({
    this.pageHeader,
    this.pageFooter,
    this.columnHeader,
    this.columnFooter,
    this.background,
    this.watermark,
  });

  /// Laid out at the top of every page, on page one below the title.
  final Band? pageHeader;

  /// Laid out at the bottom of every page.
  final Band? pageFooter;

  /// Laid out on every page below [pageHeader], directly above the body. In a
  /// label grid (`Band.columnLayout`) with several columns it prints once over
  /// each column, at the column's left edge, also over one that stays empty.
  final Band? columnHeader;

  /// Laid out on every page directly above [pageFooter], at the bottom of the
  /// body rather than below the last row, and once per column as
  /// [columnHeader] is. On roll paper it follows the content.
  final Band? columnFooter;

  /// Drawn on every page behind everything else, [watermark] included: a frame,
  /// a letterhead or a form. It starts at the top left of the printable area
  /// and takes no room from the body. On roll paper it keeps its own height.
  final Band? background;

  /// The page watermark (faint text/image behind content), or null. It is
  /// painted over [background], so a filled background does not hide it.
  final Watermark? watermark;

  /// Returns a copy with the given slots replaced.
  ///
  /// Every slot is nullable, so each takes a thunk: omit to preserve, pass
  /// `() => value` to replace (`() => null` clears the slot).
  PageFurniture copyWith({
    Band? Function()? pageHeader,
    Band? Function()? pageFooter,
    Band? Function()? columnHeader,
    Band? Function()? columnFooter,
    Band? Function()? background,
    Watermark? Function()? watermark,
  }) =>
      PageFurniture(
        pageHeader: pick(pageHeader, this.pageHeader),
        pageFooter: pick(pageFooter, this.pageFooter),
        columnHeader: pick(columnHeader, this.columnHeader),
        columnFooter: pick(columnFooter, this.columnFooter),
        background: pick(background, this.background),
        watermark: pick(watermark, this.watermark),
      );

  @override
  List<Object?> get props => <Object?>[
        pageHeader,
        pageFooter,
        columnHeader,
        columnFooter,
        background,
        watermark,
      ];

  @override
  String toString() => 'PageFurniture('
      '${<String>[
        if (pageHeader != null) 'pageHeader',
        if (pageFooter != null) 'pageFooter',
        if (columnHeader != null) 'columnHeader',
        if (columnFooter != null) 'columnFooter',
        if (background != null) 'background',
        if (watermark != null) 'watermark',
      ].join(', ')})';
}

/// The data-driven content: once-bands plus the master [root] scope.
class ReportBody with ValueEquality {
  /// Creates a body over the master [root] scope.
  const ReportBody({
    this.title,
    this.summary,
    this.noData,
    required this.root,
  });

  /// Printed once at report start (no row context).
  final Band? title;

  /// Printed once at report end (final variable snapshot).
  final Band? summary;

  /// Printed instead of details when the data set is empty.
  final Band? noData;

  /// The master/root scope (`collectionField == null`).
  final DetailScope root;

  /// Returns a copy with the given fields replaced.
  ///
  /// The once-band slots are nullable, so each takes a thunk: omit to
  /// preserve, pass `() => band` to replace (`() => null` clears the slot).
  ReportBody copyWith({
    Band? Function()? title,
    Band? Function()? summary,
    Band? Function()? noData,
    DetailScope? root,
  }) =>
      ReportBody(
        title: pick(title, this.title),
        summary: pick(summary, this.summary),
        noData: pick(noData, this.noData),
        root: root ?? this.root,
      );

  @override
  List<Object?> get props => <Object?>[title, summary, noData, root];

  @override
  String toString() => 'ReportBody(${<String>[
        if (title != null) 'title',
        if (summary != null) 'summary',
        if (noData != null) 'noData',
        'root',
      ].join(', ')})';
}

/// An immutable, reified report definition: a named [page] layout with declared
/// [parameters] and [variables], record-blind [furniture], and a data-driven
/// [body]. Serializes to versioned JSON.
class ReportDefinition with ValueEquality {
  /// Creates a report definition.
  const ReportDefinition({
    required this.name,
    required this.page,
    this.parameters = const <ReportParameter>[],
    this.variables = const <ReportVariable>[],
    this.furniture = const PageFurniture(),
    required this.body,
  });

  /// The shortest way to a report: one band of [elements], [height] points high,
  /// printed once per row.
  ///
  /// ```dart
  /// ReportDefinition.singleBand(
  ///   name: 'Names',
  ///   height: 20,
  ///   elements: const <ReportElement>[
  ///     TextElement(
  ///       id: 'name',
  ///       bounds: JetRect(x: 0, y: 0, width: 300, height: 16),
  ///       expression: r'$F{name}',
  ///     ),
  ///   ],
  /// )
  /// ```
  ///
  /// The result is an ordinary definition: the band has the id `detail` and its
  /// scope the id `root`. A report with a title, groups or page numbers is
  /// written with the constructors, which can also be `const`.
  factory ReportDefinition.singleBand({
    required String name,
    PageFormat page = PageFormat.a4Portrait,
    required double height,
    required List<ReportElement> elements,
  }) =>
      ReportDefinition(
        name: name,
        page: page,
        body: ReportBody(
          root: DetailScope(
            id: 'root',
            children: <ScopeNode>[
              BandNode(Band(
                id: 'detail',
                type: BandType.detail,
                height: height,
                elements: elements,
              )),
            ],
          ),
        ),
      );

  /// Human-readable report name.
  final String name;

  /// The page the report is laid out onto.
  final PageFormat page;

  /// Declared parameters (external inputs resolved by `$P{}`).
  final List<ReportParameter> parameters;

  /// Declared variables (accumulated/derived values resolved by `$V{}`);
  /// a group-scoped variable's `resetGroup` holds a [GroupLevel] id.
  final List<ReportVariable> variables;

  /// Record-blind, per-page chrome.
  final PageFurniture furniture;

  /// The data-driven content.
  final ReportBody body;

  /// Whether [body] is a pure single-detail flow — the gate for the multi-column
  /// label grid: no once-bands, and a root scope with no groups, no
  /// footer, and exactly one [BandNode] child (the label template).
  bool get isPureSingleDetailBody {
    if (body.title != null || body.summary != null || body.noData != null) {
      return false;
    }
    final DetailScope root = body.root;
    if (root.groups.isNotEmpty || root.footer != null) return false;
    if (root.children.length != 1) return false;
    return root.children.single is BandNode;
  }

  /// The lone detail band when [isPureSingleDetailBody] holds, else null. The
  /// label grid activates when this band carries a non-null `columnLayout`.
  Band? get soleDetailBand {
    if (!isPureSingleDetailBody) return null;
    final ScopeNode only = body.root.children.single;
    return only is BandNode ? only.band : null;
  }

  /// Returns a copy with the given fields replaced.
  ReportDefinition copyWith({
    String? name,
    PageFormat? page,
    List<ReportParameter>? parameters,
    List<ReportVariable>? variables,
    PageFurniture? furniture,
    ReportBody? body,
  }) =>
      ReportDefinition(
        name: name ?? this.name,
        page: page ?? this.page,
        parameters: parameters ?? this.parameters,
        variables: variables ?? this.variables,
        furniture: furniture ?? this.furniture,
        body: body ?? this.body,
      );

  @override
  List<Object?> get props =>
      <Object?>[name, page, parameters, variables, furniture, body];

  @override
  String toString() => 'ReportDefinition("$name", $page, '
      '${parameters.length} param(s), ${variables.length} variable(s))';
}
