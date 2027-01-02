// Justified text: the measurer decides where each word goes, once, and both
// painters draw the words there. Nothing but the word positions may depend on
// the alignment, or a page break would move with it.
//
// Canvas and PDF are read back as (x, baseline or top) per drawn piece, not as
// pixels, so the comparison holds on every host.
@TestOn('vm')
library;

import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:jet_print/src/domain/elements/text_element.dart';
import 'package:jet_print/src/domain/geometry.dart';
import 'package:jet_print/src/domain/page_format.dart';
import 'package:jet_print/src/domain/styles/text_style.dart';
import 'package:jet_print/src/rendering/elements/render_context.dart';
import 'package:jet_print/src/rendering/elements/renderers/text_element_renderer.dart';
import 'package:jet_print/src/rendering/export/pdf_painter.dart';
import 'package:jet_print/src/rendering/frame/frame_builder.dart';
import 'package:jet_print/src/rendering/frame/page_frame.dart';
import 'package:jet_print/src/rendering/paint/canvas_painter.dart';
import 'package:jet_print/src/rendering/paint/report_painter.dart';
import 'package:jet_print/src/rendering/text/font_registry.dart';
import 'package:jet_print/src/rendering/text/metrics_text_measurer.dart';
import 'package:jet_print/src/rendering/text/text_measurer.dart';

import '../export/support/pdf_inspector.dart';

const JetTextStyle _left = JetTextStyle(fontSize: 10);
const JetTextStyle _justify =
    JetTextStyle(fontSize: 10, align: JetTextAlign.justify);
const PageFormat _page =
    PageFormat(width: 300, height: 200, margins: JetEdgeInsets.all(0));

