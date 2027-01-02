// lib/src/rendering/export/pdf_painter.dart
/// The PDF paint backend: a pure-Dart [ReportPainter] over
/// `package:pdf`'s low-level `PdfDocument`/`PdfPage`/`PdfGraphics` API.
///
/// Draws the SAME pre-measured frame primitives the preview paints — text at
/// exact baselines from the same measurer, fonts embedded from the same
/// [FontRegistry] bytes, images placed via the shared [computeImageFit] —
/// so WYSIWYG holds by construction.
///
/// Deterministic by construction: the document ID is fixed (the only
/// always-written nondeterministic output of dart_pdf), no `/Info` dictionary
/// is ever constructed (its `/CreationDate` would read the wall clock), and
/// `verbose` stays false. No clock, randomness, or ambient-locale read exists
/// anywhere in this file.
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:pdf/pdf.dart';
import 'package:vector_math/vector_math_64.dart' show Matrix4;

import '../../domain/geometry.dart';
import '../../domain/page_format.dart';
import '../../domain/styles/color.dart';
import '../../domain/styles/text_style.dart';
import '../frame/page_frame.dart';
import '../frame/primitive.dart';
import '../paint/image_fit.dart';
import '../paint/report_painter.dart';
import '../text/font_registry.dart';
import '../text/text_measurer.dart';
import '../text/underline_metrics.dart';
import 'pdf_cmap_runes.dart';
import 'print_adjustment.dart';

/// Paints [PageFrame]s into one PDF document; call [save] after the last page.
///
/// One instance per export: pages accumulate in paint order, fonts embed once
/// per distinct registry byte source, images embed once per distinct byte
/// buffer. The top-left frame coordinates are mapped to PDF's bottom-left
/// origin PER DRAW CALL (`y' = pageHeight - y`) — never via a global negative
/// CTM, which would mirror glyph outlines.
class PdfPainter implements ReportPainter {
  /// Creates a painter resolving font bytes via [fonts], which moves and scales
  /// the content of every page by [adjustment].
  PdfPainter(FontRegistry fonts,
      {PrintAdjustment adjustment = PrintAdjustment.none})
      : _fonts = fonts,
        _adjustment = adjustment,
        _document = _FixedIdPdfDocument();

  final FontRegistry _fonts;
  final PrintAdjustment _adjustment;
  final PdfDocument _document;

  /// TTF programs already embedded, keyed by the registry's byte instance —
  /// [FontRegistry.bytesFor] returns the same instance for every variant that
  /// resolves to the same entry, so fallback variants share one embed.
  final Map<Uint8List, PdfTtfFont> _embeddedFonts = <Uint8List, PdfTtfFont>{};

  /// Images already embedded, keyed by the primitive's byte instance.
  final Map<Uint8List, PdfImage> _embeddedImages = <Uint8List, PdfImage>{};

  /// Pixels decoded in [prepare], keyed by the primitive's byte instance —
  /// the same rule as [_embeddedImages] above.
  ///
  /// NOT by the primitive: a decode depends only on the bytes (`fit`,
  /// `opacity` and `bounds` are applied at draw time), while `ImagePrimitive`'s
  /// value equality covers all of them and walks the byte list element-wise
  /// (see `ValueEquality`). Keying on the primitive hashed every byte on every
  /// probe AND never hit for a repeated image, so one logo down a band decoded
  /// once per row. `CanvasPainter` was fixed the same way.
  final Map<Uint8List, _DecodedImage> _decoded = <Uint8List, _DecodedImage>{};

  /// Test seam: how many distinct images [prepare] has decoded. One per byte
  /// buffer, not one per primitive.
  ///
  /// Deliberately NOT annotated `@visibleForTesting`: that annotation lives in
  /// `package:meta`, re-exported by `package:flutter/foundation.dart`, and this
  /// seam must stay importable headlessly — `layer_boundaries_test.dart` bans
  /// every `package:flutter/` import under `export/` so PDF generation runs
  /// with no Flutter present. Adding the annotation means adding a dependency
  /// for it; the `debug` prefix carries the same message.
  int get debugDecodedImageCount => _decoded.length;

  PdfGraphics? _graphics;
  double _pageHeight = 0;

  /// The current page's graphics (only valid between begin/endPage).
  PdfGraphics get _g {
    final PdfGraphics? g = _graphics;
    if (g == null) {
      throw StateError('draw call outside beginPage/endPage');
    }
    return g;
  }

  /// Maps a top-left-origin y to PDF's bottom-left origin.
  double _mapY(double y) => _pageHeight - y;

