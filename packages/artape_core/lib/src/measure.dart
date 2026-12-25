import 'dart:math';

import 'vector.dart';

/// Lengths of the segments joining consecutive [points].
///
/// With [closed], the segment from the last point back to the first is added,
/// provided there are at least three points.
List<double> segmentLengths(List<Vec3> points, {bool closed = false}) => [
      for (var i = 1; i < points.length; i++)
        points[i - 1].distanceTo(points[i]),
      if (closed && points.length > 2) points.last.distanceTo(points.first),
    ];

/// Total length of a path, or the perimeter when [closed].
double pathLength(List<Vec3> points, {bool closed = false}) =>
    segmentLengths(points, closed: closed).fold(0, (a, b) => a + b);

/// The angle at [vertex] between the rays to [a] and [b], in degrees (0–180).
///
/// Throws [ArgumentError] when either ray has no length.
double angleAt(Vec3 a, Vec3 vertex, Vec3 b) {
  final u = a - vertex;
  final v = b - vertex;
  if (!(u.length > 0 && v.length > 0)) {
    throw ArgumentError('Both rays of an angle need a length.');
  }
  // atan2 stays accurate near 0 and 180 degrees, unlike acos.
  return atan2(u.cross(v).length, u.dot(v)) * 180 / pi;
}
