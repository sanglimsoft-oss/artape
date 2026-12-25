import 'dart:math';

import 'vector.dart';

/// Smooths accelerometer samples with an exponential low-pass filter.
class LowPassFilter {
  /// Creates a filter; a smaller [alpha] (0–1) is smoother but slower.
  LowPassFilter({this.alpha = 0.2}) {
    if (!(alpha > 0 && alpha <= 1)) throw ArgumentError.value(alpha, 'alpha');
  }

  /// Weight of each new sample.
  final double alpha;

  Vec3? _value;

  /// Forgets the history.
  void reset() => _value = null;

  /// Feeds a sample and returns the filtered vector.
  Vec3 add(Vec3 sample) {
    if (!sample.isFinite) throw ArgumentError.value(sample, 'sample');
    final previous = _value;
    return _value =
        previous == null ? sample : previous + (sample - previous) * alpha;
  }
}

/// Tilt angles in degrees.
final class LevelReading {
  /// Creates a reading.
  const LevelReading({
    required this.tiltX,
    required this.tiltY,
    required this.roll,
    required this.inclination,
  });

  /// Computes angles from an accelerometer vector in device axes.
  ///
  /// X points right, Y to the top and Z out of the screen, and a device lying
  /// face up reads positive Z (the Android convention; negate iOS readings).
  /// Only the direction matters. Throws [ArgumentError] for a zero vector.
  factory LevelReading.fromAcceleration(Vec3 a) {
    if (!a.isFinite || !(a.length > 0)) {
      throw ArgumentError.value(a, 'a', 'must be a non-zero vector');
    }
    return LevelReading(
      tiltX: _degrees(atan2(a.x, sqrt(a.y * a.y + a.z * a.z))),
      tiltY: _degrees(atan2(a.y, sqrt(a.x * a.x + a.z * a.z))),
      roll: _degrees(atan2(a.x, a.y)),
      inclination: _degrees(atan2(sqrt(a.x * a.x + a.y * a.y), a.z)),
    );
  }

  /// Angle of the X axis above the horizon, for a flat bubble level.
  final double tiltX;

  /// Angle of the Y axis above the horizon.
  final double tiltY;

  /// Rotation within the screen plane, 0 when upright; only meaningful when
  /// the device is held up rather than lying flat.
  final double roll;

  /// Angle between the screen and the horizontal, 0 face up to 180 face down.
  final double inclination;
}

double _degrees(double radians) => radians * 180 / pi;

double _wrap(double degrees) => degrees - 360 * ((degrees - 180) / 360).ceil();

/// Zero offsets captured by holding the device against a known level.
final class LevelCalibration {
  /// Creates offsets in degrees.
  const LevelCalibration({
    this.tiltX = 0,
    this.tiltY = 0,
    this.roll = 0,
  });

  /// Captures the current flat-surface tilt as zero, keeping [previous] roll.
  factory LevelCalibration.flat(
    LevelReading reading, {
    LevelCalibration previous = const LevelCalibration(),
  }) =>
      previous.copyWith(tiltX: reading.tiltX, tiltY: reading.tiltY);

  /// Captures the current upright roll as zero, keeping [previous] tilts.
  factory LevelCalibration.upright(
    LevelReading reading, {
    LevelCalibration previous = const LevelCalibration(),
  }) =>
      previous.copyWith(roll: reading.roll);

  /// Reads the form written by [toJson]; unknown fields are ignored.
  factory LevelCalibration.fromJson(Map<String, Object?> json) {
    if (json['version'] != 1) {
      throw FormatException('Unsupported version: ${json['version']}.');
    }
    double read(String key) {
      final value = json[key];
      if (value is num && value.isFinite) return value.toDouble();
      throw FormatException('"$key" must be a finite number.');
    }

    return LevelCalibration(
      tiltX: read('tiltX'),
      tiltY: read('tiltY'),
      roll: read('roll'),
    );
  }

  /// Offset of [LevelReading.tiltX].
  final double tiltX;

  /// Offset of [LevelReading.tiltY].
  final double tiltY;

  /// Offset of [LevelReading.roll].
  final double roll;

  /// Subtracts the offsets from a reading.
  ///
  /// Inclination is recomputed from the corrected tilts.
  LevelReading apply(LevelReading reading) {
    final x = _wrap(reading.tiltX - tiltX);
    final y = _wrap(reading.tiltY - tiltY);
    final sx = sin(x * pi / 180);
    final sy = sin(y * pi / 180);
    final flat = _degrees(asin(min(1.0, sqrt(sx * sx + sy * sy))));
    return LevelReading(
      tiltX: x,
      tiltY: y,
      roll: _wrap(reading.roll - roll),
      inclination: reading.inclination > 90 ? 180 - flat : flat,
    );
  }

  /// Returns a copy with the given offsets replaced.
  LevelCalibration copyWith({double? tiltX, double? tiltY, double? roll}) =>
      LevelCalibration(
        tiltX: tiltX ?? this.tiltX,
        tiltY: tiltY ?? this.tiltY,
        roll: roll ?? this.roll,
      );

  /// The JSON form, with `version: 1`.
  Map<String, Object?> toJson() => {
        'version': 1,
        'tiltX': tiltX,
        'tiltY': tiltY,
        'roll': roll,
      };
}
