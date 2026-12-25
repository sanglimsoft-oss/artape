import 'package:artape_core/artape_core.dart';
import 'package:test/test.dart';

void main() {
  test('metric ticks every millimetre', () {
    // 254 ppi is 10 pixels per millimetre.
    final ticks = rulerTicks(length: 100, pixelsPerInch: 254);
    expect(ticks, hasLength(11));
    expect(ticks[5].position, closeTo(50, 1e-9));
    expect(ticks[5].level, TickLevel.half);
    expect(ticks[10].value, 1);
    expect(ticks[10].level, TickLevel.major);
    expect(ticks[1].level, TickLevel.minor);
  });

  test('imperial ticks every sixteenth', () {
    final ticks = rulerTicks(
      length: 160,
      pixelsPerInch: 160,
      scale: RulerScale.imperial,
    );
    expect(ticks, hasLength(17));
    expect(
      [
        for (final i in [0, 1, 2, 4, 8]) ticks[i].level
      ],
      [
        TickLevel.major,
        TickLevel.minor,
        TickLevel.eighth,
        TickLevel.quarter,
        TickLevel.half,
      ],
    );
  });

  test('card calibration', () {
    expect(pixelsPerInchFromCard(856), closeTo(254, 1e-9));
    expect(
      pixelsPerInchFromCard(539.8, shortSide: true),
      closeTo(254, 1e-9),
    );
  });

  test('rejects invalid input', () {
    expect(
      () => rulerTicks(length: 10, pixelsPerInch: 0),
      throwsArgumentError,
    );
    expect(
      () => rulerTicks(length: -1, pixelsPerInch: 160),
      throwsArgumentError,
    );
    expect(() => pixelsPerInchFromCard(0), throwsArgumentError);
  });
}
