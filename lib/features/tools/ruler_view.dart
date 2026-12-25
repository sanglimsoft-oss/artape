import 'dart:math';

import 'package:artape_core/artape_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/strings.dart';
import '../../data/providers.dart';

/// Logical pixels per inch before calibration; only an approximation.
double get defaultPixelsPerInch =>
    defaultTargetPlatform == TargetPlatform.iOS ? 163 : 160;

class RulerView extends ConsumerStatefulWidget {
  const RulerView({super.key});

  @override
  ConsumerState<RulerView> createState() => _RulerViewState();
}

class _RulerViewState extends ConsumerState<RulerView> {
  RulerScale _scale = RulerScale.metric;
  double _marker = 200;

  /// Width of the card outline while calibrating, otherwise null.
  double? _card;

  @override
  Widget build(BuildContext context) {
    final saved = ref.watch(settingsProvider.select((s) => s.pixelsPerInch));
    final ppi = saved ?? defaultPixelsPerInch;
    return _card == null
        ? _ruler(context, ppi, saved != null)
        : _calibration(context);
  }

  Widget _ruler(BuildContext context, double ppi, bool calibrated) {
    final color = Theme.of(context).colorScheme.onSurface;
    return LayoutBuilder(
      builder: (context, constraints) {
        final height = constraints.maxHeight;
        final marker = _marker.clamp(0.0, height);
        final meters = marker / ppi * metersPerInch;
        final reading = _scale == RulerScale.metric
            ? formatLength(meters, LengthUnit.centimeter)
            : formatLength(meters, LengthUnit.inch);
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onVerticalDragUpdate: (d) =>
              setState(() => _marker = d.localPosition.dy.clamp(0.0, height)),
          onTapDown: (d) => setState(() => _marker = d.localPosition.dy),
          child: Stack(
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: _RulerPainter(
                    ticks: rulerTicks(
                      length: height,
                      pixelsPerInch: ppi,
                      scale: _scale,
                    ),
                    marker: marker,
                    color: color,
                    accent: Theme.of(context).colorScheme.primary,
                  ),
                ),
              ),
              Positioned(
                left: 96,
                right: 12,
                top: 12,
                bottom: 12,
                child: Align(
                  alignment: Alignment.topRight,
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          reading,
                          style: Theme.of(context).textTheme.headlineMedium,
                        ),
                        const SizedBox(height: 12),
                        SegmentedButton<RulerScale>(
                          showSelectedIcon: false,
                          segments: const [
                            ButtonSegment(
                              value: RulerScale.metric,
                              label: Text('cm'),
                            ),
                            ButtonSegment(
                              value: RulerScale.imperial,
                              label: Text('inch'),
                            ),
                          ],
                          selected: {_scale},
                          onSelectionChanged: (s) =>
                              setState(() => _scale = s.single),
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton(
                          onPressed: () =>
                              setState(() => _card = ppi * cardHeightMm / 25.4),
                          child: Text(context.tr('Calibrate', '보정')),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          calibrated
                              ? context.tr(
                                  'Calibrated with a card.',
                                  '카드로 보정했습니다.',
                                )
                              : context.tr(
                                  'Approximate until calibrated.',
                                  '보정 전에는 대략의 값입니다.',
                                ),
                          textAlign: TextAlign.end,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _calibration(BuildContext context) {
    final theme = Theme.of(context);
    final settings = ref.read(settingsProvider.notifier);
    return LayoutBuilder(
      builder: (context, constraints) {
        final widest = max(100.0, constraints.maxWidth - 8);
        final narrowest = min(160.0, widest);
        final width = _card!.clamp(narrowest, widest);
        return SingleChildScrollView(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  context.tr(
                    'Hold the short edge of a bank or ID card against the box '
                        'and match the widths.',
                    '은행 카드나 신분증의 짧은 변을 상자에 대고 너비를 맞추세요.',
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: 12),
              Container(
                width: width,
                height: 160,
                decoration: BoxDecoration(
                  border: Border.all(color: theme.colorScheme.primary),
                ),
              ),
              Slider(
                value: width,
                min: narrowest,
                max: widest,
                onChanged: (v) => setState(() => _card = v),
              ),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                children: [
                  IconButton(
                    tooltip: context.tr('Narrower', '좁게'),
                    icon: const Icon(Icons.remove),
                    onPressed: () => setState(() => _card = width - 0.5),
                  ),
                  IconButton(
                    tooltip: context.tr('Wider', '넓게'),
                    icon: const Icon(Icons.add),
                    onPressed: () => setState(() => _card = width + 0.5),
                  ),
                  TextButton(
                    onPressed: () {
                      settings.setPixelsPerInch(null);
                      setState(() => _card = null);
                    },
                    child: Text(context.tr('Reset', '초기화')),
                  ),
                  FilledButton(
                    onPressed: () {
                      settings.setPixelsPerInch(
                        pixelsPerInchFromCard(width, shortSide: true),
                      );
                      setState(() => _card = null);
                    },
                    child: Text(context.tr('Done', '완료')),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _RulerPainter extends CustomPainter {
  _RulerPainter({
    required this.ticks,
    required this.marker,
    required this.color,
    required this.accent,
  });

  final List<RulerTick> ticks;
  final double marker;
  final Color color;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1;
    for (final tick in ticks) {
      final length = switch (tick.level) {
        TickLevel.major => 44.0,
        TickLevel.half => 30.0,
        TickLevel.quarter => 22.0,
        TickLevel.eighth => 16.0,
        TickLevel.minor => 10.0,
      };
      canvas.drawLine(
        Offset(0, tick.position),
        Offset(length, tick.position),
        paint,
      );
      if (tick.level == TickLevel.major && tick.value > 0) {
        final text = TextPainter(
          text: TextSpan(
            text: '${tick.value.round()}',
            style: TextStyle(color: color, fontFamily: 'Roboto', fontSize: 14),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        text.paint(canvas, Offset(50, tick.position - text.height / 2));
        text.dispose();
      }
    }
    canvas.drawLine(
      Offset(0, marker),
      Offset(size.width, marker),
      Paint()
        ..color = accent
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(_RulerPainter old) =>
      old.marker != marker ||
      old.color != color ||
      old.ticks.length != ticks.length ||
      (ticks.length > 1 && old.ticks[1].position != ticks[1].position);
}
