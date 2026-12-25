# AR Tape Measure

Open-source app by SanglimSoft for iOS and Android. 한국어 이름: AR 줄자

Point the camera at a surface, place points and read the distance between them.
No account, no ads, no server: everything stays on the device. English and Korean.

Readings are for reference only. Measure with a real tool before building or
cutting.

| Records | Ruler | Level |
|---|---|---|
| <img src="docs/records.png" width="240" alt="Saved measurements"> | <img src="docs/ruler.png" width="240" alt="Ruler along the edge of the screen"> | <img src="docs/level.png" width="240" alt="Spirit level"> |

## Features

- Length between two points, chains of points (with an optional closed loop for
  a perimeter) and the area of four corners
- cm, m, inch and feet
- Saved measurements with a name and a photo; share as photo and text, or export the whole list as CSV
- Screen ruler (calibrate it with a bank or ID card), spirit level and unit
  converter, also on devices without AR

## Layout

- `lib/` — the Flutter app
- `packages/artape_core/` — units, geometry, smoothing, ruler and level logic in
  pure Dart
- `ios/Runner/AppDelegate.swift` — ARKit camera view
- `android/app/src/main/kotlin/` — ARCore camera view

The native views only draw the camera and report the surface point under the
centre of the screen with the camera matrix. Flutter draws points and lines.

## Build

Flutter 3.47 or newer. iOS 15.0 or newer; Android 7.0 or newer. AR measuring
needs an ARKit device or an [ARCore device](https://developers.google.com/ar/devices),
so it does not work in simulators.

```sh
flutter pub get
flutter run
flutter test
(cd packages/artape_core && dart test)
```

On Android the app depends on the ARCore SDK, which is provided under the
[ARCore Additional Terms of Service](https://developers.google.com/ar/develop/terms).

## License

Apache-2.0. The SanglimSoft name, the app name and the icons are not included; see `NOTICE`.
