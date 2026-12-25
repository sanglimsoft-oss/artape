import 'package:artape_core/artape_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/providers.dart';
import 'strings.dart';

String unitLabel(LengthUnit unit) => switch (unit) {
  LengthUnit.centimeter => 'cm',
  LengthUnit.meter => 'm',
  LengthUnit.inch => 'inch',
  LengthUnit.feetInches => 'ft',
};

/// The value of a record in the chosen unit, with its estimated error.
String describeValue(MeasurementRecord record, Settings settings) {
  if (record.kind == MeasurementKind.area) {
    return formatArea(record.value, settings.areaUnit);
  }
  final error = record.error;
  return error == null
      ? formatLength(record.value, settings.unit)
      : formatWithError(record.value, error, settings.unit);
}

String kindLabel(BuildContext context, MeasurementKind kind) => switch (kind) {
  MeasurementKind.length => context.tr('Length', '길이'),
  MeasurementKind.path => context.tr('Path', '이어 재기'),
  MeasurementKind.area => context.tr('Area', '면적'),
};

/// App bar button that changes the unit everywhere.
class UnitMenu extends ConsumerWidget {
  const UnitMenu({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unit = ref.watch(settingsProvider.select((s) => s.unit));
    return PopupMenuButton<LengthUnit>(
      tooltip: context.tr('Unit', '단위'),
      initialValue: unit,
      onSelected: ref.read(settingsProvider.notifier).setUnit,
      itemBuilder: (_) => [
        for (final value in LengthUnit.values)
          PopupMenuItem(value: value, child: Text(unitLabel(value))),
      ],
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Text(
          unitLabel(unit),
          style: Theme.of(context).textTheme.titleMedium,
        ),
      ),
    );
  }
}
