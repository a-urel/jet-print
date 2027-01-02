// A design-only element (#139, decision 0013) is in the preview's frame and in
// no exported one. Both come from the same frame: the exporter drops what the
// layouter marked, and paints the rest as it always did.
@TestOn('vm')
library;

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:jet_print/jet_print.dart';
import 'package:jet_print/src/rendering/engine/rendered_report.dart'
    show frameOf;
import 'package:jet_print/src/rendering/frame/page_frame.dart';
import 'package:jet_print/src/rendering/frame/primitive.dart';

import '../support/printed_text.dart';
import 'support/export_fixtures.dart';
import 'support/pdf_inspector.dart';

const JetRect _box = JetRect(x: 0, y: 0, width: 100, height: 20);

/// A scan, a guide text and a guide shape beside what is printed, in furniture
/// and body, over two rows.
ReportDefinition _definition({required bool printable, bool guides = true}) =>
    ReportDefinition(
      name: 'form',
      page: const PageFormat(
          width: 200, height: 200, margins: JetEdgeInsets.all(10)),
      furniture: PageFurniture(
        pageHeader: Band(
            id: 'h',
            type: BandType.pageHeader,
            height: 20,
            elements: <ReportElement>[
              if (guides)
                TextElement(
                    id: 'guide',
                    bounds: _box,
                    text: '',
                    expression: r'"guide " + $V{PAGE_NUMBER}',
                    printable: printable),
            ]),
      ),
      body: ReportBody(
        root: DetailScope(id: 'root', children: <ScopeNode>[
          BandNode(Band(
              id: 'd',
              type: BandType.detail,
              height: 30,
              elements: <ReportElement>[
                if (guides) ...<ReportElement>[
                  ImageElement(
                      id: 'scan',
                      bounds: _box,
                      source: const FieldImageSource('scan'),
                      printable: printable),
                  TextElement(
                      id: 'bound',
                      bounds: _box,
                      text: '',
                      expression: r'"field " + $F{name}',
                      printable: printable),
                  ShapeElement(
                      id: 'box',
                      bounds: _box,
                      kind: ShapeKind.rectangle,
                      style: const JetBoxStyle(fill: JetColor(0xFFFF0000)),
                      printable: printable),
                ],
                const TextElement(
                    id: 'name',
                    bounds: _box,
                    text: '',
                    expression: r'$F{name}'),
              ])),
        ]),
      ),
    );

RenderedReport _render(
  ReportDefinition definition, {
  JetElementPrintCallback? onElementPrint,
}) =>
    const JetReportEngine().renderDefinition(
      definition,
      JetInMemoryDataSource(<Map<String, Object?>>[
        for (final String n in <String>['one', 'two'])
          <String, Object?>{'name': n, 'scan': tinyPngBytes()},
      ]),
      options: RenderOptions(onElementPrint: onElementPrint),
    );

Future<Uint8List> _pixels(Uint8List png) async {
  final ui.Codec codec = await ui.instantiateImageCodec(png);
  final ui.Image image = (await codec.getNextFrame()).image;
  final ByteData data = (await image.toByteData())!;
  image.dispose();
  codec.dispose();
  return data.buffer.asUint8List();
}

void main() {
  test('the preview shows it', () {
    final RenderedReport report = _render(_definition(printable: false));
    expect(printedTextOf(report, 0),
        <String>{'guide 1', 'field one', 'one', 'field two', 'two'});
    expect(frameOf(report.pageAt(0)).primitives,
        frameOf(_render(_definition(printable: true)).pageAt(0)).primitives);
  });

  test('the PDF is the one without it, down to the last byte', () async {
    final Uint8List pdf = await const JetReportExporter()
        .toPdf(_render(_definition(printable: false)));
    final PdfInspector inspector = PdfInspector(pdf);
    expect(inspector.allText, <String>{'one', 'two'});
    expect(inspector.imageDrawsOn(0), isEmpty);
    expect(
        pdf,
        await const JetReportExporter()
            .toPdf(_render(_definition(printable: true, guides: false))));
  });

  testWidgets('the PNG is the one without it', (WidgetTester tester) async {
    await tester.runAsync(() async {
      Future<Uint8List> png(ReportDefinition d) async =>
          _pixels(await const JetReportExporter().pageToPng(_render(d), 0));
      final Uint8List hidden = await png(_definition(printable: false));
      expect(hidden, await png(_definition(printable: true, guides: false)));
      expect(hidden, isNot(await png(_definition(printable: true))));
    });
  });

  test('the print job is the PDF', () async {
    late Uint8List sent;
    final RenderedReport report = _render(_definition(printable: false));
    await JetReportPrinter(presenter: (Uint8List bytes,
        {required String jobName,
        required double pageWidthPt,
        required double pageHeightPt}) async {
      sent = bytes;
      return true;
    }).printReport(report);
    expect(PdfInspector(sent).allText, <String>{'one', 'two'});
  });

  test('it still takes its place, so pages break alike', () {
    ReportDefinition tall(bool printable) => ReportDefinition(
          name: 'tall',
          page: const PageFormat(
              width: 200, height: 100, margins: JetEdgeInsets.all(10)),
          body: ReportBody(
            root: DetailScope(id: 'root', children: <ScopeNode>[
              BandNode(Band(
                  id: 'd',
                  type: BandType.detail,
                  height: 50,
                  elements: <ReportElement>[
                    TextElement(
                        id: 'x', bounds: _box, text: 'x', printable: printable),
                  ])),
            ]),
          ),
        );
    expect(_render(tall(false)).pageCount, 2);
    expect(_render(tall(true)).pageCount, 2);
  });

  test('onElementPrint can decide it, per element', () async {
    final RenderedReport report = _render(
      _definition(printable: true),
      onElementPrint: (ReportElement e, ElementPrintContext c) =>
          e.withPrintable(e.id == 'name' && c.fields['name'].toString() != ''),
    );
    expect(PdfInspector(await const JetReportExporter().toPdf(report)).allText,
        <String>{'one', 'two'});
    expect(printedTextOf(report, 0), contains('field one'));
  });

  test('a frame with nothing to drop is handed on as it is', () {
    final PageFrame frame =
        frameOf(_render(_definition(printable: true)).pageAt(0));
    expect(frame.printed, same(frame));
    final PageFrame marked =
        frameOf(_render(_definition(printable: false)).pageAt(0));
    expect(marked, isNot(frame));
    expect(marked.printed.primitives.map((FramePrimitive p) => p.elementId),
        everyElement('name'));
  });
}
