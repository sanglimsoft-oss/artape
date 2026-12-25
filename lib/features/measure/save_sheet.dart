import 'dart:typed_data';

import 'package:artape_core/artape_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/strings.dart';
import '../../core/units_ui.dart';
import '../../data/providers.dart';

/// Names a finished measurement and saves it. Returns true once saved.
class SaveSheet extends ConsumerStatefulWidget {
  const SaveSheet({super.key, required this.record, this.photo});

  final MeasurementRecord record;
  final Uint8List? photo;

  @override
  ConsumerState<SaveSheet> createState() => _SaveSheetState();
}

class _SaveSheetState extends ConsumerState<SaveSheet> {
  final _name = TextEditingController();
  bool _saving = false;
  bool _failed = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    final navigator = Navigator.of(context);
    final route = ModalRoute.of(context);
    try {
      await ref
          .read(recordsProvider.notifier)
          .add(
            widget.record.copyWith(label: _name.text.trim()),
            photo: widget.photo,
          );
    } on Exception {
      if (mounted) {
        setState(() {
          _saving = false;
          _failed = true;
        });
      }
      return;
    }
    // A sheet swiped away meanwhile must not pop the page below it.
    if (mounted && (route?.isCurrent ?? false)) navigator.pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final settings = ref.watch(settingsProvider);
    final photo = widget.photo;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            kindLabel(context, widget.record.kind),
            style: theme.textTheme.labelLarge,
          ),
          Text(
            describeValue(widget.record, settings),
            style: theme.textTheme.headlineMedium,
          ),
          const SizedBox(height: 12),
          if (photo != null) ...[
            Image.memory(photo, height: 160, fit: BoxFit.contain),
            const SizedBox(height: 12),
          ],
          TextField(
            controller: _name,
            maxLength: 60,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _save(),
            decoration: InputDecoration(
              labelText: context.tr('Name', '이름'),
              border: const OutlineInputBorder(),
            ),
          ),
          Text(context.accuracyNotice, style: theme.textTheme.bodySmall),
          if (_failed)
            Text(
              context.tr('Could not save. Try again.', '저장하지 못했습니다. 다시 시도하세요.'),
              style: TextStyle(color: theme.colorScheme.error),
            ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: Text(context.tr('Save', '저장')),
          ),
        ],
      ),
    );
  }
}
