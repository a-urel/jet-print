/// The public, versioned file-format facade for [ReportTemplate].
library;

import 'dart:convert';

import '../report_definition.dart';
import 'built_in_element_codecs.dart';
import 'element_codec.dart';
import 'migration.dart';
import 'migrations/v1_to_v2.dart';
import 'report_definition_codec.dart' as defcodec;
import 'report_format_exception.dart';

/// Encodes and decodes a [ReportDefinition] to/from the library's versioned
/// JSON file format, with the built-in element codecs and
/// schema migrations **pre-wired** — a consumer never assembles a codec
/// registry.
///
/// This is the save/open contract a host owns: the library itself
/// performs no filesystem I/O. Encode a definition to text with
/// [encodeDefinitionJson], write it however the host prefers; read text back
/// and [decodeDefinitionJson] it.
///
/// The round-trip is lossless (`decodeDefinition(encodeDefinition(d))`
/// re-encodes identically), including element types this build does not
/// recognize (preserved as [UnknownElement]) and the full
/// parameter/variable/group payload — there is no attribute loss and no
/// reordering. A legacy v1 (flat-band) document is walked forward by
/// the 1→2 migration on [decodeDefinition].
abstract final class JetReportFormat {
  /// The newest report schema version this build reads and writes.
  ///
  /// [decodeDefinition] reads any document up to this version, migrating an
  /// older one forward, and rejects a newer one.
  ///
  /// [encodeDefinition] stamps each document with the lowest version that
  /// holds it, as the first key, `schemaVersion`: `4` for a report with a
  /// chart, a `Watermark.expression`, a total in a group header or an element
  /// that is not `printable`, else `3` for one on roll paper
  /// (`PageFormat.continuous`), and `2` for every other report, exactly as
  /// builds before roll paper wrote it. So
  /// a report an older build prints the same way, it can still open. One it
  /// would change is refused there: a chart report by 1.x, which lays charts
  /// out another way, a watermark expression by 1.x, which would leave the mark
  /// out, a design-only element by 1.x, which would print it, and a roll report by a build that knows only sheets.
  ///
  /// A host that stores reports can keep the stamped version beside each one
  /// — a `schema_version` column, say — and compare it with this constant to
  /// tell a document from a newer build without parsing it. It is the
  /// schema's number, not the package's: that is `jetPrintVersion`.
  static const int schemaVersion = defcodec.kReportDefinitionSchemaVersion;

  /// The pre-wired registry of built-in element codecs (`text`, `shape`,
  /// `image`, `barcode`, `chart`). Built once and reused; never mutated.
  static final ElementCodecRegistry _registry = _buildRegistry();

  /// Forward migrations for the reified [ReportDefinition] format:
  /// the 1→2 flat-bands → tree migration walks legacy v1 documents forward.
  static final List<SchemaMigration> _definitionMigrations = <SchemaMigration>[
    V1ToV2Migration()
  ];

  static ElementCodecRegistry _buildRegistry() {
    final ElementCodecRegistry registry = ElementCodecRegistry();
    registerBuiltInElementCodecs(registry);
    return registry;
  }

  // --- Reified model (schema v2, v3 for roll paper, v4 for a chart) ---
  // The same pre-wired element registry serves both formats. A v1 document
  // (schemaVersion 1) is walked forward by the 1→2 migration into a
  // [ReportDefinition]; a v2 document decodes the section tree directly.

  /// Encodes [definition] to a JSON-safe map, stamped with the lowest schema
  /// version that holds it (see [schemaVersion]).
  static Map<String, Object?> encodeDefinition(ReportDefinition definition) =>
      defcodec.encodeDefinition(definition, _registry);

  /// Decodes a report [json] map into a [ReportDefinition], migrating a legacy
  /// v1 (flat-band) document forward when needed.
  ///
  /// Throws a [NewerReportVersionException] on a `schemaVersion` newer than this
  /// build, and a [MalformedReportException] on malformed input. Both are
  /// [ReportFormatException]s, and nothing else is thrown: see
  /// [_asFormatError].
  static ReportDefinition decodeDefinition(Map<String, Object?> json) =>
      _asFormatError(() => defcodec.decodeDefinition(json, _registry,
          migrations: _definitionMigrations));

  /// Encodes [definition] to a UTF-8 JSON string (convenience over
  /// [encodeDefinition]).
  static String encodeDefinitionJson(ReportDefinition definition) =>
      jsonEncode(encodeDefinition(definition));

  /// Decodes a UTF-8 JSON [source] string into a [ReportDefinition]
  /// (convenience over [decodeDefinition], and throws as it does). Text that is
  /// not a JSON object is a [MalformedReportException].
  static ReportDefinition decodeDefinitionJson(String source) {
    final Object? decoded = _asFormatError(() => jsonDecode(source));
    if (decoded is! Map) {
      throw const MalformedReportException(
          'Report JSON must be a JSON object.');
    }
    return decodeDefinition(decoded.cast<String, Object?>());
  }

  /// Runs [decode], turning anything a malformed document can raise into a
  /// [MalformedReportException], so a host needs exactly one `catch`.
  ///
  /// The codecs check the shapes they expect explicitly where a message helps,
  /// but a document can be wrong in more places than are worth a hand-written
  /// check: a `!`/`as` cast meets the wrong type (`TypeError`), an enum name is
  /// unknown (`ArgumentError` from `values.byName`), a string is not a number,
  /// a colour or JSON (`FormatException`), or an index is out of range
  /// (`RangeError`, an `ArgumentError`). Each is the document's fault, so each
  /// is reported as one, keeping the underlying message.
  static T _asFormatError<T>(T Function() decode) {
    try {
      return decode();
    } on ReportFormatException {
      rethrow;
    } on FormatException catch (e) {
      throw MalformedReportException('Malformed report: ${e.message}');
    } on TypeError catch (e) {
      throw MalformedReportException('Malformed report: $e');
    } on ArgumentError catch (e) {
      throw MalformedReportException('Malformed report: ${e.message}: '
          '${e.invalidValue}');
    }
  }
}
