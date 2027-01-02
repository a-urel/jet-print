// Architecture test: jet_charts_core isolation.
//
// Asserts that `package:jet_charts_core` and its companion `package:jet_core`
// are used ONLY inside `lib/src/rendering/elements/chart/`, and that nothing
// in that directory reaches the public API. Their releases are not ours: a
// type of theirs in a signature outside the directory would make their next
// breaking change a breaking change of jet_print (docs/decisions/0008).
//
// Not checked: a file outside the directory that calls into it and lets a type
// of theirs be inferred, without importing either package. Only the entry the
// renderer calls is meant to be used from outside.
@TestOn('vm')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../support/workspace.dart';

/// The one directory, under `packages/jet_print/lib`, that may use them.
const String _adapterDirectory = 'src/rendering/elements/chart/';

/// A quoted URI into either package, so a conditional import is caught too and
/// prose that names the package is not.
final RegExp _jetChartsUri = RegExp(r'''['"]package:jet_(?:charts_)?core/''');

/// Every `export` and `part` directive, up to its semicolon, so the branches
/// of a conditional export are read too.
final RegExp _export = RegExp(r'^\s*(?:export|part)\s[^;]*;', multiLine: true);

/// The URIs a directive names.
final RegExp _quoted = RegExp(r'''['"]([^'"]+)['"]''');

Directory _lib() =>
    Directory('${findWorkspaceRoot().path}/packages/jet_print/lib');

/// The paths, relative to `lib` and with `/`, of the files that use either
/// package.
Set<String> _users(Directory lib) => <String>{
      for (final FileSystemEntity f in lib.listSync(recursive: true))
        if (f is File &&
            f.path.endsWith('.dart') &&
            _jetChartsUri.hasMatch(f.readAsStringSync()))
          f.path
              .replaceAll(r'\', '/')
              .substring(lib.path.replaceAll(r'\', '/').length + 1),
    };

void main() {
  test(
      'only lib/src/rendering/elements/chart imports package:jet_charts_core '
      'or package:jet_core', () {
    final Set<String> users = _users(_lib());
    expect(users, isNotEmpty,
        reason: 'no file uses jet_charts_core, so this guard checks nothing');
    expect(users.where((String path) => !path.startsWith(_adapterDirectory)),
        isEmpty,
        reason: 'jet_charts_core or jet_core leaked out of $_adapterDirectory');
  });

  test('jet_print.dart exports nothing from that directory', () {
    // Exports are followed, because a file the barrel exports could re-export
    // one that the barrel does not name.
    final Uri lib = _lib().absolute.uri;
    final Set<Uri> seen = <Uri>{};
    final List<Uri> queue = <Uri>[lib.resolve('jet_print.dart')];
    while (queue.isNotEmpty) {
      final Uri file = queue.removeLast();
      if (!seen.add(file)) continue;
      final Iterable<String> uris = _export
          .allMatches(File.fromUri(file).readAsStringSync())
          .expand((RegExpMatch m) => _quoted.allMatches(m.group(0)!))
          .map((RegExpMatch m) => m.group(1)!);
      for (final String uri in uris) {
        if (uri.startsWith('package:jet_print/')) {
          queue.add(lib.resolve(uri.substring('package:jet_print/'.length)));
        } else if (!uri.contains(':')) {
          queue.add(file.resolve(uri));
        }
      }
    }
    expect(seen.length, greaterThan(1),
        reason: 'no export of jet_print.dart was read');
    final Uri adapter = lib.resolve(_adapterDirectory);
    expect(seen.where((Uri f) => f.path.startsWith(adapter.path)), isEmpty,
        reason: 'the chart adapter reached the public API');
  });
}
