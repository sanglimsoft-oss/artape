import 'dart:math';

import 'units.dart';

/// The expected error of a length, in metres.
///
/// This is a heuristic estimate, not a calibrated accuracy figure: a fixed
/// floor or a share of the distance for tracking error, combined in quadrature
/// with twice the sample spread at both ends.
double estimateError(
  double distance, {
  double startSpread = 0,
  double endSpread = 0,
  double relativeError = 0.01,
  double floor = 0.005,
}) {
  for (final v in [distance, startSpread, endSpread, relativeError, floor]) {
    if (!(v >= 0 && v.isFinite)) {
      throw ArgumentError.value(v, 'value', 'must be finite and >= 0');
    }
  }
  final systematic = max(floor, distance * relativeError);
  final random = 2 * sqrt(startSpread * startSpread + endSpread * endSpread);
  return sqrt(systematic * systematic + random * random);
}

/// Formats a length with its error, such as `200.0 cm ± 2.0 cm`.
String formatWithError(
  double meters,
  double error,
  LengthUnit unit, {
  InchFraction fraction = InchFraction.sixteenth,
}) =>
    '${formatLength(meters, unit, fraction: fraction)} ± '
    '${formatLength(error, unit, fraction: fraction)}';
