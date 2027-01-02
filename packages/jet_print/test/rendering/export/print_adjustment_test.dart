// `PrintAdjustment` (#139, decision 0013): one printer's offset and scale, given
// when exporting or printing. The page keeps its size.
@TestOn('vm')
library;

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:jet_print/jet_print.dart';

import 'support/export_fixtures.dart';
import 'support/pdf_inspector.dart';

RenderedReport _report() => const JetReportEngine().renderDefinition(
    invoiceDefinition(), JetInMemoryDataSource(const <Map<String, Object?>>[]));

Future<Uint8List> _pdf(PrintAdjustment adjustment) =>
    const JetReportExporter().toPdf(_report(), adjustment: adjustment);

/// The six numbers of the first matrix on page [index].
List<double> _matrix(PdfInspector pdf, int index) {
  final Match m = RegExp(r'^\s*q\s+((?:-?[\d.]+\s+){6})cm')
      .firstMatch(pdf.contentOf(index))!;
  return m.group(1)!.trim().split(RegExp(r'\s+')).map(double.parse).toList();
}

void main() {
  test('millimetres become points', () {
    const PrintAdjustment a = PrintAdjustment.mm(x: 25.4, y: -12.7, scale: 0.5);
    expect(a.dx, closeTo(72, 1e-9));
    expect(a.dy, closeTo(-36, 1e-9));
    expect(a.scale, 0.5);
    expect(a, const PrintAdjustment(dx: 72, dy: -36, scale: 0.5));
  });

  test('none changes no byte', () async {
    final Uint8List plain = await const JetReportExporter().toPdf(_report());
    expect(await _pdf(PrintAdjustment.none), plain);
    expect(await _pdf(const PrintAdjustment.mm()), plain);
  });

  test('an offset moves every page right and down, and not its edges',
      () async {
    final PdfInspector plain = PdfInspector(await _pdf(PrintAdjustment.none));
    final PdfInspector moved =
        PdfInspector(await _pdf(const PrintAdjustment(dx: 6.5, dy: 3.25)));
    expect(moved.pageCount, plain.pageCount);
    for (int i = 0; i < moved.pageCount; i++) {
      // PDF y points up, so down is negative.
      expect(_matrix(moved, i), <double>[1, 0, 0, 1, 6.5, -3.25]);
      expect(moved.mediaBoxOf(i), plain.mediaBoxOf(i));
      expect(moved.textOnPage(i), plain.textOnPage(i));
    }
  });

  test('a scale keeps the top left corner in place', () async {
    final PdfInspector pdf =
        PdfInspector(await _pdf(const PrintAdjustment(scale: 0.5)));
    final double height = pdf.mediaBoxOf(0)[3];
    final List<double> m = _matrix(pdf, 0);
    expect(m.sublist(0, 5), <double>[0.5, 0, 0, 0.5, 0]);
    // The top edge, y = height, lands on itself.
    expect(0.5 * height + m[5], closeTo(height, 1e-3));
  });

  test('the saved graphics state is restored', () async {
    final PdfInspector pdf =
        PdfInspector(await _pdf(const PrintAdjustment(dx: 5)));
    final String content = pdf.contentOf(0);
    int count(String op) =>
        RegExp('(^|\\s)$op(?=\\s|\$)').allMatches(content).length;
    expect(count('q'), count('Q'));
  });

  test('values no printer can use are refused', () async {
    for (final PrintAdjustment bad in const <PrintAdjustment>[
      PrintAdjustment(scale: 0),
      PrintAdjustment(scale: -1),
      PrintAdjustment(scale: double.nan),
      PrintAdjustment(scale: double.infinity),
      PrintAdjustment(dx: double.nan),
      PrintAdjustment(dy: double.infinity),
    ]) {
      await expectLater(() => _pdf(bad), throwsArgumentError);
    }
  });

  test('the printer hands it on and keeps the page size', () async {
    const PrintAdjustment adjustment = PrintAdjustment.mm(x: 1.5);
    late Uint8List sent;
    late double width;
    await JetReportPrinter(presenter: (Uint8List bytes,
        {required String jobName,
        required double pageWidthPt,
        required double pageHeightPt}) async {
      sent = bytes;
      width = pageWidthPt;
      return true;
    }).printReport(_report(), adjustment: adjustment);
    expect(sent, await _pdf(adjustment));
    expect(width, 400);
  });
}
