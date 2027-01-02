// packages/jet_print/lib/src/domain/watermark.dart
/// A report-level watermark: faint text OR image drawn behind every page,
/// rotated by [angleDegrees] and dimmed by [opacity]. Pure domain (no
/// rendering/`dart:ui`). Set one of [expression], [text] and [imageBytes]; with
/// more than one, the first in that order is drawn.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'copy_support.dart';
import 'elements/image_source.dart';
import 'serialization/report_format_exception.dart';
import 'styles/text_style.dart';
import 'value_equality.dart';

/// An immutable watermark description carried by `PageFurniture.watermark`.
class Watermark with ValueEquality {
  /// Creates a watermark. [opacity] is clamped to 0..1. Use [text] for a text
  /// watermark, [expression] for a text chosen at each render, or [imageBytes]
  /// for an image watermark.
  const Watermark({
    this.text,
    this.expression,
    this.textStyle = JetTextStyle.fallback,
    this.imageBytes,
    this.imageFit = JetBoxFit.contain,
    double opacity = 0.15,
    this.angleDegrees = -45,
  }) : opacity = opacity < 0
            ? 0
            : opacity > 1
                ? 1
                : opacity;

  /// Reads a [Watermark] from its [toJson] map.
  factory Watermark.fromJson(Map<String, Object?> json) => Watermark(
        text: json['text'] as String?,
        expression: json['expression'] as String?,
        textStyle: json['textStyle'] == null
            ? JetTextStyle.fallback
            : JetTextStyle.fromJson(
                (json['textStyle']! as Map).cast<String, Object?>()),
        imageBytes: json['imageBytes'] == null
            ? null
            : base64Decode(json['imageBytes']! as String),
        imageFit: json['imageFit'] == null
            ? JetBoxFit.contain
            : _parseFit(json['imageFit']! as String),
        opacity: json['opacity'] == null
            ? 0.15
            : (json['opacity']! as num).toDouble(),
        angleDegrees: json['angleDegrees'] == null
            ? -45.0
            : (json['angleDegrees']! as num).toDouble(),
      );

  static JetBoxFit _parseFit(String name) {
    try {
      return JetBoxFit.values.byName(name);
    } on ArgumentError {
      throw MalformedReportException('Invalid watermark imageFit "$name".');
    }
  }

  /// The watermark caption, drawn exactly as written: `$P{status}` here is
  /// those characters, not a parameter. Null for a computed or an image
  /// watermark.
  final String? text;

  /// The caption as an expression over the report's parameters, or null:
  /// `$P{status}` prints "CANCELLED" when the host renders with
  /// `RenderOptions(parameters: {'status': 'CANCELLED'})`.
  ///
  /// It is evaluated once per render, so every page has the same mark. It can
  /// call the built-in functions and the host's own, but it cannot read a field
  /// or a variable, since a page has no data row. An empty result draws no
  /// watermark at all. An expression that fails draws `!ERR`, with a
  /// diagnostic.
  ///
  /// A report that uses it is saved at schema version 4, which `1.x` refuses
  /// to open.
  final String? expression;

  /// Appearance of [text] or of the result of [expression]. For text watermarks
  /// the renderer folds [opacity] into the text color's alpha once — it is NOT
  /// applied a second time at the primitive level.
  final JetTextStyle textStyle;

  /// Encoded image bytes (PNG/JPEG), or null for a text watermark.
  final Uint8List? imageBytes;

  /// How the image fills its centered box.
  final JetBoxFit imageFit;

  /// 0..1; the watermark's overall opacity. 0 draws nothing. For text
  /// watermarks this is folded into the text color's alpha (applied once, not
  /// again at primitive level).
  final double opacity;

  /// Rotation in degrees, about the page center. Default -45 (bottom-left to
  /// top-right).
  final double angleDegrees;

  /// A copy with the given fields replaced. Cannot clear [text]/[imageBytes]
  /// back to null (construct a new [Watermark] for that); [expression] can be,
  /// with `expression: () => null`.
  Watermark copyWith({
    String? text,
    String? Function()? expression,
    JetTextStyle? textStyle,
    Uint8List? imageBytes,
    JetBoxFit? imageFit,
    double? opacity,
    double? angleDegrees,
  }) =>
      Watermark(
        text: text ?? this.text,
        expression: pick(expression, this.expression),
        textStyle: textStyle ?? this.textStyle,
        imageBytes: imageBytes ?? this.imageBytes,
        imageFit: imageFit ?? this.imageFit,
        opacity: opacity ?? this.opacity,
        angleDegrees: angleDegrees ?? this.angleDegrees,
      );

  /// Serializes to a JSON-safe map (image bytes base64; omit-when-null).
  Map<String, Object?> toJson() => <String, Object?>{
        if (text != null) 'text': text,
        if (expression != null) 'expression': expression,
        'textStyle': textStyle.toJson(),
        if (imageBytes != null) 'imageBytes': base64Encode(imageBytes!),
        'imageFit': imageFit.name,
        'opacity': opacity,
        'angleDegrees': angleDegrees,
      };

  @override
  List<Object?> get props => <Object?>[
        text,
        expression,
        textStyle,
        imageFit,
        opacity,
        angleDegrees,
        imageBytes,
      ];

  @override
  String toString() {
    final String content = expression != null
        ? 'expression "$expression"'
        : text != null
            ? 'text "$text"'
            : 'image';
    return 'Watermark($content, opacity: $opacity, angle: $angleDegrees)';
  }
}
