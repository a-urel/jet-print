// The two files under test/fixtures/v1_1_0 were written by jet_print 1.1.0
// itself: the playground's sales chart sample, encoded from the checkout at tag
// jet_print-v1.1.0, as it is and on roll paper. A build that saves charts with
// a look must still write them character for character. Do not regenerate them
// with a newer build, which would only compare that build with itself.
@TestOn('vm')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jet_print/jet_print.dart';

import '../../support/workspace.dart';

String _fixture(String name) => File('${findWorkspaceRoot().path}/packages/'
        'jet_print/test/fixtures/v1_1_0/$name.json')
    .readAsStringSync();

void main() {
  for (final (String name, int version) in <(String, int)>[
    ('sales_chart', 2),
    ('sales_chart_roll', 3),
  ]) {
    test('$name, as 1.1.0 wrote it, is written back unchanged at $version', () {
      final String text = _fixture(name);
      final ReportDefinition definition =
          JetReportFormat.decodeDefinitionJson(text);
      expect(JetReportFormat.encodeDefinition(definition)['schemaVersion'],
          version);
      expect(JetReportFormat.encodeDefinitionJson(definition), text);
    });
  }
}