  @override
  Future<void> prepare(PageFrame frame) async {
    for (final FramePrimitive p in frame.primitives) {
      if (p is ImagePrimitive && !_decoded.containsKey(p.bytes)) {
        final _DecodedImage? decoded = _DecodedImage.decode(p.bytes);
        if (decoded != null) _decoded[p.bytes] = decoded;
      }
    }
  }

  @override
  void pushTransform(JetOffset center, double radians) {
    final PdfGraphics g = _g;
    final double cx = center.dx;
    final double cy = _mapY(center.dy); // PDF y-up origin
    g.saveContext();
    // jet rotates clockwise in y-down space; PDF is y-up → negate the angle.
    g.setTransform(Matrix4.identity()
      ..translateByDouble(cx, cy, 0, 1)
      ..rotateZ(-radians)
      ..translateByDouble(-cx, -cy, 0, 1));
  }

  @override
  void popTransform() => _g.restoreContext();

  @override
  void pushClip(JetRect rect) {
    final PdfGraphics g = _g;
    g.saveContext();
    g.drawRect(rect.x, _mapY(rect.y + rect.height), rect.width, rect.height);
    g.clipPath();
  }

  @override
  void popClip() => _g.restoreContext();

  @override
  void beginPage(PageFormat format) {
    final PdfPage page = PdfPage(
      _document,
      pageFormat: PdfPageFormat(format.width, format.height),
    );
    final PdfGraphics g = _graphics = page.getGraphics();
    _pageHeight = format.height;
    final PrintAdjustment a = _adjustment;
    if (a == PrintAdjustment.none) return;
    // One matrix around the page, undone in endPage. PDF's origin is the bottom
    // left, so keeping the top left corner in place lifts a shrunk page.
    g.saveContext();
    g.setTransform(Matrix4.identity()
      ..translateByDouble(a.dx, _pageHeight * (1 - a.scale) - a.dy, 0, 1)
      ..scaleByDouble(a.scale, a.scale, 1, 1));
  }

  @override
  void endPage() {
    if (_adjustment != PrintAdjustment.none) _g.restoreContext();
    _graphics = null;
  }

  @override
  void drawTextRun(TextRunPrimitive p) {
    final PdfGraphics g = _g;
    final Uint8List bytes = _fonts.bytesFor(
      p.fontFamily,
      weight: p.style.weight,
      italic: p.style.italic,
    );
    final PdfTtfFont font = _embeddedFonts.putIfAbsent(
      bytes,
      () => _OneRunePerGlyphTtfFont(
        _document,
        bytes.buffer.asByteData(bytes.offsetInBytes, bytes.lengthInBytes),
      ),
    );
    _withAlpha(g, p.style.color, () {
      g.setFillColor(_pdfColor(p.style.color));
      for (final line in p.lines) {
        if (line.text.isEmpty) continue;
        // CanvasPainter's alignment math: distribute the unused width.
        final double extra = p.bounds.width - line.width;
        final double dx = switch (p.style.align) {
          JetTextAlign.center => p.bounds.x + extra / 2,
          JetTextAlign.right => p.bounds.x + extra,
          // Layout has already spaced the words of a justified line.
          JetTextAlign.left || JetTextAlign.justify => p.bounds.x,
        };
        // line.baseline is measured from the BLOCK top (= top + ascent), so
        // the page-space baseline is bounds.y + line.baseline. Never re-wrap.
        //
        // NOT the same instruction the canvas backend issues: CanvasPainter
        // places the ui.Paragraph's TOP at bounds.y + line.top and lets Skia
        // drop the first baseline by ITS own ascent. The two land on the same
        // glyph baseline only while Skia's ascent for the resolved font equals
        // the engine's, which is `hhea.ascender` scaled by fontSize/unitsPerEm
        // (`ttf/ttf_metrics.dart`). Nothing pins that — Skia may prefer OS/2 —
        // so this is a shared *measurement*, not a shared placement rule. The
        // underline below does share one: both backends stroke from
        // line.baseline via `underlineFor`.
        for (final PlacedText piece in line.pieces) {
          g.drawString(
            font,
            p.style.fontSize,
            piece.text,
            dx + piece.x,
            _mapY(p.bounds.y + line.baseline),
            // The scale outlives the text object, so every piece of such a
            // line sets it; the last one is a word and leaves it at 1.
            scale: line.placedPieces == null ? null : piece.stretch,
          );
        }
        if (p.style.underline) {
          // The same explicit segment CanvasPainter strokes, from the same
          // shared geometry helper.
          final ({double offset, double thickness}) u =
              underlineFor(p.style.fontSize);
          final double y = _mapY(p.bounds.y + line.baseline + u.offset);
          g.setStrokeColor(_pdfColor(p.style.color));
          g.setLineWidth(u.thickness);
          g.drawLine(dx, y, dx + line.paintedWidth, y);
          g.strokePath();
        }
      }
    });
  }

