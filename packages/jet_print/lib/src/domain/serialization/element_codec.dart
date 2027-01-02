/// The element serialization seam: one codec per element `typeKey`.
///
/// Open/closed *within the package* — see `built_in_element_codecs.dart` for
/// why a host cannot reach the registries this feeds.
library;

import '../report_element.dart';
import '../unknown_element.dart';
import 'report_format_exception.dart';

/// Serializes a single element type [E] to/from JSON. Register one per element
/// type so a new type persists with no edits to the codec/dispatch core.
///
/// `toJson` takes a `covariant ReportElement` (not `E`) so that
/// `ElementCodec<E>` stays a subtype of `ElementCodec<ReportElement>` and can be
/// held in [ElementCodecRegistry]; the registry only calls it after matching the
/// element's `typeKey`, so the cast is always sound.
abstract class ElementCodec<E extends ReportElement> {
  /// Const base constructor.
  const ElementCodec();

  /// Builds an [E] from its field map (the same map [toJson] produced, plus the
  /// `type` key, which implementations may ignore).
  E fromJson(Map<String, Object?> json);

  /// Returns the element's fields as a JSON-safe map **without** the `type`
  /// key — the registry adds `type` from [ReportElement.typeKey].
  Map<String, Object?> toJson(covariant ReportElement element);
}

/// Maps element `type` keys to their [ElementCodec]s and performs dispatch.
class ElementCodecRegistry {
  final Map<String, ElementCodec<ReportElement>> _codecs =
      <String, ElementCodec<ReportElement>>{};

  /// Registers [codec] for elements whose `typeKey` equals [typeKey].
  void register(String typeKey, ElementCodec<ReportElement> codec) {
    _codecs[typeKey] = codec;
  }

  /// The `type` keys currently registered, in registration order.
  ///
  /// Introspection only — dispatch goes through [encode]/[decode]. It exists so
  /// the library's built-in registration lists can be pinned against each other
  /// (see `test/architecture/built_in_element_registration_test.dart`).
  Iterable<String> get typeKeys => _codecs.keys;

  /// Encodes [element] to a JSON-safe map. [UnknownElement]s are emitted from
  /// their preserved raw JSON; all others are `{'type': typeKey, ...fields}`.
  Map<String, Object?> encode(ReportElement element) {
    if (element is UnknownElement) {
      return _deepCopyJsonMap(element.rawJson);
    }
    final ElementCodec<ReportElement>? codec = _codecs[element.typeKey];
    if (codec == null) {
      throw StateError(
        'No ElementCodec registered for type "${element.typeKey}".',
      );
    }
    return <String, Object?>{'type': element.typeKey, ...codec.toJson(element)};
  }

  /// Decodes a JSON [json] map into a [ReportElement]. Unknown `type`s decode to
  /// a lossless [UnknownElement]; a missing/non-string `type` is a hard error.
  ReportElement decode(Map<String, Object?> json) {
    final Object? typeKey = json['type'];
    if (typeKey is! String) {
      throw const MalformedReportException(
          'Element JSON missing string "type".');
    }
    final ElementCodec<ReportElement>? codec = _codecs[typeKey];
    if (codec == null) {
      return UnknownElement(
        typeKey: typeKey,
        rawJson: _deepCopyJsonMap(json),
      );
    }
    try {
      return codec.fromJson(json);
    } on ReportFormatException {
      rethrow;
    } catch (error) {
      throw MalformedReportException(
        'Malformed "$typeKey" element: $error',
      );
    }
  }
}

/// Recursively copies a JSON-safe value so stored maps are immune to later
/// mutation of the source — preserving [UnknownElement]'s byte-for-byte
/// round-trip guarantee even if the caller mutates the original decoded map.
Object? _deepCopyJson(Object? value) {
  if (value is Map) {
    return <String, Object?>{
      for (final MapEntry<Object?, Object?> entry in value.entries)
        entry.key! as String: _deepCopyJson(entry.value),
    };
  }
  if (value is List) {
    return <Object?>[for (final Object? item in value) _deepCopyJson(item)];
  }
  return value;
}

Map<String, Object?> _deepCopyJsonMap(Map<String, Object?> json) =>
    _deepCopyJson(json)! as Map<String, Object?>;
