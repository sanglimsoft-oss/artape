import 'package:artape_core/artape_core.dart';
import 'package:test/test.dart';

void main() {
  test('metric lengths', () {
    expect(formatLength(1.2345, LengthUnit.centimeter), '123.5 cm');
    expect(formatLength(1.005, LengthUnit.meter), '1.01 m');
    expect(formatLength(0, LengthUnit.meter), '0.00 m');
  });

  test('inch fractions are reduced', () {
    const inch = metersPerInch;
    expect(formatLength(5.375 * inch, LengthUnit.inch), '5 3/8 in');
    expect(formatLength(0.5 * inch, LengthUnit.inch), '1/2 in');
    expect(formatLength(2 * inch, LengthUnit.inch), '2 in');
    // 1/16 is half an eighth and rounds up to 1/8.
    expect(
      formatLength(inch / 16, LengthUnit.inch, fraction: InchFraction.eighth),
      '1/8 in',
    );
  });

  test('rounding carries into feet', () {
    const inch = metersPerInch;
    expect(formatLength(63.5 * inch, LengthUnit.feetInches), '5 ft 3 1/2 in');
    expect(formatLength(11.99 * inch, LengthUnit.feetInches), '1 ft 0 in');
    expect(formatLength(3 * inch, LengthUnit.feetInches), '3 in');
  });

  test('areas', () {
    expect(formatArea(0.5, AreaUnit.squareCentimeter), '5000 cm²');
    expect(formatArea(2.5, AreaUnit.squareMeter), '2.50 m²');
    // 0.09290304 m² is exactly one square foot.
    expect(formatArea(0.09290304, AreaUnit.squareFoot), '1.00 ft²');
    expect(formatArea(0.09290304, AreaUnit.squareInch), '144.0 in²');
  });

  test('rejects negative and non-finite values', () {
    expect(() => formatLength(-1, LengthUnit.meter), throwsArgumentError);
    expect(
      () => formatArea(double.nan, AreaUnit.squareMeter),
      throwsArgumentError,
    );
  });
}
