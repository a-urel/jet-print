// GroupBreaks: where groups end, from their keys alone.
import 'package:flutter_test/flutter_test.dart';
import 'package:jet_print/src/expression/aggregate/group_breaks.dart';
import 'package:jet_print/src/expression/value.dart';

List<JetValue> _keys(List<String> keys) =>
    <JetValue>[for (final String k in keys) JetString(k)];

void main() {
  /// The level every row of [rows] breaks at, and the keys reported as repeats.
  ({List<int> breaks, List<String> repeats}) run(
      GroupBreaks groups, List<List<String>> rows) {
    final List<int> breaks = <int>[];
    final List<String> repeats = <String>[];
    for (final List<String> row in rows) {
      breaks.add(groups.advance(_keys(row)));
      if (groups.repeatedLevel case final int level) {
        repeats.add('$level:${jetStringify(groups.repeatedKey!)}');
      }
    }
    return (breaks: breaks, repeats: repeats);
  }

  test('the first row opens every level; an equal row opens none', () {
    final r = run(GroupBreaks(2), <List<String>>[
      <String>['a', 'x'],
      <String>['a', 'x'],
    ]);
    expect(r.breaks, <int>[0, 2]);
    expect(r.repeats, isEmpty);
  });

  test('the outermost changed level wins, whatever changed inside it', () {
    final r = run(GroupBreaks(2), <List<String>>[
      <String>['a', 'x'],
      <String>['a', 'y'],
      <String>['b', 'y'],
      <String>['c', 'z'],
    ]);
    expect(r.breaks, <int>[0, 1, 0, 0]);
  });

  test('a key that returns is a repeat', () {
    final r = run(GroupBreaks(1), <List<String>>[
      <String>['a'],
      <String>['b'],
      <String>['a'],
      <String>['c'],
    ]);
    expect(r.breaks, <int>[0, 0, 0, 0]);
    expect(r.repeats, <String>['0:a']);
  });

  test('an inner key may return under another outer one, not under the same',
      () {
    final r = run(GroupBreaks(2), <List<String>>[
      <String>['a', 'x'],
      <String>['b', 'x'],
      <String>['b', 'y'],
      <String>['b', 'x'],
    ]);
    expect(r.repeats, <String>['1:x']);
  });

  test('start forgets every row before it', () {
    final GroupBreaks groups = GroupBreaks(1);
    run(groups, <List<String>>[
      <String>['a'],
      <String>['b'],
    ]);
    groups.start();
    final r = run(groups, <List<String>>[
      <String>['a'],
      <String>['a'],
    ]);
    expect(r.breaks, <int>[0, 1]);
    expect(r.repeats, isEmpty);
  });
}
