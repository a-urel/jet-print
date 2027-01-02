// Architecture test: the shadcn_ui range is the one CI tests.
//
// shadcn_ui is pre-1.0, so each minor may break the designer, and a range wider
// than what CI runs is a guess a host pays for (#138). So the constraint must
// have both ends, and the `shadcn-ui` job of ci.yml must have one entry per
// minor in it, the first being the exact lower bound.
@TestOn('vm')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../support/workspace.dart';

/// The `shadcn_ui:` constraint of the pubspec at [path].
String _constraint(String path) => RegExp(r'^  shadcn_ui: (.+)$',
        multiLine: true)
    .firstMatch(File('${findWorkspaceRoot().path}/$path').readAsStringSync())!
    .group(1)!
    .replaceAll(RegExp('["\']'), '')
    .trim();

void main() {
  final String library = _constraint('packages/jet_print/pubspec.yaml');

  test('every shadcn_ui minor in the range has a CI entry, and no other', () {
    final Match? range =
        RegExp(r'^>=0\.(\d+)\.(\d+) <0\.(\d+)\.0$').firstMatch(library);
    expect(range, isNotNull,
        reason: 'write the range as ">=0.A.B <0.C.0", not "$library"');
    final int first = int.parse(range!.group(1)!);
    final int end = int.parse(range.group(3)!);

    // Comment lines dropped: a commented-out entry tests nothing.
    final String ci =
        File('${findWorkspaceRoot().path}/.github/workflows/ci.yml')
            .readAsLinesSync()
            .where((String l) => !l.trimLeft().startsWith('#'))
            .join('\n');
    final Match? entries =
        RegExp(r'^        shadcn_ui: \[(.+)\]$', multiLine: true)
            .firstMatch(ci);
    expect(entries, isNotNull, reason: 'ci.yml has no shadcn_ui matrix');
    expect(
      entries!
          .group(1)!
          .split(',')
          .map((String e) => e.trim().replaceAll('"', ''))
          .toList(),
      <String>[
        '0.$first.${range.group(2)}',
        for (int minor = first + 1; minor < end; minor++) '^0.$minor.0',
      ],
    );
  });

  test('the playground allows the same range', () {
    expect(_constraint('apps/jet_print_playground/pubspec.yaml'), library);
  });
}
