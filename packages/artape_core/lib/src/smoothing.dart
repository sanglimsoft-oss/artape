import 'dart:collection';
import 'dart:math';

import 'vector.dart';

/// Median of [values]; the mean of the two middle ones for an even count.
double median(List<double> values) {
  if (values.isEmpty) throw ArgumentError.value(values, 'values', 'is empty');
  final sorted = List.of(values)..sort();
  final mid = sorted.length ~/ 2;
  return sorted.length.isOdd
      ? sorted[mid]
      : (sorted[mid - 1] + sorted[mid]) / 2;
}

/// Component-wise median of [points].
Vec3 medianPoint(List<Vec3> points) => Vec3(
      median([for (final p in points) p.x]),
      median([for (final p in points) p.y]),
      median([for (final p in points) p.z]),
    );

/// A steadied position computed from recent samples.
final class PointEstimate {
  /// Creates an estimate.
  const PointEstimate({
    required this.point,
    required this.spread,
    required this.used,
    required this.rejected,
    required this.stable,
  });

  /// Median of the samples that were kept, in metres.
  final Vec3 point;

  /// Root-mean-square distance of the kept samples from [point], in metres.
  final double spread;

  /// Number of samples kept.
  final int used;

  /// Number of outliers dropped.
  final int rejected;

  /// Whether the reading is steady enough to place a point.
  final bool stable;
}

/// Keeps the latest samples of a tracked point and filters out hand shake.
class PointSmoother {
  /// Creates a smoother.
  ///
  /// A sample is an outlier when its distance from the median exceeds
  /// [outlierFactor] scaled median deviations, but never when it is within
  /// [outlierFloor] metres. The reading is stable once [minSamples] are kept,
  /// their spread is at most [maxSpread] metres, the newest sample is not an
  /// outlier and at most a fifth of the window was rejected.
  PointSmoother({
    this.capacity = 15,
    this.minSamples = 8,
    this.maxSpread = 0.005,
    this.outlierFactor = 3,
    this.outlierFloor = 0.005,
  }) {
    if (minSamples < 1 || capacity < minSamples) {
      throw ArgumentError('Need 1 <= minSamples <= capacity.');
    }
    if (!(maxSpread >= 0 && outlierFactor > 0 && outlierFloor >= 0)) {
      throw ArgumentError('Thresholds must not be negative.');
    }
  }

  /// Number of samples remembered.
  final int capacity;

  /// Samples needed before a reading can be stable.
  final int minSamples;

  /// Largest spread of a stable reading, in metres.
  final double maxSpread;

  /// Outlier cut-off in scaled median absolute deviations.
  final double outlierFactor;

  /// Distance below which nothing is an outlier, in metres.
  final double outlierFloor;

  final _samples = Queue<Vec3>();

  /// Forgets all samples.
  void clear() => _samples.clear();

  /// Adds a sample and returns the updated estimate.
  PointEstimate add(Vec3 sample) {
    if (!sample.isFinite) throw ArgumentError.value(sample, 'sample');
    _samples.add(sample);
    if (_samples.length > capacity) _samples.removeFirst();

    final all = _samples.toList();
    final centre = medianPoint(all);
    final distances = [for (final p in all) p.distanceTo(centre)];
    // 1.4826 turns a median absolute deviation into a standard deviation for
    // normally distributed noise.
    final cutOff = max(
      outlierFactor * 1.4826 * median(distances),
      outlierFloor,
    );
    var kept = [
      for (var i = 0; i < all.length; i++)
        if (distances[i] <= cutOff) all[i],
    ];
    // Two far-apart clusters can leave the median point between them.
    if (kept.isEmpty) kept = all;
    final point = medianPoint(kept);
    final spread = sqrt(
      kept.fold(0.0, (sum, p) => sum + pow(p.distanceTo(point), 2)) /
          kept.length,
    );
    final rejected = all.length - kept.length;
    return PointEstimate(
      point: point,
      spread: spread,
      used: kept.length,
      rejected: rejected,
      stable: kept.length >= minSamples &&
          spread <= maxSpread &&
          distances.last <= cutOff &&
          rejected * 5 <= all.length,
    );
  }
}