// In the bundled font at 10 pt: 'M' 9.07, 'A' 6.39, a space 2.60.
const double _m = 9.07;
const double _space = 2.60;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final FontRegistry fonts = FontRegistry()..registerDefault();
  final MetricsTextMeasurer measurer = MetricsTextMeasurer(fonts);

  MeasuredText justify(String text, double width) =>
      measurer.measure(text, _justify, maxWidth: width);

  group('word positions', () {
    test('the spaces of a wrapped line widen until the last word ends flush',
        () {
      // 'M M M ' fits in 36; the 4th M does not. Ink: 3*9.07 + 2*2.60 = 32.41.
      final TextLine line = justify('M M M M', 36).lines.first;
      expect(line.text, 'M M M ');
      expect(line.pieces.map((PlacedText w) => w.text), <String>[
        'M',
        ' ',
        'M',
        ' ',
        'M ',
      ]);
      const double gap = _space + (36 - (3 * _m + 2 * _space)) / 2;
      expect(line.pieces[0].x, 0);
      expect(line.pieces[1].x, closeTo(_m, 1e-6));
      expect(line.pieces[1].stretch, closeTo(gap / _space, 1e-6),
          reason: 'the space itself fills the gap');
      expect(line.pieces[2].x, closeTo(_m + gap, 1e-6));
      expect(line.pieces[4].x, closeTo(2 * (_m + gap), 1e-6));
      expect(line.pieces[4].x + _m, closeTo(36, 1e-6));
      expect(line.paintedWidth, closeTo(36, 1e-6));
    });

    test('the last line of every paragraph keeps its natural spacing', () {
      final List<TextLine> lines = justify('M M M M M\nM M M M M', 36).lines;
      expect(lines.map((TextLine l) => l.text),
          <String>['M M M ', 'M M', 'M M M ', 'M M']);
      expect(lines.map((TextLine l) => l.pieces.length), <int>[5, 1, 5, 1]);
      for (final int last in <int>[1, 3]) {
        expect(lines[last].pieces.single, const PlacedText('M M', 0));
        expect(lines[last].paintedWidth, lines[last].width);
      }
    });

    test('a single line is drawn exactly as left-aligned text', () {
      expect(justify('M M', 100).lines,
          measurer.measure('M M', _left, maxWidth: 100).lines);
      expect(measurer.measure('M M M', _justify).lines,
          measurer.measure('M M M', _left).lines,
          reason: 'without a width there is nothing to fill');
    });

    test('a line of one word has no space to widen', () {
      final TextLine line = justify('MMM M', 30).lines.first;
      expect(line.pieces.single.x, 0);
    });

    test('a space that wraps to the next line does not indent it', () {
      // 'M M' is 20.74; the space after it does not fit in 21 and starts the
      // next line, where it hangs to the left of the edge.
      final List<TextLine> lines = justify('M M M M M', 21).lines;
      expect(lines.map((TextLine l) => l.text), <String>['M M', ' M ', 'M M']);
      expect(lines[1].pieces.single.x, closeTo(-_space, 1e-6));
      expect(lines[1].paintedWidth, closeTo(_m, 1e-6));
    });

    test('an indent the author typed stays, and does not widen', () {
      final TextLine line = justify('  M M M M', 42).lines.first;
      expect(line.text, '  M M M ');
      expect(line.pieces.first, const PlacedText('  M', 0));
      expect(line.pieces.last.x + _m, closeTo(42, 1e-6));
      expect(line.pieces[2].x,
          closeTo((line.pieces.last.x + 2 * _space) / 2, 1e-6),
          reason: 'both gaps are equal; the indent keeps its two spaces');
    });

    test('two spaces take twice the extra width of one', () {
      final TextLine line = justify('M  M M M', 40).lines.first;
      final double extra = 40 - (3 * _m + 3 * _space);
      expect(line.pieces[2].x, closeTo(_m + 2 * _space + extra * 2 / 3, 1e-6));
    });

    test('a right-to-left paragraph is left as it was', () {
      // The words of such a line are ordered by the text engine, so placing
      // them one by one from the left would reverse the sentence.
      const String hebrew = 'שלום שלום שלום שלום שלום שלום';
      expect(justify(hebrew, 50).lines,
          measurer.measure(hebrew, _left, maxWidth: 50).lines);
    });

    test('lines, heights and the measured size do not depend on alignment', () {
      const String text = 'Lorem ipsum dolor sit amet, consectetur  adipiscing '
          'elit.\n\n  Sed do eiusmod\ttempor incididunt ut labore.';
      for (double width = 0; width < 200; width += 7) {
        final MeasuredText a = measurer.measure(text, _left, maxWidth: width);
        final MeasuredText b = justify(text, width);
        expect(b.size, a.size);
        expect(b.lines.length, a.lines.length);
        for (int i = 0; i < a.lines.length; i++) {
          expect(b.lines[i].text, a.lines[i].text);
          expect(b.lines[i].width, a.lines[i].width);
          expect(b.lines[i].top, a.lines[i].top);
          expect(b.lines[i].baseline, a.lines[i].baseline);
          expect(b.lines[i].pieces.map((PlacedText w) => w.text).join(),
              a.lines[i].text,
              reason: 'no character is lost: PDF text extracts from these');
        }
      }
    });
  });

  group('painters', () {
    const JetRect bounds = JetRect(x: 20, y: 30, width: 90, height: 80);
    const String text = 'Justified words reach both edges on each line but '
        'the last one.';

    PageFrame frame(JetTextStyle style) {
      final FrameBuilder out = FrameBuilder(_page);
      const TextElementRenderer().emit(
          TextElement(id: 't', bounds: bounds, text: text, style: style),
          RenderContext(measurer: measurer),
          bounds,
          out);
      return out.build();
    }

    test('canvas and PDF draw every word at the position layout chose',
        () async {
      final List<TextLine> lines = justify(text, bounds.width).lines;
      expect(lines.length, greaterThan(2), reason: 'the fixture must wrap');
      final List<(TextLine, PlacedText)> pieces = <(TextLine, PlacedText)>[
        for (final TextLine l in lines)
          for (final PlacedText piece in l.pieces) (l, piece),
      ];
      final List<(TextLine, PlacedText)> words =
          pieces.where(((TextLine, PlacedText) e) => !e.$2.isBlank).toList();
      expect(words.length, text.split(' ').length - _wordsInLastLine(lines) + 1,
          reason: 'one piece per word, and the last line in one piece');

      final _SpyCanvas canvas = _SpyCanvas();
      await paintFrame(frame(_justify), CanvasPainter(canvas, fonts));
      final PdfPainter pdfPainter = PdfPainter(fonts);
      await paintFrame(frame(_justify), pdfPainter);
      final PdfInspector pdf = PdfInspector(await pdfPainter.save());
      final List<Match> tds = RegExp(r'([\d.+-]+)\s+([\d.+-]+)\s+Td\b')
          .allMatches(pdf.contentOf(0))
          .toList();

      expect(canvas.text.length, words.length,
          reason: 'a space leaves no ink on the canvas');
      for (int i = 0; i < words.length; i++) {
        final (TextLine line, PlacedText word) = words[i];
        expect(canvas.text[i].dx, closeTo(bounds.x + word.x, 1e-6));
        expect(canvas.text[i].dy, closeTo(bounds.y + line.top, 1e-6));
      }
      expect(tds.length, pieces.length);
      for (int i = 0; i < pieces.length; i++) {
        final (TextLine line, PlacedText piece) = pieces[i];
        expect(
            double.parse(tds[i].group(1)!), closeTo(bounds.x + piece.x, 0.001));
        expect(double.parse(tds[i].group(2)!),
            closeTo(_page.height - (bounds.y + line.baseline), 0.001));
      }
    });

    test('in the PDF one space fills each gap, and the scale is put back',
        () async {
      // A space drawn at its natural width, with a gap after it, extracts as
      // two spaces in some readers.
      final PdfPainter painter = PdfPainter(fonts);
      await paintFrame(frame(_justify), painter);
      final PdfInspector pdf = PdfInspector(await painter.save());
      expect(pdf.textOnPage(0),
          containsAll(<String>['Justified', ' ', 'reach', 'both']));
      final List<double> scales = RegExp(r'([\d.]+) Tz')
          .allMatches(pdf.contentOf(0))
          .map((Match m) => double.parse(m.group(1)!))
          .toList();
      expect(scales[1], greaterThan(100));
      expect(scales.last, 100, reason: 'later text must not print wide');
    });

    test('left-aligned text sets no scale', () async {
      final PdfPainter painter = PdfPainter(fonts);
      await paintFrame(frame(_left), painter);
      expect(PdfInspector(await painter.save()).contentOf(0),
          isNot(contains('Tz')));
    });

    test('the underline runs from the first word to the last, on both',
        () async {
      final JetTextStyle style = _justify.copyWith(underline: true);
      final List<TextLine> lines = justify(text, bounds.width).lines;
      final _SpyCanvas canvas = _SpyCanvas();
      await paintFrame(frame(style), CanvasPainter(canvas, fonts));
      final PdfPainter painter = PdfPainter(fonts);
      await paintFrame(frame(style), painter);
      final List<Match> strokes =
          RegExp(r'([\d.+-]+)\s+[\d.+-]+\s+m\s+([\d.+-]+)\s+[\d.+-]+\s+l\s+S\b')
              .allMatches(PdfInspector(await painter.save()).contentOf(0))
              .toList();
      expect(canvas.lines.length, lines.length);
      expect(strokes.length, lines.length);
      for (int i = 0; i < lines.length; i++) {
        final double right = bounds.x + lines[i].paintedWidth;
        final (ui.Offset from, ui.Offset to) = canvas.lines[i];
        expect(from.dx, closeTo(bounds.x, 1e-6));
        expect(to.dx, closeTo(right, 1e-6));
        expect(double.parse(strokes[i].group(1)!), closeTo(bounds.x, 0.001));
        expect(double.parse(strokes[i].group(2)!), closeTo(right, 0.001));
      }
      expect(lines.first.paintedWidth, closeTo(bounds.width, 1e-6));
    });
  });
}

int _wordsInLastLine(List<TextLine> lines) =>
    lines.last.text.trim().split(' ').length;

/// Records where text and lines are drawn; ignores everything else.
class _SpyCanvas implements ui.Canvas {
  final List<ui.Offset> text = <ui.Offset>[];
  final List<(ui.Offset, ui.Offset)> lines = <(ui.Offset, ui.Offset)>[];

  @override
  void drawParagraph(ui.Paragraph paragraph, ui.Offset offset) =>
      text.add(offset);

  @override
  void drawLine(ui.Offset p1, ui.Offset p2, ui.Paint paint) =>
      lines.add((p1, p2));

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}
