import 'units.dart';

/// Width of an ID-1 bank or ID card in millimetres.
const cardWidthMm = 85.60;

/// Height of an ID-1 bank or ID card in millimetres.
const cardHeightMm = 53.98;

/// Which scale the screen ruler shows.
enum RulerScale {
  /// A tick every millimetre.
  metric,

  /// A tick every sixteenth of an inch.
  imperial,
}

/// Visual importance of a tick.
enum TickLevel {
  /// Whole centimetre or inch.
  major,

  /// Half centimetre or half inch.
  half,

  /// Quarter inch.
  quarter,

  /// Eighth of an inch.
  eighth,

  /// Millimetre or sixteenth of an inch.
  minor,
}

/// One mark on the screen ruler.
final class RulerTick {
  /// Creates a tick.
  const RulerTick(this.position, this.value, this.level);

  /// Distance from zero, in the same pixels as the ppi.
  final double position;

  /// Value in centimetres or inches.
  final double value;

  /// Visual importance.
  final TickLevel level;
}

/// Ticks from 0 up to [length] pixels.
///
/// [pixelsPerInch] must use the same kind of pixel (physical or logical) as
/// [length].
List<RulerTick> rulerTicks({
  required double length,
  required double pixelsPerInch,
  RulerScale scale = RulerScale.metric,
}) {
  if (!(pixelsPerInch > 0 && pixelsPerInch.isFinite)) {
    throw ArgumentError.value(pixelsPerInch, 'pixelsPerInch');
  }
  if (!(length >= 0 && length.isFinite)) {
    throw ArgumentError.value(length, 'length');
  }
  final metric = scale == RulerScale.metric;
  final step = metric ? pixelsPerInch / 25.4 : pixelsPerInch / 16;
  final count = length / step + 1e-9;
  if (count > 100000) throw ArgumentError('Too many ticks.');
  return [
    for (var i = 0; i <= count.floor(); i++)
      RulerTick(
        i * step,
        metric ? i / 10 : i / 16,
        metric ? _metricLevel(i) : _imperialLevel(i),
      ),
  ];
}

TickLevel _metricLevel(int i) => i % 10 == 0
    ? TickLevel.major
    : i % 5 == 0
        ? TickLevel.half
        : TickLevel.minor;

TickLevel _imperialLevel(int i) => i % 16 == 0
    ? TickLevel.major
    : i % 8 == 0
        ? TickLevel.half
        : i % 4 == 0
            ? TickLevel.quarter
            : i % 2 == 0
                ? TickLevel.eighth
                : TickLevel.minor;

/// The screen's ppi from the on-screen size of a card held against it.
///
/// [pixels] is the length matched to the card's long side, or to its short
/// side when [shortSide] is true.
double pixelsPerInchFromCard(double pixels, {bool shortSide = false}) {
  if (!(pixels > 0 && pixels.isFinite)) {
    throw ArgumentError.value(pixels, 'pixels');
  }
  final inches =
      (shortSide ? cardHeightMm : cardWidthMm) / (metersPerInch * 1000);
  return pixels / inches;
}
