/// Built-in date functions for the expression engine.
library;

import '../eval_context.dart';
import '../function_registry.dart';
import '../value.dart';

/// Registers `ADDDAYS`, `ADDMONTHS`, `ADDYEARS`, `GETDAY`, `GETMONTH`,
/// `GETYEAR`, `DATEDIFFDAY`, `DATEDIFFMONTH`, named and defined as in DevExpress
/// Reporting (decision 0016).
///
/// Each takes a date, or a text that starts with one in ISO form
/// (`2026-05-12`), which is how JSON carries it. There is no `TODAY`: a report
/// prints the same for the same data, so the host passes the day as a parameter.
void registerDateFunctions(JetFunctionRegistry registry) {
  registry
    ..register('ADDDAYS', _addDays)
    ..register(
        'ADDMONTHS', (List<JetValue> a, EvalContext c) => _addMonths(a, 1))
    ..register(
        'ADDYEARS', (List<JetValue> a, EvalContext c) => _addMonths(a, 12))
    ..register('GETDAY',
        (List<JetValue> a, EvalContext c) => _part(a, 'GETDAY', (d) => d.day))
    ..register(
        'GETMONTH',
        (List<JetValue> a, EvalContext c) =>
            _part(a, 'GETMONTH', (d) => d.month))
    ..register('GETYEAR',
        (List<JetValue> a, EvalContext c) => _part(a, 'GETYEAR', (d) => d.year))
    ..register(
        'DATEDIFFDAY',
        (List<JetValue> a, EvalContext c) =>
            _difference(a, 'DATEDIFFDAY', _dayNumber))
    ..register(
        'DATEDIFFMONTH',
        (List<JetValue> a, EvalContext c) => _difference(
            a, 'DATEDIFFMONTH', (DateTime d) => d.year * 12 + d.month));
}

final RegExp _isoDate = RegExp(r'^\d{4}-(\d{2})-(\d{2})(T|\s|$)');

DateTime? _date(JetValue v) {
  if (v is JetDate) return v.value;
  if (v is! JetString) return null;
  final RegExpMatch? iso = _isoDate.firstMatch(v.value);
  final DateTime? parsed = iso == null ? null : DateTime.tryParse(v.value);
  if (parsed == null) return null;
  // Dart reads 30 February as 2 March.
  final DateTime day = DateTime.utc(int.parse(v.value.substring(0, 4)),
      int.parse(iso![1]!), int.parse(iso[2]!));
  return day.month == int.parse(iso[1]!) && day.day == int.parse(iso[2]!)
      ? parsed
      : null;
}

/// [d] with another calendar day and the same time of day, also when the clocks
/// change in between.
DateTime _onDay(DateTime d, int year, int month, int day) => (d.isUtc
        ? DateTime.utc
        : DateTime.new)(
    year, month, day, d.hour, d.minute, d.second, d.millisecond, d.microsecond);

/// The days since a fixed day, by the calendar alone.
int _dayNumber(DateTime d) =>
    DateTime.utc(d.year, d.month, d.day).millisecondsSinceEpoch ~/
    Duration.millisecondsPerDay;

/// The dates a `DateTime` holds on every platform end 275,760 years from now;
/// four digits are what a report prints.
JetValue _result(DateTime d, String name) => d.year < 1 || d.year > 9999
    ? JetError('$name leaves the years 1 to 9999')
    : JetDate(d);

JetValue _addDays(List<JetValue> args, EvalContext c) {
  if (args.length != 2) return const JetError('ADDDAYS expects 2 arguments');
  final DateTime? date = _date(args[0]);
  if (date == null) return const JetError('ADDDAYS expects a date');
  final JetValue days = args[1];
  if (days is! JetNumber || !(days.value.abs() < 4e6)) {
    return const JetError('ADDDAYS expects a number of days');
  }
  final int whole = days.value.truncate();
  final Duration rest = Duration(
      microseconds:
          ((days.value - whole) * Duration.microsecondsPerDay).round());
  return _result(
      _onDay(date, date.year, date.month, date.day + whole).add(rest),
      'ADDDAYS');
}

/// Adds months of [each] calendar months. A day that the month does not have
/// becomes its last one: a month after 31 January is 28 February.
JetValue _addMonths(List<JetValue> args, int each) {
  final String name = each == 1 ? 'ADDMONTHS' : 'ADDYEARS';
  if (args.length != 2) return JetError('$name expects 2 arguments');
  final DateTime? date = _date(args[0]);
  if (date == null) return JetError('$name expects a date');
  final JetValue count = args[1];
  if (count is! JetNumber ||
      !(count.value.abs() < 2e5) ||
      count.value != count.value.truncateToDouble()) {
    return JetError('$name expects a whole number');
  }
  final int months =
      date.year * 12 + date.month - 1 + count.value.toInt() * each;
  final int year = (months / 12).floor();
  final int month = months - year * 12 + 1;
  final int last = DateTime.utc(year, month + 1, 0).day;
  return _result(
      _onDay(date, year, month, date.day < last ? date.day : last), name);
}

JetValue _part(List<JetValue> args, String name, int Function(DateTime) part) {
  if (args.length != 1) return JetError('$name expects 1 argument');
  final DateTime? date = _date(args[0]);
  return date == null
      ? JetError('$name expects a date')
      : JetNumber(part(date).toDouble());
}

/// How many boundaries of a unit lie between two dates: one from the evening of
/// a day to the next morning, whatever the hours.
JetValue _difference(
    List<JetValue> args, String name, int Function(DateTime) unit) {
  if (args.length != 2) return JetError('$name expects 2 arguments');
  final DateTime? start = _date(args[0]);
  final DateTime? end = _date(args[1]);
  return start == null || end == null
      ? JetError('$name expects two dates')
      : JetNumber((unit(end) - unit(start)).toDouble());
}
