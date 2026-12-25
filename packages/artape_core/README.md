# artape_core

Core logic of the SanglimSoft AR Tape Measure app, in pure Dart with no dependencies.

- Distance, chained segments, perimeter and angles between 3D points
- Polygon area on a best-fit plane, with how far the points are from flat
- cm, m, inch fractions (1/8, 1/16), feet and inches, and area units
- Median and outlier filtering with a stability flag for hand-held aiming
- An estimated `±` range for a measured length
- Screen ruler ticks with card calibration, and a spirit level with zeroing
- Measurement records as JSON

```dart
import 'package:artape_core/artape_core.dart';

void main() {
  const start = Vec3(0, 0, 0);
  const end = Vec3(1.2, 0, 0.5);
  final meters = start.distanceTo(end);
  final error = estimateError(meters);
  print(formatWithError(meters, error, LengthUnit.centimeter));
}
```

## Rounding

Halves round up. cm has 1 decimal, m 2, cm² 0, m² 2, in² 1 and ft² 2. Inch values round to the chosen fraction.

## Limits

- The `±` range is a heuristic estimate, not a measured or certified accuracy. Do not rely on it where precision matters.
- 3D points come from your AR framework; its tracking errors are not corrected here.
- The area of a non-flat outline is that of its projection, and a self-crossing outline is flagged, not fixed.
- The screen ruler is only as accurate as the ppi you give it; calibrate with a card.
- The level assumes the only acceleration is gravity.

## License

Apache-2.0. The SanglimSoft name, app names and icons are not included; see `NOTICE`.
