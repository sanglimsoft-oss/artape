import 'dart:math';

/// An immutable 3D vector; positions are in metres.
final class Vec3 {
  /// Creates a vector.
  const Vec3(this.x, this.y, this.z);

  /// The zero vector.
  static const zero = Vec3(0, 0, 0);

  /// X component.
  final double x;

  /// Y component.
  final double y;

  /// Z component.
  final double z;

  /// Component-wise sum.
  Vec3 operator +(Vec3 o) => Vec3(x + o.x, y + o.y, z + o.z);

  /// Component-wise difference.
  Vec3 operator -(Vec3 o) => Vec3(x - o.x, y - o.y, z - o.z);

  /// Multiplication by a scalar.
  Vec3 operator *(double s) => Vec3(x * s, y * s, z * s);

  /// Dot product.
  double dot(Vec3 o) => x * o.x + y * o.y + z * o.z;

  /// Cross product.
  Vec3 cross(Vec3 o) =>
      Vec3(y * o.z - z * o.y, z * o.x - x * o.z, x * o.y - y * o.x);

  /// Euclidean length.
  double get length => sqrt(dot(this));

  /// Whether every component is finite.
  bool get isFinite => x.isFinite && y.isFinite && z.isFinite;

  /// Distance to [o].
  double distanceTo(Vec3 o) => (this - o).length;

  /// Returns a copy with the given components replaced.
  Vec3 copyWith({double? x, double? y, double? z}) =>
      Vec3(x ?? this.x, y ?? this.y, z ?? this.z);

  /// The `[x, y, z]` form used in JSON.
  List<double> toJson() => [x, y, z];

  /// Reads the form written by [toJson].
  static Vec3 fromJson(Object? json) {
    if (json is List &&
        json.length == 3 &&
        json.every((v) => v is num && v.isFinite)) {
      final [a, b, c] = json.cast<num>();
      return Vec3(a.toDouble(), b.toDouble(), c.toDouble());
    }
    throw const FormatException('A point must be three finite numbers.');
  }

  @override
  bool operator ==(Object other) =>
      other is Vec3 && other.x == x && other.y == y && other.z == z;

  @override
  int get hashCode => Object.hash(x, y, z);

  @override
  String toString() => 'Vec3($x, $y, $z)';
}
