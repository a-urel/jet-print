/// Thrown when a report definition is structurally invalid.
library;

/// A structural fault found while decoding a report definition (missing
/// `schemaVersion`, a too-new schema, a malformed shape, an unknown enum name,
/// …). Distinct from the engine's non-fatal diagnostics: this is a fail-fast
/// condition because the definition cannot be interpreted at all.
///
/// Decoding always throws one of two subtypes, so a host can tell them apart
/// without reading [message]: [NewerReportVersionException] when the report was
/// written by a newer version of the library, and [MalformedReportException]
/// when it is damaged. Catch this type to handle both alike.
class ReportFormatException implements Exception {
  /// Creates the exception with a human-readable [message].
  const ReportFormatException(this.message);

  /// Describes what was wrong with the input.
  final String message;

  @override
  String toString() => 'ReportFormatException: $message';
}

/// The report was written by a newer version of the library than this one.
///
/// The report itself is fine: an up-to-date app opens it. So tell the user to
/// update, and do not overwrite or repair the stored document.
class NewerReportVersionException extends ReportFormatException {
  /// Creates the exception for a document at [documentVersion], read by a build
  /// that supports versions up to [supportedVersion].
  const NewerReportVersionException({
    required this.documentVersion,
    required this.supportedVersion,
  }) : super('Report schemaVersion $documentVersion is newer than this build '
            'supports ($supportedVersion).');

  /// The `schemaVersion` the document carries.
  final int documentVersion;

  /// The newest `schemaVersion` this build reads, `JetReportFormat.schemaVersion`.
  final int supportedVersion;
}

/// The report is corrupt: not JSON, or JSON that does not describe a report.
///
/// No version of the library reads it as it stands, so the remedy is another
/// copy of the document. [message] says what was wrong with it.
class MalformedReportException extends ReportFormatException {
  /// Creates the exception with a human-readable [message].
  const MalformedReportException(super.message);
}
