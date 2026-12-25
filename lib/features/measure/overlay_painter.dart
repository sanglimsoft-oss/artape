import 'package:artape_core/artape_core.dart';
import 'package:flutter/material.dart';

import '../../data/providers.dart';
import 'projection.dart';

const measureColor = Color(0xFFFFC233);

/// Draws the placed points, lines and their values over the camera image.
class OverlayPainter extends CustomPainter {
  OverlayPainter({
    required this.points,
    required this.kind,
    required this.settings,
    required this.matrix,
    this.liveTarget,
    this.scale = 1,
  });

  final List<Vec3> points;
  final MeasurementKind kind;
  final Settings settings;
  final List<double>? matrix;

  /// Point under the reticle, joined to the last placed point.
  final Vec3? liveTarget;

  /// Enlarges strokes and text when painting onto a photo.
  final double scale;

  @override
  void paint(Canvas canvas, Size size) {
    final m = matrix;
    if (m == null || points.isEmpty) return;
    final line = Paint()
      ..color = measureColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3 * scale
      ..strokeCap = StrokeCap.round;
    final chain = [...points, ?liveTarget];
    final outline = [
      for (var i = 1; i < chain.length; i++) (chain[i - 1], chain[i]),
      if (kind == MeasurementKind.area && chain.length > 2)
        (chain.last, chain.first),
    ];

    if (kind == MeasurementKind.area && chain.length > 2) {
      final screen = [for (final p in chain) projectPoint(p, m, size)];
      if (!screen.contains(null)) {
        canvas.drawPath(
          Path()..addPolygon(screen.cast<Offset>(), true),
          Paint()..color = measureColor.withValues(alpha: 0.25),
        );
      }
    }
    for (final (a, b) in outline) {
      final segment = projectSegment(a, b, m, size);
      if (segment == null) continue;
      final (start, end) = segment;
      canvas.drawLine(start, end, line);
      _label(
        canvas,
        formatLength(a.distanceTo(b), settings.unit),
        (start + end) / 2,
      );
    }
    for (final p in points) {
      final at = projectPoint(p, m, size);
      if (at == null) continue;
      canvas.drawCircle(at, 7 * scale, Paint()..color = Colors.black87);
      canvas.drawCircle(at, 4.5 * scale, Paint()..color = measureColor);
    }
    if (kind == MeasurementKind.area && chain.length > 2) {
      final centre =
          chain.reduce((a, b) => a + b) * (1 / chain.length.toDouble());
      final at = projectPoint(centre, m, size);
      if (at != null) {
        _label(
          canvas,
          formatArea(polygonArea(chain).area, settings.areaUnit),
          at,
        );
      }
    }
  }

  void _label(Canvas canvas, String text, Offset centre) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: Colors.white,
          fontSize: 14 * scale,
          fontWeight: FontWeight.w700,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final box = Rect.fromCenter(
      center: centre,
      width: painter.width + 12 * scale,
      height: painter.height + 6 * scale,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(box, Radius.circular(4 * scale)),
      Paint()..color = Colors.black87,
    );
    painter.paint(
      canvas,
      centre - Offset(painter.width / 2, painter.height / 2),
    );
    painter.dispose();
  }

  @override
  bool shouldRepaint(OverlayPainter oldDelegate) => true;
}
