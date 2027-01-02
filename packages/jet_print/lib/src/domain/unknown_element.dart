/// Preserves an element whose type is not registered in this build.
library;

import 'bool_property.dart';
import 'geometry.dart';
import 'report_element.dart';

/// A [ReportElement] standing in for a type-key this build does not recognize.
///
/// It keeps the element's original JSON verbatim ([rawJson]) so the template
/// round-trips **losslessly** — a report authored in a newer
/// build, or by a plugin, is never silently dropped when opened here. It exposes
/// best-effort [id]/[bounds] (if present in the JSON) so it can still render a
/// visible placeholder.
class UnknownElement extends ReportElement {
  /// Wraps [rawJson] for the unrecognized [typeKey].
  UnknownElement({required this.typeKey, required this.rawJson})
      : super(
          id: rawJson['id'] is String ? rawJson['id']! as String : '',
          bounds: _readBounds(rawJson['bounds']),
          name: rawJson['name'] is String ? rawJson['name']! as String : null,
          printable: rawJson['printable'] != false,
        );

  @override
  final String typeKey;

  /// The element's original JSON, preserved byte-for-byte for round-tripping.
  final Map<String, Object?> rawJson;

  static JetRect _readBounds(Object? bounds) => bounds is Map
      ? JetRect.fromJson(bounds.cast<String, Object?>())
      : JetRect.zero;

  /// A no-op: an unknown element's preserved JSON is never rewritten, so it
  /// round-trips byte-for-byte. Moving/resizing an
  /// unrecognized element is intentionally inert rather than lossy.
  @override
  UnknownElement withBounds(JetRect bounds) => this;

  /// A no-op: an unknown element's preserved JSON is never rewritten, so it
  /// round-trips byte-for-byte. Renaming an unrecognized
  /// element is intentionally inert rather than lossy.
  @override
  UnknownElement withName(String? name) => this;

  /// A no-op: an unknown element's preserved JSON is never rewritten, so it
  /// round-trips byte-for-byte. Setting visibility on an
  /// unrecognized element is intentionally inert rather than lossy.
  @override
  UnknownElement withVisible(BoolProperty visible) => this;

  /// A no-op, for the same reason as [withVisible].
  @override
  UnknownElement withPrintable(bool printable) => this;

  @override
  String toString() => 'UnknownElement($typeKey)';
}
