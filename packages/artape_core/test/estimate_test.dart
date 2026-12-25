import 'package:artape_core/artape_core.dart';
import 'package:test/test.dart';

void main() {
  test('distance share and floor', () {
    expect(estimateError(2), closeTo(0.02, 1e-12));
    expect(estimateError(0.1), closeTo(0.005, 1e-12));
  });

  test('spread adds in quadrature', () {
    // Random part 2 * 5 mm = 10 mm, systematic 10 mm.
    expect(
      estimateError(1, startSpread: 0.003, endSpread: 0.004),
      closeTo(0.0141421356, 1e-9),
    );
  });

  test('formats with plus-minus', () {
    expect(
      formatWithError(2, 0.02, LengthUnit.centimeter),
      '200.0 cm ± 2.0 cm',
    );
    expect(() => estimateError(-1), throwsArgumentError);
  });
}
