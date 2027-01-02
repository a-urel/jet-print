# jet_print

[![Sponsor](https://img.shields.io/badge/Sponsor-%E2%9D%A4-ea4aaa?logo=githubsponsors&logoColor=white)](https://github.com/sponsors/a-urel)
[![Buy me a coffee](https://img.shields.io/badge/Buy%20me%20a%20coffee-FFDD00?logo=buymeacoffee&logoColor=black)](https://buymeacoffee.com/yazemo)

Build **WYSIWYG report designers** in Flutter. Describe a report as a tree of
bands and elements, fill it with your data, then preview, export to PDF/PNG or
print it. Or give your users the visual designer and let them build the report
themselves.

![The jet_print designer: toolbox, canvas, data fields and property inspector](https://raw.githubusercontent.com/a-urel/jet-print/main/packages/jet_print/doc/screenshots/designer.png)

> **Status: stable.** Within `2.x` an upgrade changes no public API, no
> default, and nothing a report prints for a definition `validate` accepts;
> anything that would break these promises waits for `3.0`. There is one
> exception: a minor release may improve how a chart is drawn inside its box
> ([decision 0008](https://github.com/a-urel/jet-print/blob/main/docs/decisions/0008-one-chart-look-from-2-0.md)).
> What counts as breaking is set out in
> [decision 0004](https://github.com/a-urel/jet-print/blob/main/docs/decisions/0004-what-1-0-must-settle.md),
> and every change is listed in the [changelog](CHANGELOG.md).

## Features

- **Visual designer.** `JetReportWorkspace` gives you a toolbox, canvas,
  outline, data-field panel, property inspector and live preview in one widget,
  with undo/redo, zoom, rulers, grid snap, alignment and clipboard.
- **What you design is what prints.** The canvas, the preview, page thumbnails,
  PDF and PNG are all drawn from the same recorded page, so they cannot
  disagree.
- **Bands and groups.** Title, page header and footer, column header and
  footer, detail, group header/footer, summary and background bands; nested master–detail lists; multi-column
  label sheets.
- **Expressions and totals.** `$F{field}`, `$P{parameter}` and
  `$V{PAGE_NUMBER}` references, functions, and `SUM`/`AVG`/`COUNT`/`MIN`/`MAX`
  per group or for the whole report, with ICU number and date formats.
- **Elements.** Text, shapes, images, bar, line and pie charts, crosstab
  (pivot) tables, watermarks, and 20+ barcode and QR symbologies.
- **Data from anywhere.** In-memory rows, JSON, your own Dart objects, or a
  paged source.
- **Real output.** PDFs with selectable text and embedded fonts, PNG pages, and
  the system print dialog.
- **Saved as JSON.** Reports serialize to versioned JSON that newer and older
  builds both read without losing anything.
- **Themed and localized.** Follows your shadcn_ui theme, light or dark;
  English, German and Turkish built in.

## Screenshots

| Preview with page thumbnails | Charts |
| --- | --- |
| ![Invoice preview](https://raw.githubusercontent.com/a-urel/jet-print/main/packages/jet_print/doc/screenshots/preview_invoice.png) | ![Sales chart preview](https://raw.githubusercontent.com/a-urel/jet-print/main/packages/jet_print/doc/screenshots/preview_chart.png) |
| **Barcodes and QR codes** | **Dark theme** |
| ![Barcode gallery in the designer](https://raw.githubusercontent.com/a-urel/jet-print/main/packages/jet_print/doc/screenshots/designer_barcodes.png) | ![The designer in dark mode](https://raw.githubusercontent.com/a-urel/jet-print/main/packages/jet_print/doc/screenshots/designer_dark.png) |

All screenshots are from the
[playground app](https://github.com/a-urel/jet-print/tree/main/apps/jet_print_playground),
which has a dozen ready-made reports to try.

## Install

```sh
flutter pub add jet_print
```

Requires Flutter 3.44 or later. Runs on Android, iOS, web, macOS, Windows and
Linux. The visual designer is supported on desktop and the web; on Android and
iOS it runs, but is not yet verified on a device (see
[Platform notes](#platform-notes)).

## Quickstart

Describe a report. A title band prints once; the detail band prints once per
row, and its expression reads the row's `name` field:

```dart
const ReportDefinition greetingsReport = ReportDefinition(
  name: 'Greetings',
  page: PageFormat.a4Portrait,
  body: ReportBody(
    title: Band(
      id: 'title',
      type: BandType.title,
      height: 40,
      elements: <ReportElement>[
        TextElement(
          id: 'heading',
          bounds: JetRect(x: 0, y: 0, width: 300, height: 28),
          text: 'Greetings',
          style: JetTextStyle(fontSize: 20, weight: JetFontWeight.bold),
        ),
      ],
    ),
    root: DetailScope(
      id: 'root',
      children: <ScopeNode>[
        BandNode(Band(
          id: 'detail',
          type: BandType.detail,
          height: 24,
          elements: <ReportElement>[
            TextElement(
              id: 'greeting',
              bounds: JetRect(x: 0, y: 0, width: 300, height: 20),
              expression: r'"Hello, " + $F{name} + "!"',
            ),
          ],
        )),
      ],
    ),
  ),
);
```

A report that is only a detail band, without a title, needs one constructor:

```dart
final ReportDefinition namesReport = ReportDefinition.singleBand(
  name: 'Names',
  height: 20,
  elements: const <ReportElement>[
    TextElement(
      id: 'name',
      bounds: JetRect(x: 0, y: 0, width: 300, height: 16),
      expression: r'$F{name}',
    ),
  ],
);
```

Fill it with data, then export, print or preview the result:

```dart
/// 2. Fill it with data. Pages are laid out lazily, as they are read.
RenderedReport renderGreetings(List<String> names) =>
    const JetReportEngine().renderDefinition(
      greetingsReport,
      JetInMemoryDataSource(<Map<String, Object?>>[
        for (final String name in names) <String, Object?>{'name': name},
      ]),
    );

/// 3a. Export it headlessly: you own the bytes.
Future<Uint8List> exportGreetingsPdf(List<String> names) =>
    const JetReportExporter().toPdf(renderGreetings(names));

/// 3b. Or hand it to the system print dialog (false when the user cancels).
Future<bool> printGreetings(List<String> names) =>
    const JetReportPrinter().printReport(renderGreetings(names));
```

`JetReportPreview(report: report)` shows the result on screen, with page
navigation, zoom, thumbnails, PDF export and print buttons. It is built from
[shadcn_ui](https://pub.dev/packages/shadcn_ui) widgets, so it needs a
shadcn_ui theme above it, and the library's localizations. Add `shadcn_ui` to
your app's dependencies and wrap the preview in a `ShadApp`, or in a
`ShadTheme` if your app is a `MaterialApp`. Under a `MaterialApp` alone it
throws on its first build:

```dart
/// 3c. Or preview it. JetReportPreview is built from shadcn_ui widgets, so it
/// needs a shadcn_ui theme above it — a ShadApp, as here, or a ShadTheme inside
/// a MaterialApp — and the library's localizations. Without them it throws on
/// its first build.
class GreetingsApp extends StatelessWidget {
  /// Creates an app that previews [report].
  const GreetingsApp({super.key, required this.report});

  /// The filled report to preview.
  final RenderedReport report;

  @override
  Widget build(BuildContext context) => ShadApp(
        localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
          JetPrintLocalizations.delegate,
        ],
        supportedLocales: JetPrintLocalizations.supportedLocales,
        home: JetReportPreview(report: report),
      );
}
```

## Host the designer

The designer needs a shadcn_ui theme and the library's localizations above it:

```dart
Widget build(BuildContext context) => ShadApp(
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        JetPrintLocalizations.delegate,
      ],
      supportedLocales: JetPrintLocalizations.supportedLocales,
      home: const ReportDesignerPage(),
    );
```

`JetReportWorkspace` is the whole designer. The controller holds the design and
its undo history. `dataSchema` lists the fields users can drag onto the page,
and `renderReport` fills the design for the Preview tab:

```dart
class _ReportDesignerPageState extends State<ReportDesignerPage> {
  // The controller holds the design and its undo history.
  final JetReportDesignerController _controller = JetReportDesignerController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => JetReportWorkspace(
        controller: _controller,
        dataSchema: customerSchema,
        renderReport: (ReportDefinition definition) =>
            const JetReportEngine().renderDefinition(definition, customerRows),
      );
}
```

The workspace also takes `onSaveRequested`, `onOpenRequested`, `onExportPdf`
and `onPrint` callbacks, which add the matching toolbar buttons, plus `fonts`
for your own font families. Export and print receive the rendered report and
may be async: the button stays disabled until the returned future completes,
and a failure goes to `onError`.

## Save and reopen designs

A design is plain, versioned JSON. Store it wherever you like:

```dart
/// Saves the current design as versioned JSON.
String saveReport(JetReportDesignerController controller) =>
    JetReportFormat.encodeDefinitionJson(controller.definition);

/// Opens a saved design in the designer.
void openReport(JetReportDesignerController controller, String json) =>
    controller.open(JetReportFormat.decodeDefinitionJson(json));
```

Each document records the lowest schema version that holds it, and
`JetReportFormat.schemaVersion` is the newest one this build reads and writes.
Older documents are migrated as they load. A newer one throws
`NewerReportVersionException`: the app needs an update. A damaged one throws
`MalformedReportException`. Both are a `ReportFormatException`, if one `catch`
is enough for you.

## Bind your data

Rows can come from JSON:

```dart
final JetDataSource ordersFromJson = JetJsonDataSource.parse(
  '''
  [
    {"region": "North", "customer": "Ada", "amount": 120.5},
    {"region": "North", "customer": "Grace", "amount": 80},
    {"region": "South", "customer": "Linus", "amount": 42.25}
  ]
  ''',
  fields: salesSchema.fields,
);
```

or from your own classes, mapped to rows as the report reads them:

```dart
final JetDataSource ordersFromObjects = JetObjectDataSource<Order>(
  const <Order>[
    Order('North', 'Ada', 120.5),
    Order('North', 'Grace', 80),
    Order('South', 'Linus', 42.25),
  ],
  fields: salesSchema.fields,
  row: (Order o) => <String, Object?>{
    'region': o.region,
    'customer': o.customer,
    'amount': o.amount,
  },
);
```

A group breaks whenever its key changes, so sort the rows by it. Each group
gets a header and a footer band; `SUM` in the footer totals the group, and the
same expression in the summary band totals the report:

```dart
GroupLevel(
  id: 'region',
  name: 'Region',
  key: r'$F{region}',
  header: Band(
    id: 'regionHeader',
    type: BandType.groupHeader,
    height: 24,
    elements: <ReportElement>[
      TextElement(
        id: 'regionName',
        bounds: JetRect(x: 0, y: 0, width: 200, height: 20),
        expression: r'$F{region}',
        style: JetTextStyle(weight: JetFontWeight.bold),
      ),
    ],
  ),
  footer: Band(
    id: 'regionFooter',
    type: BandType.groupFooter,
    height: 24,
    elements: <ReportElement>[
      TextElement(
        id: 'subtotal',
        bounds: JetRect(x: 300, y: 0, width: 100, height: 20),
        expression: r'SUM($F{amount})',
        format: JetFormatPatterns.decimal,
      ),
    ],
  ),
),
```

`JetFormatPatterns.decimal` prints `1,234.50`, with the separators of
`RenderOptions.locale`. `JetFormatPatterns.currency` adds the currency, which
`RenderOptions.currencySymbol` names.

An aggregate (`SUM`, `AVG`, `COUNT`, `MIN`, `MAX`) totals the rows of the band
it sits in. These bands compute one:

- the **summary band**, over every row of the report;
- the **header or footer of a group**, over that group's rows;
- the **footer of a nested scope**, such as an order's lines, over that scope's
  rows;
- the **page header and footer**, over the rows on that page. So do the column
  header and footer, except in a label grid with several columns, and the
  background.

A nested scope takes `groups` as the top-level scope does, so an invoice's lines
can print by VAT rate with a subtotal each. Its rows must arrive ordered by the
group's key.

In all of them, an aggregate's argument can be an expression over several
fields of one row, as in `SUM($F{qty} * $F{unitPrice})`. The aggregate can also
sit inside arithmetic or another function, as in
`SUM($F{debit}) - SUM($F{credit})` or `ROUND(AVG($F{amount}), 2)`. Anywhere
else, such as the title or a detail band, no aggregate is computed, and
`validate` reports an element whose whole expression is one as an error. If the
rows are not sorted by a group's key, render warns that the group prints more
than once.

In a group header, `SUM($F{amount})` is the whole group's total, already known
when the header prints. A report variable there still has the value it had on the
group's first row, as every field does.

In a page header or footer, `CARRIED(SUM($F{amount}))` is the total up to the end
of the page and `BROUGHT(SUM($F{amount}))` the total before it: put the first in
the footer and the second in the header, and the total is carried from page to
page. Both start over where a group of the top-level scope with `startNewPage`
opens a page. A page that a nested scope's group starts continues the count: an
invoice with a page per VAT rate carries one total.

The **column header and footer** print on every page, inside the page header and
footer; in a label grid with several columns they print once over each column. The
**background** prints on every page behind everything, and takes no room.

Page numbers come from `$V{PAGE_NUMBER}` and `$V{PAGE_COUNT}` in a page header
or footer. `$V{SECTION_PAGE_NUMBER}` and `$V{SECTION_PAGE_COUNT}` count within
the pages of one such group instead. `JetPageVariables` has these names as
constants.
`validate(definition, schema: schema)` checks every binding before you render.

## Print on pre-printed forms

Three settings help when the paper already carries a form:

- **Copies.** `RenderOptions(copies: [{'copyLabel': 'Original'}, {'copyLabel':
  'Copy 1'}])` renders the report once per entry, with those parameter values,
  into one document. The report prints the label with `{$P{copyLabel}}`.
- **A scan as a guide.** An element with `printable: false` shows in the designer
  and the preview, and is left out of the PDF, the PNG and the print job.
- **The printer's own error.** `printReport(report, adjustment:
  PrintAdjustment.mm(x: 2, y: -1.5))` moves what is printed 2 mm to the right and
  1.5 mm up; `scale` shrinks or enlarges it. Keep one adjustment for each
  printer in your app: the report does not store it. `toPdf` takes it too.

## What you can extend

Five seams are open to your app:

- **Data.** Implement `JetDataSource`, whose `open` returns a `DataSet`
  cursor, to read rows from a database, an API or anything else, and pass it
  to `renderDefinition`.
- **Fonts.** `RenderOptions.fonts` adds your own font families. The preview,
  PDF and print all draw with the same font files.
- **Expression functions.** `RenderOptions.functions` takes your own
  `JetFunction`s, for what only your app can compute, such as a total in words:
  `{INWORDS(SUM([total]))}`, or a lookup, such as the name that belongs to a
  group's key. Pass the same list to `JetReportDesigner.functions`
  or `JetReportWorkspace.functions`, so that the expression editor offers them.
  The report saves only the call, never the function.
- **Elements as they print.** `RenderOptions.onElementPrint` is called for each
  element just before it is painted, with the row it came from, and can change
  or hide it.
- **The print dialog.** `JetReportPrinter(presenter: ...)` takes a
  `PrintDialogPresenter` that replaces the system print dialog.

Element types are not on that list. They are a fixed set that ships with the
library: there is no API for registering your own, and adding one means changing
the [jet_print repository](https://github.com/a-urel/jet-print) itself. That keeps
the saved-JSON format limited to types this library defines, which is how a
report saved by one version still opens in another.

## Platform notes

On Android and iOS, rendering, PDF/PNG export, printing and
`JetReportPreview` are supported. `JetReportDesigner` and `JetReportWorkspace`
run there and work by touch, which is covered by tests at phone width, but they
are not yet supported on phones and tablets: that waits for a pass on real
devices, recorded in
[`docs/touch-authoring.md`](https://github.com/a-urel/jet-print/blob/main/docs/touch-authoring.md).

Reports look the same on every platform, but are not byte-identical: text
rasterization (PNG pixels) and PDF font subsetting vary by operating system. Do
not compare exported files across platforms byte for byte.

A report is built in memory. Rendering fills every row and works out the
page breaks for the whole report up front, which is how the page count is
known; each page's drawing is then built the first time it is asked for, and
kept. PDF export asks for every page and assembles the whole document before
returning its bytes. Memory therefore grows with the size of the report. As a rough guide, measured on a
simple tabular report, laying it out costs about 1.5 MB per 1,000 rows, and
exporting it to PDF about 0.3 MB more per page; 50,000 rows (about 1,000
pages) took some 370 MB to render and export. That is comfortable on a
desktop. On a phone, keep a single report to tens of thousands of rows, and
split a larger one, by period or by account for instance, into several.

Printing goes through the [`printing`](https://pub.dev/packages/printing)
package: a print dialog on macOS, Windows and Linux, the share sheet on iOS and
Android, and the browser's print dialog on the web. `printReport` returns
`false` when the user cancels, but on mobile and the web that is best-effort:
a dismissed dialog may still report success. On the web the library opens the
browser's dialog itself, without that package.

## Learn more

- [`example/`](example/): the code on this page, as complete files.
- [The playground app](https://github.com/a-urel/jet-print/tree/main/apps/jet_print_playground):
  a dozen full reports (invoice, labels, payroll, ledger, charts, pivot) in the
  designer.
- [How it works](https://github.com/a-urel/jet-print/tree/main/docs): the
  report model, data binding, pagination, painting and the designer, one page
  each.

## Support

If jet_print saves you time, you can support its development through
[GitHub Sponsors](https://github.com/sponsors/a-urel) or
[Buy Me a Coffee](https://buymeacoffee.com/yazemo).

## License

Apache-2.0. See [LICENSE](LICENSE).
