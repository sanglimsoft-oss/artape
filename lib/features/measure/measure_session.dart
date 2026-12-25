import 'dart:math';

import 'package:artape_core/artape_core.dart';
import 'package:flutter/foundation.dart';

import 'ar_platform.dart';

/// The points being placed in the current camera session.
class MeasureSession extends ChangeNotifier {
  final _smoother = PointSmoother();
  final _points = <Vec3>[];
  final _spreads = <double>[];

  MeasurementKind _kind = MeasurementKind.length;
  bool _finished = false;
  ArFrame _frame = const ArFrame(tracking: false);
  PointEstimate? _estimate;

  MeasurementKind get kind => _kind;
  List<Vec3> get points => List.unmodifiable(_points);
  bool get finished => _finished;
  ArFrame get frame => _frame;

  /// Smoothed point under the reticle.
  Vec3? get target => _estimate?.point;
  bool get stable => _estimate?.stable ?? false;

  int get _minimum => switch (_kind) {
    MeasurementKind.length || MeasurementKind.path => 2,
    MeasurementKind.area => 4,
  };

  bool get canAdd => !_finished && target != null;
  bool get canUndo => _points.isNotEmpty;
  bool get canFinish =>
      !_finished && _kind == MeasurementKind.path && _points.length >= _minimum;
  bool get canClose => canFinish && _points.length >= 3;

  void update(ArFrame frame) {
    _frame = frame;
    final hit = frame.tracking ? frame.hit : null;
    if (hit == null) {
      _smoother.clear();
      _estimate = null;
    } else {
      // A large jump means the reticle moved to something else.
      final previous = _estimate;
      if (previous != null && hit.distanceTo(previous.point) > 0.05) {
        _smoother.clear();
      }
      _estimate = _smoother.add(hit);
    }
    notifyListeners();
  }

  void setKind(MeasurementKind kind) {
    if (kind == _kind) return;
    _kind = kind;
    clear();
  }

  void add() {
    final point = target;
    if (_finished || point == null) return;
    // Two taps on the same spot would only add an empty segment.
    if (_points.isNotEmpty && _points.last.distanceTo(point) < 0.002) return;
    _points.add(point);
    _spreads.add(_estimate!.spread);
    _finished =
        (_kind == MeasurementKind.length && _points.length == 2) ||
        (_kind == MeasurementKind.area && _points.length == 4);
    notifyListeners();
  }

  void finish() {
    if (!canFinish) return;
    _finished = true;
    notifyListeners();
  }

  /// Returns to the first point, which measures a perimeter.
  void close() {
    if (!canClose) return;
    _points.add(_points.first);
    _spreads.add(_spreads.first);
    _finished = true;
    notifyListeners();
  }

  void undo() {
    if (_points.isEmpty) return;
    _points.removeLast();
    _spreads.removeLast();
    _finished = false;
    notifyListeners();
  }

  void clear() {
    _points.clear();
    _spreads.clear();
    _finished = false;
    notifyListeners();
  }

  /// The finished measurement, or null while points are still missing.
  MeasurementRecord? toRecord({required String id, required DateTime now}) {
    if (!_finished) return null;
    double? error;
    if (_kind != MeasurementKind.area) {
      error = estimateError(
        pathLength(_points),
        startSpread: _spreads.first,
        endSpread: sqrt(
          _spreads.skip(1).fold(0.0, (sum, spread) => sum + spread * spread),
        ),
      );
    }
    return MeasurementRecord(
      id: id,
      kind: _kind,
      points: _points,
      createdAt: now,
      error: error,
    );
  }
}
