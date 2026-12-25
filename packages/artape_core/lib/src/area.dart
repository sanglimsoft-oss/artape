import 'dart:math';

import 'vector.dart';

/// The area of a polygon measured in space.
final class PolygonArea {
  /// Creates a result.
  const PolygonArea({
    required this.area,
    required this.normal,
    required this.maxDeviation,
    required this.rmsDeviation,
    required this.selfIntersecting,
  });

  /// Area in square metres, after projecting onto the best-fit plane.
  final double area;

  /// Unit normal of the best-fit plane.
  final Vec3 normal;

  /// Largest distance of a point from the plane, in metres.
  final double maxDeviation;

  /// Root-mean-square distance from the plane, in metres.
  final double rmsDeviation;

  /// Whether the projected outline crosses itself, making [area] unreliable.
  final bool selfIntersecting;
}

/// Area of the polygon through [points], in the given order.
///
/// The points are projected onto the plane that fits them best in the
/// least-squares sense, then measured with the shoelace formula. Throws
/// [ArgumentError] for fewer than three or non-finite points.
PolygonArea polygonArea(List<Vec3> points) {
  if (points.length < 3 || !points.every((p) => p.isFinite)) {
    throw ArgumentError.value(points, 'points', 'need three finite points');
  }
  final centroid =
      points.reduce((a, b) => a + b) * (1 / points.length.toDouble());
  final local = [for (final p in points) p - centroid];
  final normal = _planeNormal(local);

  // Any axis not parallel to the normal gives a basis of the plane.
  final axis = normal.x.abs() < 0.9 ? const Vec3(1, 0, 0) : const Vec3(0, 1, 0);
  final rawU = axis.cross(normal);
  final u = rawU * (1 / rawU.length);
  final v = normal.cross(u);
  final flat = [for (final p in local) (p.dot(u), p.dot(v))];

  var twice = 0.0;
  for (var i = 0; i < flat.length; i++) {
    final (ax, ay) = flat[i];
    final (bx, by) = flat[(i + 1) % flat.length];
    twice += ax * by - bx * ay;
  }
  final deviations = [for (final p in local) p.dot(normal).abs()];
  return PolygonArea(
    area: twice.abs() / 2,
    normal: normal,
    maxDeviation: deviations.reduce(max),
    rmsDeviation: sqrt(
      deviations.fold(0.0, (sum, d) => sum + d * d) / deviations.length,
    ),
    selfIntersecting: _crosses(flat),
  );
}

/// The direction of least spread: the eigenvector of the smallest eigenvalue of
/// the covariance matrix, found with Jacobi rotations.
Vec3 _planeNormal(List<Vec3> points) {
  final m = List.generate(3, (_) => List<double>.filled(3, 0));
  for (final p in points) {
    final c = [p.x, p.y, p.z];
    for (var i = 0; i < 3; i++) {
      for (var j = 0; j < 3; j++) {
        m[i][j] += c[i] * c[j];
      }
    }
  }
  final vectors = List.generate(
    3,
    (i) => List<double>.generate(3, (j) => i == j ? 1 : 0),
  );
  for (var sweep = 0; sweep < 30; sweep++) {
    for (final (p, q) in const [(0, 1), (0, 2), (1, 2)]) {
      if (m[p][q].abs() < 1e-18) continue;
      final theta = (m[q][q] - m[p][p]) / (2 * m[p][q]);
      final t = (theta < 0 ? -1 : 1) / (theta.abs() + sqrt(theta * theta + 1));
      final c = 1 / sqrt(t * t + 1);
      final s = t * c;
      for (var k = 0; k < 3; k++) {
        final kp = m[k][p], kq = m[k][q];
        m[k][p] = c * kp - s * kq;
        m[k][q] = s * kp + c * kq;
      }
      for (var k = 0; k < 3; k++) {
        final pk = m[p][k], qk = m[q][k];
        m[p][k] = c * pk - s * qk;
        m[q][k] = s * pk + c * qk;
        final vp = vectors[k][p], vq = vectors[k][q];
        vectors[k][p] = c * vp - s * vq;
        vectors[k][q] = s * vp + c * vq;
      }
    }
  }
  var smallest = 0;
  for (var i = 1; i < 3; i++) {
    if (m[i][i] < m[smallest][smallest]) smallest = i;
  }
  final n = Vec3(
    vectors[0][smallest],
    vectors[1][smallest],
    vectors[2][smallest],
  );
  return n * (1 / n.length);
}

bool _crosses(List<(double, double)> ring) {
  double side((double, double) o, (double, double) a, (double, double) b) =>
      ((a.$1 - o.$1) * (b.$2 - o.$2) - (a.$2 - o.$2) * (b.$1 - o.$1)).sign;
  final n = ring.length;
  for (var i = 0; i < n; i++) {
    for (var j = i + 2; j < n; j++) {
      if (i == 0 && j == n - 1) continue;
      final a = ring[i], b = ring[i + 1];
      final c = ring[j], d = ring[(j + 1) % n];
      if (side(a, b, c) * side(a, b, d) < 0 &&
          side(c, d, a) * side(c, d, b) < 0) {
        return true;
      }
    }
  }
  return false;
}