  @override
  void drawImage(ImagePrimitive p) {
    final _DecodedImage? decoded = _decoded[p.bytes];
    if (decoded == null) return; // undecodable bytes: draw nothing, like
    // an unresolved source upstream — never crash the export (B5).
    _withOpacity(_g, p.opacity, () {
      final PdfGraphics g = _g;
      final PdfImage image = _embeddedImages.putIfAbsent(
        p.bytes,
        () => decoded.embed(_document),
      );
      final ImageFit fit = computeImageFit(
        p.fit,
        p.bounds,
        decoded.width.toDouble(),
        decoded.height.toDouble(),
      );
      // drawImageRect semantics: clip to dst, then draw the FULL image scaled
      // so the src window lands exactly on dst.
      final double scaleX = fit.dst.width / fit.src.width;
      final double scaleY = fit.dst.height / fit.src.height;
      final double fullWidth = decoded.width * scaleX;
      final double fullHeight = decoded.height * scaleY;
      final double fullLeft = fit.dst.x - fit.src.x * scaleX;
      final double fullTop = fit.dst.y - fit.src.y * scaleY;
      g.saveContext();
      g.drawRect(
        fit.dst.x,
        _mapY(fit.dst.y + fit.dst.height),
        fit.dst.width,
        fit.dst.height,
      );
      g.clipPath();
      g.drawImage(
        image,
        fullLeft,
        _mapY(fullTop + fullHeight),
        fullWidth,
        fullHeight,
      );
      g.restoreContext();
    });
  }

  @override
  void drawLine(LinePrimitive p) {
    final PdfGraphics g = _g;
    _withAlpha(g, p.color, () {
      g.setStrokeColor(_pdfColor(p.color));
      g.setLineWidth(p.strokeWidth);
      _withDash(g, p.dashPattern, () {
        g.drawLine(
          p.start.dx,
          _mapY(p.start.dy),
          p.end.dx,
          _mapY(p.end.dy),
        );
        g.strokePath();
      });
    });
  }

  @override
  void drawRect(RectPrimitive p) {
    final PdfGraphics g = _g;
    final double left = p.bounds.x;
    final double bottom = _mapY(p.bounds.y + p.bounds.height);
    // Fill first, then stroke on top — CanvasPainter's order.
    final JetColor? fill = p.fill;
    if (fill != null) {
      _withAlpha(g, fill, () {
        g.setFillColor(_pdfColor(fill));
        g.drawRect(left, bottom, p.bounds.width, p.bounds.height);
        g.fillPath();
      });
    }
    final JetColor? stroke = p.stroke;
    if (stroke != null) {
      _withAlpha(g, stroke, () {
        g.setStrokeColor(_pdfColor(stroke));
        g.setLineWidth(p.strokeWidth);
        g.drawRect(left, bottom, p.bounds.width, p.bounds.height);
        g.strokePath();
      });
    }
  }

  @override
  void drawPath(PathPrimitive p) {
    final PdfGraphics g = _g;
    void replay() {
      for (final PathCommand c in p.commands) {
        switch (c) {
          case MoveTo():
            g.moveTo(c.to.dx, _mapY(c.to.dy));
          case LineTo():
            g.lineTo(c.to.dx, _mapY(c.to.dy));
          case ArcTo():
            _arc(g, c);
          case ClosePath():
            g.closePath();
        }
      }
    }

    // A PDF paint operator consumes the current path, so the path is replayed
    // per pass — keeping CanvasPainter's fill-first-then-stroke order.
    final JetColor? fill = p.fill;
    if (fill != null) {
      _withAlpha(g, fill, () {
        g.setFillColor(_pdfColor(fill));
        replay();
        g.fillPath();
      });
    }
    final JetColor? stroke = p.stroke;
    if (stroke != null) {
      _withAlpha(g, stroke, () {
        g.setStrokeColor(_pdfColor(stroke));
        g.setLineWidth(p.strokeWidth);
        _withDash(g, p.dashPattern, () {
          // Graphics state, like the dash: scoped, and not touched at all for
          // a path that does not ask for it.
          if (p.roundJoin) {
            g.saveContext();
            g.setLineJoin(PdfLineJoin.round);
          }
          replay();
          g.strokePath();
          if (p.roundJoin) g.restoreContext();
        });
      });
    }
  }

