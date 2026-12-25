import 'package:artape_core/artape_core.dart';
import 'package:test/test.dart';

void main() {
  test('median', () {
    expect(median([3, 1, 2]), 2);
    expect(median([4, 1, 3, 2]), 2.5);
    expect(() => median([]), throwsArgumentError);
  });

  test('becomes stable and ignores a single jump', () {
    final smoother = PointSmoother();
    for (var i = 0; i < 7; i++) {
      expect(smoother.add(const Vec3(1, 0, 0)).stable, isFalse);
    }
    expect(smoother.add(const Vec3(1, 0, 0)).stable, isTrue);
    final jumped = smoother.add(const Vec3(2, 0, 0));
    expect(jumped.point, const Vec3(1, 0, 0));
    expect(jumped.rejected, 1);
    expect(jumped.stable, isFalse);
    expect(smoother.add(const Vec3(1, 0, 0)).stable, isTrue);
  });

  test('shaky samples are not stable', () {
    final smoother = PointSmoother();
    late PointEstimate estimate;
    for (var i = 0; i < 15; i++) {
      estimate = smoother.add(Vec3(i.isEven ? 0.02 : -0.02, 0, 0));
    }
    expect(estimate.stable, isFalse);
  });

  test('old samples leave the window', () {
    final smoother = PointSmoother(capacity: 3, minSamples: 3);
    for (var i = 0; i < 3; i++) {
      smoother.add(Vec3.zero);
    }
    late PointEstimate estimate;
    for (var i = 0; i < 3; i++) {
      estimate = smoother.add(const Vec3(0, 1, 0));
    }
    expect(estimate.point, const Vec3(0, 1, 0));
    expect(estimate.spread, 0);
    smoother.clear();
    expect(smoother.add(Vec3.zero).used, 1);
  });

  test('rejects invalid settings', () {
    expect(() => PointSmoother(capacity: 2), throwsArgumentError);
    expect(
      () => PointSmoother().add(const Vec3(double.nan, 0, 0)),
      throwsArgumentError,
    );
  });
}
