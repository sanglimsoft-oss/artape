// Walks through the screens that need no camera, with made-up data. The AR view
// cannot be drawn in a test. To save them for the README:
// SHOTS=1 flutter test test/readme
import 'package:artape/data/store.dart';
import 'package:artape/features/measure/ar_platform.dart';
import 'package:artape_core/artape_core.dart';
import 'package:flutter_test/flutter_test.dart';

import '../app_test.dart' show FakeAr, app;
import 'shot.dart';

Map<String, Object?> _saved(
  String id,
  String label,
  MeasurementKind kind,
  List<Vec3> points,
  int day,
) => {
  'record': MeasurementRecord(
    id: id,
    kind: kind,
    points: points,
    createdAt: DateTime(2026, 12, day, 14, 30),
    label: label,
  ).toJson(),
  'photo': null,
};

void main() {
  setUpAll(loadShotFonts);

  testWidgets('screenshots', (tester) async {
    usePhone(tester);
    final store = MemoryStore();
    await store.writeJson('measurements.json', [
      _saved('r1', 'Kitchen table', MeasurementKind.length, const [
        Vec3(0, 0, 0),
        Vec3(1.42, 0, 0),
      ], 19),
      _saved('r2', 'Balcony floor', MeasurementKind.area, const [
        Vec3(0, 0, 0),
        Vec3(2.4, 0, 0),
        Vec3(2.4, 0, 1.1),
        Vec3(0, 0, 1.1),
      ], 15),
      _saved('r3', 'Cable run to the desk', MeasurementKind.path, const [
        Vec3(0, 0, 0),
        Vec3(1.8, 0, 0),
        Vec3(1.8, 0, 0.9),
        Vec3(2.3, 0, 0.9),
      ], 11),
      _saved('r4', 'Window width', MeasurementKind.length, const [
        Vec3(0, 0, 0),
        Vec3(0.88, 0, 0),
      ], 4),
    ]);
    await tester.pumpWidget(
      app(FakeAr(supportValue: ArSupport.unsupported), store),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Records'));
    await tester.pumpAndSettle();
    await saveShot(tester, 'records');

    await tester.tap(find.text('Tools'));
    await tester.pumpAndSettle();
    await saveShot(tester, 'ruler');

    await tester.tap(find.text('Level'));
    await tester.pumpAndSettle();
    await saveShot(tester, 'level');
  });
}