  /// Runs [draw] with [pattern] installed as the dash array. Scoped by its own
  /// save/restore because the dash is graphics state: an opaque stroke gets no
  /// [_withAlpha] scope, and an unscoped dash would leak into every later
  /// primitive.
  static void _withDash(
      PdfGraphics g, List<double>? pattern, void Function() draw) {
    if (pattern == null || pattern.isEmpty) {
      draw();
      return;
    }
    g.saveContext();
    g.setLineDashPattern(pattern, 0);
    draw();
    g.restoreContext();
  }

  /// Replays [a] as cubic Béziers of at most a quarter turn each, after a line
  /// to the arc's start (Flutter's `arcTo` joins the same way).
  void _arc(PdfGraphics g, ArcTo a) {
    final int n = (a.sweepAngle.abs() / (math.pi / 2)).ceil().clamp(1, 1000);
    final double step = a.sweepAngle / n;
    final double k = 4 / 3 * math.tan(step / 4);
    double theta = a.startAngle;
    double px(double t) => a.center.dx + a.radius * math.cos(t);
    double py(double t) => a.center.dy + a.radius * math.sin(t);
    g.lineTo(px(theta), _mapY(py(theta)));
    for (int i = 0; i < n; i++) {
      final double t0 = theta;
      final double t1 = theta + step;
      g.curveTo(
        px(t0) - k * a.radius * math.sin(t0),
        _mapY(py(t0) + k * a.radius * math.cos(t0)),
        px(t1) + k * a.radius * math.sin(t1),
        _mapY(py(t1) - k * a.radius * math.cos(t1)),
        px(t1),
        _mapY(py(t1)),
      );
      theta = t1;
    }
  }

  /// Serializes the accumulated document. Call once, after the last page.
  Future<Uint8List> save() => _document.save();

  /// No-op: nothing native to release. This backend decodes to plain Dart
  /// pixel buffers (`_DecodedImage`) and hands its fonts and images to the PDF
  /// document, which owns them until [save] — the bytes leave through there.
  ///
  /// Stated positively rather than left blank because [ReportPainter.dispose]
  /// is abstract on purpose: a concrete default is not inherited under
  /// `implements`, so a backend that forgot to release something would compile
  /// either way. Every backend answers the question; this one's answer is that
  /// it holds nothing.
  @override
  void dispose() {}

  static PdfColor _pdfColor(JetColor color) => PdfColor.fromInt(color.argb);

  /// Runs [draw] inside a graphics-state scope that applies [opacity] as the
  /// constant `/ca` (non-stroking) alpha. When [opacity] is already 1.0 the
  /// save/restore is skipped entirely — matching CanvasPainter's fast path.
  static void _withOpacity(
      PdfGraphics g, double opacity, void Function() draw) {
    if (opacity >= 1.0) {
      draw();
      return;
    }
    g.saveContext();
    g.setGraphicState(PdfGraphicState(opacity: opacity));
    draw();
    g.restoreContext();
  }

  /// Runs [draw] with the color's alpha installed as an ExtGState when it is
  /// not fully opaque (PDF color operators carry no alpha). The state is
  /// scoped with save/restore so it cannot leak into later primitives —
  /// matching CanvasPainter's per-Paint alpha.
  static void _withAlpha(PdfGraphics g, JetColor color, void Function() draw) {
    final int alpha = (color.argb >> 24) & 0xff;
    if (alpha == 0xff) {
      draw();
      return;
    }
    g.saveContext();
    g.setGraphicState(PdfGraphicState(opacity: alpha / 0xff));
    draw();
    g.restoreContext();
  }
}

/// Pixels decoded once in [PdfPainter.prepare], embeddable on first draw.
class _DecodedImage {
  _DecodedImage._(this.width, this.height, this._embed);

  /// Source width, in pixels.
  final int width;

  /// Source height, in pixels.
  final int height;

  final PdfImage Function(PdfDocument document) _embed;

  /// Embeds the image into [document] (JPEG passthrough; everything else as
  /// raw RGBA with the alpha channel as an `/SMask`).
  PdfImage embed(PdfDocument document) => _embed(document);

