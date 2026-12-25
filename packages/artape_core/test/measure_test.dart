import 'package:artape_core/artape_core.dart';
import 'package:test/test.dart';

const triangle = [Vec3(0, 0, 0), Vec3(3, 0, 0), Vec3(3, 4, 0)];

void main() {
  test('segments, total and perimeter', () {
    expect(segmentLengths(triangle), [3, 4]);
    expect(segmentLengths(triangle, closed: true), [3, 4, 5]);
    expect(pathLength(triangle), 7);
    expect(pathLength(triangle, closed: true), 12);
    expect(pathLength(const []), 0);
    expect(const Vec3(1, 2, 2).length, 3);
  });

  test('angles', () {
    expect(angleAt(triangle[0], triangle[1], triangle[2]), closeTo(90, 1e-9));
    expect(
      angleAt(const Vec3(1, 0, 0), Vec3.zero, const Vec3(-2, 0, 0)),
      closeTo(180, 1e-9),
    );
    expect(
        () => angleAt(Vec3.zero, Vec3.zero, triangle[1]), throwsArgumentError);
  });

  test('points read from JSON', () {
    expect(Vec3.fromJson([1, 2.5, 3]), const Vec3(1, 2.5, 3));
    expect(() => Vec3.fromJson([1, 2]), throwsFormatException);
    expect(() => Vec3.fromJson('x'), throwsFormatException);
  });
}
