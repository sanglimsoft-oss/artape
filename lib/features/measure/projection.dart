import 'dart:ui';

import 'package:artape_core/artape_core.dart';

const _nearW = 0.01;

(double, double, double) _clip(Vec3 p, List<double> m) => (
  m[0] * p.x + m[4] * p.y + m[8] * p.z + m[12],
  m[1] * p.x + m[5] * p.y + m[9] * p.z + m[13],
  m[3] * p.x + m[7] * p.y + m[11] * p.z + m[15],
);

Offset _screen((double, double, double) c, Size size) => Offset(
  (c.$1 / c.$3 + 1) / 2 * size.width,
  (1 - c.$2 / c.$3) / 2 * size.height,
);

/// Screen position of a world point, or null when it is behind the camera.
Offset? projectPoint(Vec3 p, List<double> matrix, Size size) {
  final c = _clip(p, matrix);
  return c.$3 < _nearW ? null : _screen(c, size);
}

/// Screen segment of a world segment, cut where it passes behind the camera.
(Offset, Offset)? projectSegment(
  Vec3 a,
  Vec3 b,
  List<double> matrix,
  Size size,
) {
  var ca = _clip(a, matrix);
  var cb = _clip(b, matrix);
  if (ca.$3 < _nearW && cb.$3 < _nearW) return null;
  (double, double, double) cut(
    (double, double, double) from,
    (double, double, double) to,
  ) {
    final t = (_nearW - from.$3) / (to.$3 - from.$3);
    return (
      from.$1 + (to.$1 - from.$1) * t,
      from.$2 + (to.$2 - from.$2) * t,
      _nearW,
    );
  }

  if (ca.$3 < _nearW) ca = cut(ca, cb);
  if (cb.$3 < _nearW) cb = cut(cb, ca);
  return (_screen(ca, size), _screen(cb, size));
}
