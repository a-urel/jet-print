/// A data source read once and replayed — INTERNAL, not exported.
library;

import 'data_row.dart';
import 'data_set.dart';
import 'field_def.dart';
import 'jet_data_source.dart';

/// The rows one [DataSet] gave, for a render that needs them more than once
/// (`RenderOptions.copies`).
///
/// Each [open] replays the same [DataRow] snapshots. So every copy prints the
/// same data, and a source that is a query, or that can be opened only once,
/// runs once.
class RecordedDataSource implements JetDataSource {
  /// Opens [source] with [params], reads it to the end and closes it.
  factory RecordedDataSource(
      JetDataSource source, Map<String, Object?> params) {
    final DataSet ds = source.open(params);
    try {
      final List<DataRow> rows = <DataRow>[];
      while (ds.moveNext()) {
        rows.add(ds.current);
      }
      return RecordedDataSource._(ds.fields, rows);
    } finally {
      ds.close();
    }
  }

  RecordedDataSource._(this._fields, this._rows);

  final List<FieldDef> _fields;
  final List<DataRow> _rows;

  @override
  DataSet open([Map<String, Object?> params = const <String, Object?>{}]) =>
      _ReplayDataSet(_fields, _rows);
}

class _ReplayDataSet implements DataSet {
  _ReplayDataSet(this.fields, this._rows);

  @override
  final List<FieldDef> fields;
  final List<DataRow> _rows;
  int _index = -1;

  @override
  bool moveNext() {
    if (_index < _rows.length) _index++;
    return _index < _rows.length;
  }

  @override
  DataRow get current {
    if (_index < 0 || _index >= _rows.length) {
      throw StateError(
          'No current row: call moveNext() and check it returned true first.');
    }
    return _rows[_index];
  }

  @override
  void close() => _index = _rows.length;
}
