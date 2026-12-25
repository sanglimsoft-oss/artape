import 'package:artape_core/artape_core.dart';
import 'package:test/test.dart';

void main() {
  const points = [Vec3(0, 0, 0), Vec3(3, 0, 0), Vec3(3, 4, 0)];
  final record = MeasurementRecord(
    id: 'a',
    kind: MeasurementKind.area,
    points: points,
    createdAt: DateTime.utc(2026, 1, 2, 3),
    label: 'Desk',
    error: 0.01,
  );

  test('value follows the kind', () {
    expect(record.value, closeTo(6, 1e-9));
    expect(record.copyWith(kind: MeasurementKind.path).value, 7);
    expect(
      record
          .copyWith(
            kind: MeasurementKind.length,
            points: points.sublist(0, 2),
          )
          .value,
      3,
    );
  });

  test('JSON round trip ignores unknown fields', () {
    final copy = MeasurementRecord.fromJson(record.toJson()..['extra'] = 1);
    expect(copy.toJson(), record.toJson());
    expect(copy.createdAt, record.createdAt);
  });

  test('rejects invalid records', () {
    expect(
      () => record.copyWith(kind: MeasurementKind.length),
      throwsArgumentError,
    );
    expect(() => record.points.clear(), throwsUnsupportedError);
    for (final change in <String, Object?>{
      'version': 2,
      'kind': 'volume',
      'points': <Object?>[],
      'createdAt': 'yesterday',
      'error': -1,
    }.entries) {
      final json = record.toJson()..[change.key] = change.value;
      expect(
        () => MeasurementRecord.fromJson(json),
        throwsFormatException,
        reason: change.key,
      );
    }
  });
}
