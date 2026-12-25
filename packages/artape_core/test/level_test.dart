import 'dart:math';

import 'package:artape_core/artape_core.dart';
import 'package:test/test.dart';

void main() {
  test('flat, tilted, upright and face down', () {
    final flat = LevelReading.fromAcceleration(const Vec3(0, 0, 9.8));
    expect(flat.tiltX, 0);
    expect(flat.inclination, 0);

    final tilted = LevelReading.fromAcceleration(Vec3(1, 0, sqrt(3)));
    expect(tilted.tiltX, closeTo(30, 1e-9));
    expect(tilted.tiltY, 0);
    expect(tilted.inclination, closeTo(30, 1e-9));

    final upright = LevelReading.fromAcceleration(const Vec3(1, 1, 0));
    expect(upright.roll, closeTo(45, 1e-9));
    expect(upright.inclination, closeTo(90, 1e-9));

    final down = LevelReading.fromAcceleration(const Vec3(0, 0, -9.8));
    expect(down.inclination, closeTo(180, 1e-9));
    expect(
      () => LevelReading.fromAcceleration(Vec3.zero),
      throwsArgumentError,
    );
  });

  test('low-pass filter', () {
    final filter = LowPassFilter(alpha: 0.5);
    expect(filter.add(const Vec3(2, 0, 0)), const Vec3(2, 0, 0));
    expect(filter.add(const Vec3(4, 0, 0)), const Vec3(3, 0, 0));
    filter.reset();
    expect(filter.add(Vec3.zero), Vec3.zero);
    expect(() => LowPassFilter(alpha: 0), throwsArgumentError);
  });

  test('calibration zeroes the captured pose', () {
    final reading = LevelReading.fromAcceleration(Vec3(1, 0, sqrt(3)));
    final calibration = LevelCalibration.flat(reading);
    final zeroed = calibration.apply(reading);
    expect(zeroed.tiltX, closeTo(0, 1e-9));
    expect(zeroed.inclination, closeTo(0, 1e-9));
  });

  test('roll stays within a half turn', () {
    const calibration = LevelCalibration(roll: -10);
    final reading = calibration.apply(
      const LevelReading(tiltX: 0, tiltY: 0, roll: 175, inclination: 90),
    );
    expect(reading.roll, closeTo(-175, 1e-9));
  });

  test('calibration JSON', () {
    const calibration = LevelCalibration(tiltX: 1, tiltY: -2, roll: 0.5);
    final copy = LevelCalibration.fromJson(
      calibration.toJson()..['extra'] = 1,
    );
    expect(copy.toJson(), calibration.toJson());
    expect(
      () => LevelCalibration.fromJson(const {'version': 1}),
      throwsFormatException,
    );
  });
}
