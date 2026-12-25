import 'package:artape_core/artape_core.dart';
import 'package:test/test.dart';

void main() {
  String csv(List<MeasurementRecord> records) => recordsToCsv(
        records,
        header: ['Name', 'Kind', 'Value', 'Error', 'Date'],
        kindName: (kind) => kind.name,
        lengthUnit: LengthUnit.centimeter,
        areaUnit: AreaUnit.squareCentimeter,
      );

  MeasurementRecord record(String label) => MeasurementRecord(
        id: '1',
        kind: MeasurementKind.length,
        points: [const Vec3(0, 0, 0), const Vec3(1, 0, 0)],
        createdAt: DateTime.utc(2026, 1, 2),
        label: label,
        error: 0.01,
      );

  test('writes a header and one row per record', () {
    expect(
      csv([record('Desk')]),
      'Name,Kind,Value,Error,Date\r\n'
      'Desk,length,100.0 cm,1.0 cm,2026-01-02T00:00:00.000Z\r\n',
    );
  });

  test('quotes separators and quotes, and defuses formulas', () {
    expect(csv([record('a,"b"')]), contains('"a,""b""",length'));
    expect(csv([record('=1+1')]), contains("'=1+1,length"));
  });
}
