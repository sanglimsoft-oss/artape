import 'package:artape_core/artape_core.dart';
import 'package:test/test.dart';

void main() {
  test('flat rectangle', () {
    final result = polygonArea(const [
      Vec3(0, 0, 0),
      Vec3(2, 0, 0),
      Vec3(2, 0, 3),
      Vec3(0, 0, 3),
    ]);
    expect(result.area, closeTo(6, 1e-9));
    expect(result.normal.y.abs(), closeTo(1, 1e-9));
    expect(result.maxDeviation, closeTo(0, 1e-9));
    expect(result.selfIntersecting, isFalse);
  });

  test('tilted rectangle keeps its true area', () {
    // Sides of length 5 (3-4-5) and 2.
    final result = polygonArea(const [
      Vec3(0, 0, 0),
      Vec3(3, 4, 0),
      Vec3(3, 4, 2),
      Vec3(0, 0, 2),
    ]);
    expect(result.area, closeTo(10, 1e-9));
  });

  test('a saddle reports how far it is from flat', () {
    final result = polygonArea(const [
      Vec3(0, 0, 0.1),
      Vec3(2, 0, -0.1),
      Vec3(2, 2, 0.1),
      Vec3(0, 2, -0.1),
    ]);
    expect(result.area, closeTo(4, 1e-9));
    expect(result.maxDeviation, closeTo(0.1, 1e-9));
    expect(result.rmsDeviation, closeTo(0.1, 1e-9));
  });

  test('crossed and degenerate outlines', () {
    final bowtie = polygonArea(const [
      Vec3(0, 0, 0),
      Vec3(1, 1, 0),
      Vec3(1, 0, 0),
      Vec3(0, 1, 0),
    ]);
    expect(bowtie.selfIntersecting, isTrue);
    final line = polygonArea(const [
      Vec3(0, 0, 0),
      Vec3(1, 1, 1),
      Vec3(2, 2, 2),
    ]);
    expect(line.area, closeTo(0, 1e-9));
    expect(() => polygonArea(const [Vec3.zero]), throwsArgumentError);
  });
}
