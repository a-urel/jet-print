/// The text-measurement seam: a headless interface that turns text +
/// style into laid-out **lines**. Backends draw each line as one native run
/// without re-wrapping, so line breaks are identical across backends.
library;

import '../../domain/geometry.dart';
import '../../domain/styles/text_style.dart';

/// VM-consistent double stringification for toString() methods.
///
/// On web (JS), `double.toString()` omits the trailing `.0` for integer-valued
/// doubles. This reproduces the VM output on both platforms.
String _d(double v) {
  if (v.isFinite && v == v.truncateToDouble() && v.abs() < 1e21) {
    return '${v.toStringAsFixed(0)}.0';
  }
  return v.toString();
}

/// Measures text into laid-out lines. Pure Dart — no `dart:ui`.
abstract class TextMeasurer {
  /// Lays out [text] in [style], wrapping at [maxWidth] when non-null.
  MeasuredText measure(String text, JetTextStyle style, {double? maxWidth});
}

/// The result of [TextMeasurer.measure]: laid-out [lines] and the wrapped block
/// [size]. [firstAscent] is the baseline offset of the first line. [fontFamily]
/// is the registry-resolved base family the measurer actually measured with —
/// the painter renders the same family, so measurement and rendering cannot pick
/// different families (006 amendment for 007a).
class MeasuredText {
  /// Creates a measured-text result.
  const MeasuredText({
    required this.lines,
    required this.size,
    required this.firstAscent,
    required this.fontFamily,
  });

  /// The laid-out lines, top to bottom.
  final List<TextLine> lines;

  /// The wrapped block size (max line width × total height), in points.
  final JetSize size;

  /// Baseline offset of the first line from the block top, in points.
  final double firstAscent;

  /// The registry-resolved base font family used for measurement.
  final String fontFamily;
}

/// One laid-out line: literal [text] (whitespace preserved) plus geometry.
class TextLine {
  /// Creates a laid-out line.
  const TextLine({
    required this.text,
    required this.width,
    required this.top,
    required this.baseline,
    required this.height,
    this.placedPieces,
    double? paintedWidth,
  }) : paintedWidth = paintedWidth ?? width;

  /// The line's literal characters (no whitespace collapse or trim).
  final String text;

  /// Measured advance width, in points.
  final double width;

  /// Line-box top offset from the block top, in points (paragraph-origin
  /// backends, e.g. Canvas, draw here).
  final double top;

  /// Baseline offset from the block top = [top] + lineAscent, in points
  /// (baseline-origin backends, e.g. PDF, draw here).
  final double baseline;

  /// Line-box height, in points.
  final double height;

  /// Where layout put the pieces of a justified line, or null for a line that
  /// is drawn in one piece. Painters read [pieces].
  final List<PlacedText>? placedPieces;

  /// The width the line's ink covers once drawn, and so the length of its
  /// underline. Equals [width] except in justified text, where a full line
  /// covers the whole wrap width.
  final double paintedWidth;

  /// What a painter draws, and where: the one piece of an ordinary line, or
  /// the words of a justified one and the spaces between them. Joined, the
  /// pieces are [text].
  List<PlacedText> get pieces =>
      placedPieces ?? <PlacedText>[PlacedText(text, 0)];

  @override
  bool operator ==(Object other) =>
      other is TextLine &&
      other.text == text &&
      other.width == width &&
      other.top == top &&
      other.baseline == baseline &&
      other.height == height &&
      other.paintedWidth == paintedWidth &&
      _samePieces(other.pieces, pieces);

  @override
  int get hashCode => Object.hash(
      text, width, top, baseline, height, paintedWidth, Object.hashAll(pieces));

  static bool _samePieces(List<PlacedText> a, List<PlacedText> b) {
    if (a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @override
  String toString() =>
      'TextLine("$text", w: ${_d(width)}, top: ${_d(top)}, base: ${_d(baseline)})';
}

/// A piece of a [TextLine] and where it starts.
///
/// Layout decides [x] and [stretch] once, so no painter spaces words by itself
/// and the canvas and the PDF cannot disagree about a justified line.
class PlacedText {
  /// Places [text] at [x].
  const PlacedText(this.text, this.x, {this.stretch = 1});

  /// The characters to draw.
  final String text;

  /// Start of the piece relative to the start of its line, in points. Negative
  /// for a line that begins with the space it was wrapped at: that space hangs
  /// outside the edge.
  final double x;

  /// How many times its natural width the piece takes up: 1 for a word, more
  /// for a widened space. A space leaves no ink, so the canvas ignores this;
  /// the PDF applies it, because a program that reads the text of a PDF takes
  /// an unexplained gap after a space for a second space.
  final double stretch;

  /// Whether the piece leaves no ink.
  bool get isBlank => text.trim().isEmpty;

  @override
  bool operator ==(Object other) =>
      other is PlacedText &&
      other.text == text &&
      other.x == x &&
      other.stretch == stretch;

  @override
  int get hashCode => Object.hash(text, x, stretch);

  @override
  String toString() => 'PlacedText("$text", ${_d(x)}'
      '${stretch == 1 ? '' : ', stretch: ${_d(stretch)}'})';
}
