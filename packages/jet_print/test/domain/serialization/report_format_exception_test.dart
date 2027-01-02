import 'package:flutter_test/flutter_test.dart';
import 'package:jet_print/src/domain/serialization/report_format_exception.dart';

void main() {
  test('ReportFormatException is an Exception that carries its message', () {
    const ReportFormatException exception = ReportFormatException('bad schema');
    expect(exception, isA<Exception>());
    expect(exception.message, 'bad schema');
    expect(exception.toString(), contains('bad schema'));
  });

  test('MalformedReportException is caught and printed as its supertype', () {
    const MalformedReportException exception =
        MalformedReportException('bad schema');
    expect(exception, isA<ReportFormatException>());
    expect(exception.message, 'bad schema');
    expect(exception.toString(), 'ReportFormatException: bad schema');
  });

  test('NewerReportVersionException carries both versions', () {
    const NewerReportVersionException exception =
        NewerReportVersionException(documentVersion: 9, supportedVersion: 4);
    expect(exception, isA<ReportFormatException>());
    expect(exception.documentVersion, 9);
    expect(exception.supportedVersion, 4);
    // The text hosts matched before there was a type to catch.
    expect(exception.message,
        'Report schemaVersion 9 is newer than this build supports (4).');
    expect(exception.toString(), 'ReportFormatException: ${exception.message}');
  });
}