  /// Decodes [bytes]; returns null when undecodable (drawn as nothing).
  static _DecodedImage? decode(Uint8List bytes) {
    // JPEG passthrough: no re-encode, no lossy-on-lossy.
    if (bytes.length > 2 && bytes[0] == 0xff && bytes[1] == 0xd8) {
      final img.Image? info = img.decodeJpg(bytes);
      if (info == null) return null;
      return _DecodedImage._(
        info.width,
        info.height,
        (PdfDocument document) => PdfImage.jpeg(document, image: bytes),
      );
    }
    final img.Image? decoded = img.decodeImage(bytes);
    if (decoded == null) return null;
    final img.Image rgba = decoded.convert(numChannels: 4);
    final Uint8List pixels = rgba.getBytes(order: img.ChannelOrder.rgba);
    return _DecodedImage._(
      decoded.width,
      decoded.height,
      (PdfDocument document) => PdfImage(
        document,
        image: pixels,
        width: decoded.width,
        height: decoded.height,
      ),
    );
  }
}

/// A [PdfDocument] whose `/ID` is a constant: the ID is otherwise derived
/// from the wall clock + a secure random source, is ALWAYS written, and has
/// no constructor parameter — the virtual getter is the sanctioned override
/// point. Everything else inherits dart_pdf defaults
/// (`verbose: false`, deflate compression).
class _FixedIdPdfDocument extends PdfDocument {
  _FixedIdPdfDocument();

  static final Uint8List _fixedId = Uint8List(32);

  @override
  Uint8List get documentID => _fixedId;
}

/// A [PdfTtfFont] that never lets two runes share a glyph in its CMap, and
/// gives a rune the font has no glyph for the advance the engine measured.
///
/// dart_pdf's subsetter (`TtfWriter.withChars`, pdf 3.12.0) lays out one
/// subset glyph per CMap entry — `/CIDToGIDMap` is `/Identity` — and assumes
/// no two entries resolve to the same glyph. A second claimant is handed
/// whichever glyph is still unplaced: another rune's outline, so every later
/// rune draws its neighbour's, or `Bad state: No element` when none is left.
/// CID 0 is always U+0000, which resolves to glyph 0 (.notdef), and so does
/// every rune the font cannot draw; a text that ends in such a rune therefore
/// crashed the export, and one that merely contains it exported garbled.
///
/// [putText] rewrites each rune to the one rune its glyph's CMap entry
/// carries ([cmapRuneByGlyph]), so an unmapped rune is emitted as CID 0 and
/// draws .notdef — the glyph the engine measured it as. Outlines are
/// unchanged; only text extraction differs, since one CID carries one
/// ToUnicode entry: an unmapped rune extracts as U+0000, and runes that share
/// a glyph extract as the lowest code point among them.
class _OneRunePerGlyphTtfFont extends PdfTtfFont {
  _OneRunePerGlyphTtfFont(super.pdfDocument, super.bytes) {
    // CID 0 is U+0000 and the subset puts its glyph at GID 0, which OpenType
    // reserves for .notdef — so U+0000 must resolve to .notdef, as every
    // unmapped rune does, even in a font that maps it to a glyph of its own
    // (classically `.null`). That font's U+0000 then draws .notdef rather
    // than the glyph the measurer advanced it by; no report text holds one.
    font.charToGlyphIndexMap.remove(0);
  }

  /// Glyph index -> the rune emitted for every rune that resolves to it.
  late final Map<int, int> _runeForGlyph =
      cmapRuneByGlyph(font.charToGlyphIndexMap);

  int _cmapRune(int rune) {
    // As MetricsTextMeasurer does: a tab is laid out as a space.
    final int r = rune == 0x09 ? 0x20 : rune;
    return _runeForGlyph[font.charToGlyphIndexMap[r] ?? 0]!;
  }

  // `stream` is dart_pdf's PdfStream, which `package:pdf/pdf.dart` does not
  // export; its type is inherited from the overridden member.
  @override
  void putText(stream, String text) {
    super.putText(
      stream,
      font.unicode ? String.fromCharCodes(text.runes.map(_cmapRune)) : text,
    );
  }

  /// dart_pdf gives an unmapped rune a zero advance; the engine's measurer
  /// (`MetricsTextMeasurer`) gives it glyph 0's. Without this the .notdef
  /// would overprint the next glyph and pull the rest of the line left of
  /// where it was laid out.
  @override
  PdfFontMetrics glyphMetrics(int charCode) =>
      font.charToGlyphIndexMap.containsKey(charCode)
          ? super.glyphMetrics(charCode)
          : font.glyphInfoMap[0] ?? PdfFontMetrics.zero;
}
