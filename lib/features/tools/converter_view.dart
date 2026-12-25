import 'package:artape_core/artape_core.dart';
import 'package:flutter/material.dart';

import '../../core/strings.dart';
import '../../core/units_ui.dart';

const _meters = {
  LengthUnit.centimeter: 0.01,
  LengthUnit.meter: 1.0,
  LengthUnit.inch: metersPerInch,
  LengthUnit.feetInches: metersPerInch * 12,
};

/// Metres for what the user typed, or null when it is not a usable length.
double? parseLength(String text, LengthUnit unit) {
  final value = double.tryParse(text.trim().replaceAll(',', '.'));
  if (value == null || !value.isFinite || value < 0 || value > 1e9) return null;
  return value * _meters[unit]!;
}

class ConverterView extends StatefulWidget {
  const ConverterView({super.key});

  @override
  State<ConverterView> createState() => _ConverterViewState();
}

class _ConverterViewState extends State<ConverterView> {
  final _input = TextEditingController(text: '100');
  LengthUnit _from = LengthUnit.centimeter;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final meters = parseLength(_input.text, _from);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        TextField(
          controller: _input,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            labelText: context.tr('Value', '값'),
            suffixText: unitLabel(_from),
            errorText: meters == null
                ? context.tr('Enter a number of 0 or more.', '0 이상의 숫자를 입력하세요.')
                : null,
            errorMaxLines: 2,
            border: const OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        SegmentedButton<LengthUnit>(
          showSelectedIcon: false,
          segments: [
            for (final unit in LengthUnit.values)
              ButtonSegment(value: unit, label: Text(unitLabel(unit))),
          ],
          selected: {_from},
          onSelectionChanged: (s) => setState(() => _from = s.single),
        ),
        const SizedBox(height: 12),
        if (meters != null)
          for (final unit in LengthUnit.values)
            ListTile(
              title: Text(unitLabel(unit)),
              trailing: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 220),
                child: Text(
                  formatLength(meters, unit),
                  textAlign: TextAlign.end,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ),
      ],
    );
  }
}
