/// Units a length can be shown in.
enum LengthUnit {
  /// Centimetres, one decimal.
  centimeter,

  /// Metres, two decimals.
  meter,

  /// Inches with a binary fraction.
  inch,

  /// Feet plus inches with a binary fraction.
  feetInches,
}

/// Units an area can be shown in.
enum AreaUnit {
  /// Square centimetres, no decimals.
  squareCentimeter,

  /// Square metres, two decimals.
  squareMeter,

  /// Square inches, one decimal.
  squareInch,

  /// Square feet, two decimals.
  squareFoot,
}

/// The smallest inch fraction to show.
enum InchFraction {
  /// Eighths of an inch.
  eighth(8),

  /// Sixteenths of an inch.
  sixteenth(16);

  const InchFraction(this.denominator);

  /// Parts per inch.
  final int denominator;
}

/// Metres in one inch, by definition.
const metersPerInch = 0.0254;

/// Formats a length given in metres, rounding halves up.
///
/// Fractions are reduced (`4/8` becomes `1/2`), and rounding carries into whole
/// inches and feet. Throws [ArgumentError] for negative or non-finite values.
String formatLength(
  double meters,
  LengthUnit unit, {
  InchFraction fraction = InchFraction.sixteenth,
}) {
  _check(meters);
  switch (unit) {
    case LengthUnit.centimeter:
      return '${_fixed(meters * 100, 1)} cm';
    case LengthUnit.meter:
      return '${_fixed(meters, 2)} m';
    case LengthUnit.inch:
    case LengthUnit.feetInches:
      final d = fraction.denominator;
      var parts = (meters / metersPerInch * d + 1e-9).round();
      var feet = 0;
      if (unit == LengthUnit.feetInches) {
        feet = parts ~/ (12 * d);
        parts %= 12 * d;
      }
      var numerator = parts % d;
      var denominator = d;
      while (numerator != 0 && numerator.isEven) {
        numerator ~/= 2;
        denominator ~/= 2;
      }
      final whole = parts ~/ d;
      final inches = numerator == 0
          ? '$whole in'
          : whole == 0
              ? '$numerator/$denominator in'
              : '$whole $numerator/$denominator in';
      return feet == 0 ? inches : '$feet ft $inches';
  }
}

/// Formats an area given in square metres, rounding halves up.
String formatArea(double squareMeters, AreaUnit unit) {
  _check(squareMeters);
  const squareInchesPerSquareMeter = 1 / (metersPerInch * metersPerInch);
  return switch (unit) {
    AreaUnit.squareCentimeter => '${_fixed(squareMeters * 10000, 0)} cm²',
    AreaUnit.squareMeter => '${_fixed(squareMeters, 2)} m²',
    AreaUnit.squareInch =>
      '${_fixed(squareMeters * squareInchesPerSquareMeter, 1)} in²',
    AreaUnit.squareFoot =>
      '${_fixed(squareMeters * squareInchesPerSquareMeter / 144, 2)} ft²',
  };
}

void _check(double value) {
  if (!(value >= 0 && value.isFinite)) {
    throw ArgumentError.value(value, 'value', 'must be finite and >= 0');
  }
}

/// The nudge makes values such as 1.005, stored slightly low, round up.
String _fixed(double value, int decimals) {
  var scale = 1;
  for (var i = 0; i < decimals; i++) {
    scale *= 10;
  }
  return ((value * scale + 1e-9).roundToDouble() / scale).toStringAsFixed(
    decimals,
  );
}
