import 'record.dart';
import 'units.dart';

/// Writes [records] as CSV (RFC 4180, CRLF line ends), newest order as given.
///
/// [header] holds the five column titles: name, kind, value, error, date.
/// Values and errors carry their unit.
String recordsToCsv(
  Iterable<MeasurementRecord> records, {
  required List<String> header,
  required String Function(MeasurementKind kind) kindName,
  required LengthUnit lengthUnit,
  required AreaUnit areaUnit,
}) {
  final out = StringBuffer();
  void row(List<String> cells) => out
    ..writeAll(cells.map(_cell), ',')
    ..write('\r\n');
  row(header);
  for (final record in records) {
    final area = record.kind == MeasurementKind.area;
    final error = record.error;
    row([
      _plain(record.label),
      kindName(record.kind),
      area
          ? formatArea(record.value, areaUnit)
          : formatLength(record.value, lengthUnit),
      area || error == null ? '' : formatLength(error, lengthUnit),
      record.createdAt.toIso8601String(),
    ]);
  }
  return out.toString();
}

/// Keeps spreadsheets from reading a typed name as a formula.
String _plain(String text) =>
    text.startsWith(RegExp(r'[=+\-@\t\r]')) ? "'$text" : text;

String _cell(String text) => text.contains(RegExp('[",\r\n]'))
    ? '"${text.replaceAll('"', '""')}"'
    : text;
