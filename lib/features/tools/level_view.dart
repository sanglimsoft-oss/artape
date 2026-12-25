import 'dart:async';

import 'package:artape_core/artape_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sensors_plus/sensors_plus.dart';

import '../../core/strings.dart';
import '../../data/providers.dart';

/// Accelerometer readings, including gravity.
final accelerationProvider = Provider<Stream<Vec3> Function()>(
  (ref) =>
      () =>
          accelerometerEventStream(samplingPeriod: SensorInterval.uiInterval)
              .map((e) => Vec3(e.x, e.y, e.z)),
);

class LevelView extends ConsumerStatefulWidget {
  const LevelView({super.key});

  @override
  ConsumerState<LevelView> createState() => _LevelViewState();
}

class _LevelViewState extends ConsumerState<LevelView> {
  final _filter = LowPassFilter();
  StreamSubscription<Vec3>? _subscription;
  LevelReading? _raw;
  bool _missing = false;

  @override
  void initState() {
    super.initState();
    _subscription = ref.read(accelerationProvider)().listen((sample) {
      if (!sample.isFinite || sample.length < 1) return;
      final smooth = _filter.add(sample);
      if (smooth.length > 0) {
        setState(() => _raw = LevelReading.fromAcceleration(smooth));
      }
    }, onError: (Object _) => setState(() => _missing = true));
  }

  @override
  void dispose() {
    unawaited(_subscription?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final raw = _raw;
    if (_missing || raw == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(
            _missing
                ? context.tr(
                    'This device has no motion sensor.',
                    '이 기기에는 동작 센서가 없습니다.',
                  )
                : context.tr('Waiting for the sensor…', '센서를 기다리는 중…'),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    final calibration = ref.watch(settingsProvider.select((s) => s.level));
    final reading = calibration.apply(raw);
    // Held up, the phone checks an edge; lying down, it checks a surface.
    final upright = raw.inclination > 45 && raw.inclination < 135;
    // Distance from the nearest quarter turn, for portrait or landscape.
    final angle = upright
        ? reading.roll - (reading.roll / 90).round() * 90
        : reading.inclination > 90
        ? 180 - reading.inclination
        : reading.inclination;
    final level = angle.abs() < 0.5;
    final theme = Theme.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          Text(
            '${angle.abs().toStringAsFixed(1)}°',
            style: theme.textTheme.displayMedium?.copyWith(
              color: level ? theme.colorScheme.primary : null,
            ),
          ),
          Text(
            upright
                ? context.tr('Edge (phone upright)', '기울기 (세워 든 상태)')
                : context.tr('Surface (phone flat)', '표면 (눕힌 상태)'),
          ),
          const SizedBox(height: 16),
          SizedBox.square(
            dimension: 220,
            child: CustomPaint(
              painter: _LevelPainter(
                upright: upright,
                tiltX: reading.tiltX,
                tiltY: reading.tiltY,
                roll: angle,
                line: theme.colorScheme.outline,
                accent: level
                    ? theme.colorScheme.primary
                    : theme.colorScheme.onSurface,
              ),
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            children: [
              FilledButton(
                onPressed: () => ref
                    .read(settingsProvider.notifier)
                    .setLevel(
                      upright
                          ? LevelCalibration.upright(raw, previous: calibration)
                          : LevelCalibration.flat(raw, previous: calibration),
                    ),
                child: Text(context.tr('Set as zero', '0점 맞추기')),
              ),
              TextButton(
                onPressed: () => ref
                    .read(settingsProvider.notifier)
                    .setLevel(const LevelCalibration()),
                child: Text(context.tr('Reset', '초기화')),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LevelPainter extends CustomPainter {
  _LevelPainter({
    required this.upright,
    required this.tiltX,
    required this.tiltY,
    required this.roll,
    required this.line,
    required this.accent,
  });

  final bool upright;
  final double tiltX;
  final double tiltY;
  final double roll;
  final Color line;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    final radius = size.shortestSide / 2;
    final guide = Paint()
      ..color = line
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    canvas.drawCircle(centre, radius - 1, guide);
    if (upright) {
      canvas.drawLine(
        centre - Offset(radius, 0),
        centre + Offset(radius, 0),
        guide,
      );
      canvas.save();
      canvas.translate(centre.dx, centre.dy);
      // Turning against the roll keeps the line horizontal in the world.
      canvas.rotate(roll * 3.141592653589793 / 180);
      canvas.drawLine(
        Offset(-radius + 8, 0),
        Offset(radius - 8, 0),
        Paint()
          ..color = accent
          ..strokeWidth = 5,
      );
      canvas.restore();
    } else {
      canvas.drawCircle(centre, 24, guide);
      // The bubble rises to the higher side; full travel is 30 degrees.
      var offset = Offset(tiltX, -tiltY) / 30 * (radius - 20);
      if (offset.distance > radius - 20) {
        offset = offset / offset.distance * (radius - 20);
      }
      canvas.drawCircle(centre + offset, 18, Paint()..color = accent);
    }
  }

  @override
  bool shouldRepaint(_LevelPainter old) => true;
}
