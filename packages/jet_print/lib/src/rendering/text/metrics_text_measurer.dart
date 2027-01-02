// lib/src/rendering/text/metrics_text_measurer.dart
/// Default [TextMeasurer]: measures glyph advances via [FontMetrics],
/// greedily word-wraps while preserving literal whitespace, and lays out lines.
library;

import '../../domain/geometry.dart';
import '../../domain/styles/text_style.dart';
import 'font_metrics.dart';
import 'font_registry.dart';
import 'text_measurer.dart';

/// The placed pieces of a justified line and the width they cover.
typedef _Justified = ({List<PlacedText> pieces, double width});

/// Any character of a right-to-left script. The text engine orders the words of
/// such a line, so placing them from the left would reverse the sentence.
final RegExp _rightToLeft = RegExp(
    r'[\u0590-\u08FF\uFB1D-\uFDFF\uFE70-\uFEFC'
    r'\u{10800}-\u{10FFF}\u{1E800}-\u{1EFFF}]',
    unicode: true);

/// Measures text using registered font metrics. Deterministic, headless.
class MetricsTextMeasurer implements TextMeasurer {
  /// Creates a measurer backed by [registry].
  MetricsTextMeasurer(this._registry);

  final FontRegistry _registry;

  @override
  MeasuredText measure(String text, JetTextStyle style, {double? maxWidth}) {
    final FontMetrics m = _registry.metricsFor(style.fontFamily,
        weight: style.weight, italic: style.italic);
    final double scale = style.fontSize / m.unitsPerEm;
    final double lineAscent = m.ascent * scale;
    final double lineHeight = (m.ascent - m.descent + m.lineGap) * scale;

    double advanceOf(String s) {
      var w = 0.0;
      for (final int rune in s.runes) {
        final int cp = rune == 0x09 ? 0x20 : rune; // tab -> space
        w += m.advanceForGlyph(m.glyphForCodepoint(cp)) * scale;
      }
      return w;
    }

    final List<TextLine> lines = <TextLine>[];
    void emit(String content, [_Justified? justified]) {
      final int i = lines.length;
      lines.add(TextLine(
        text: content,
        width: advanceOf(content),
        top: i * lineHeight,
        baseline: i * lineHeight + lineAscent,
        height: lineHeight,
        placedPieces: justified?.pieces,
        paintedWidth: justified?.width,
      ));
    }

    for (final String segment in text.split('\n')) {
      if (maxWidth == null) {
        emit(segment);
      } else {
        final List<String> pieces = _wrap(segment, maxWidth, advanceOf);
        final bool justify = style.align == JetTextAlign.justify &&
            pieces.length > 1 &&
            !_rightToLeft.hasMatch(segment);
        for (int p = 0; p < pieces.length; p++) {
          emit(
              pieces[p],
              justify
                  ? _justify(pieces[p], maxWidth, advanceOf,
                      first: p == 0, last: p == pieces.length - 1)
                  : null);
        }
      }
    }

    var maxW = 0.0;
    for (final TextLine l in lines) {
      if (l.width > maxW) maxW = l.width;
    }
    return MeasuredText(
      lines: lines,
      size: JetSize(maxW, lines.length * lineHeight),
      firstAscent: lineAscent,
      fontFamily: _registry.resolveFamily(style.fontFamily,
          weight: style.weight, italic: style.italic),
    );
  }

  /// Greedy wrap. Tokenizes into alternating non-space/space runs (preserving
  /// every character) and packs tokens until the next would exceed [maxWidth].
  static List<String> _wrap(
      String segment, double maxWidth, double Function(String) advanceOf) {
    if (maxWidth <= 0) return <String>[segment]; // wrapping is meaningless
    final List<String> tokens = _tokenize(segment);
    if (tokens.isEmpty) return <String>[''];
    final List<String> out = <String>[];
    var line = '';
    for (final String token in tokens) {
      if (line.isNotEmpty && advanceOf(line + token) > maxWidth) {
        out.add(line);
        line = token;
      } else {
        line += token;
      }
    }
    out.add(line);
    return out;
  }

  /// Places the words of one wrapped line so that the last one ends at
  /// [maxWidth], or null when the line holds no word.
  ///
  /// The extra width goes to the spaces between words, the same amount to each
  /// space character. The [last] line of a paragraph, and a line without such a
  /// space, keep their natural spacing. Spaces at the start of the [first] line
  /// are the author's indent and stay as they are; on a later line they are
  /// where the text was wrapped, and hang outside the edge.
  ///
  /// Only positions are decided here. The line breaks are those of left-aligned
  /// text, so alignment never changes a height or a page break.
  static _Justified? _justify(
      String line, double maxWidth, double Function(String) advanceOf,
      {required bool first, required bool last}) {
    final List<String> tokens = _tokenize(line);
    final String trail =
        tokens.isNotEmpty && _isSpace(tokens.last) ? tokens.removeLast() : '';
    if (tokens.isEmpty) return null;

    final String lead = _isSpace(tokens.first) ? tokens.removeAt(0) : '';
    final double start = first ? 0.0 : 0.0 - advanceOf(lead);
    final double natural = start + advanceOf(lead) + advanceOf(tokens.join());
    var gaps = 0;
    for (final String token in tokens) {
      if (_isSpace(token)) gaps += token.length;
    }
    if (last || gaps == 0 || natural >= maxWidth) {
      return (pieces: <PlacedText>[PlacedText(line, start)], width: natural);
    }

    final double widening = (maxWidth - natural) / gaps;
    final List<PlacedText> pieces = <PlacedText>[];
    var x = start;
    for (int i = 0; i < tokens.length; i++) {
      final String token = tokens[i];
      final double advance = advanceOf(token);
      if (_isSpace(token)) {
        final double gap = advance + widening * token.length;
        pieces.add(
            PlacedText(token, x, stretch: advance > 0 ? gap / advance : 1));
        x += gap;
      } else {
        // The first word carries the spaces before it and the last one those
        // after it: neither takes part in the widening.
        final String piece = '${i == 0 ? lead : ''}$token'
            '${i == tokens.length - 1 ? trail : ''}';
        pieces.add(PlacedText(piece, x));
        x += i == 0 ? advanceOf(lead + token) : advance;
      }
    }
    return (pieces: pieces, width: maxWidth);
  }

  static bool _isSpace(String token) =>
      token.codeUnitAt(0) == 0x20 || token.codeUnitAt(0) == 0x09;

  static List<String> _tokenize(String s) {
    final List<String> tokens = <String>[];
    final StringBuffer buf = StringBuffer();
    bool? space;
    for (final int rune in s.runes) {
      final bool isSpace = rune == 0x20 || rune == 0x09;
      if (space != null && isSpace != space) {
        tokens.add(buf.toString());
        buf.clear();
      }
      buf.writeCharCode(rune);
      space = isSpace;
    }
    if (buf.isNotEmpty) tokens.add(buf.toString());
    return tokens;
  }
}
