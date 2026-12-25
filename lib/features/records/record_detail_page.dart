import 'dart:async';

import 'package:artape_core/artape_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/strings.dart';
import '../../core/units_ui.dart';
import '../../data/providers.dart';
import 'records_page.dart';
import 'share.dart';

class RecordDetailPage extends ConsumerWidget {
  const RecordDetailPage({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final item = ref
        .watch(recordsProvider)
        .value
        ?.where((e) => e.record.id == id)
        .firstOrNull;
    if (item == null) return Scaffold(appBar: AppBar());
    final record = item.record;
    final title = record.label.isEmpty
        ? kindLabel(context, record.kind)
        : record.label;
    final segments = segmentLengths(
      record.points,
      closed: record.kind == MeasurementKind.area,
    );
    final theme = Theme.of(context);
    final material = MaterialLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(title, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            tooltip: context.tr('Rename', '이름 바꾸기'),
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => _rename(context, ref, record),
          ),
          IconButton(
            tooltip: context.tr('Delete', '삭제'),
            icon: const Icon(Icons.delete_outline),
            onPressed: () => _delete(context, ref),
          ),
          Builder(
            builder: (button) => IconButton(
              tooltip: context.tr('Share', '공유'),
              icon: const Icon(Icons.share_outlined),
              onPressed: () => _share(button, ref, item, title),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (item.photo != null) ...[
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 360),
              child: InteractiveViewer(child: StoredPhoto(name: item.photo)),
            ),
            const SizedBox(height: 16),
          ],
          Text(
            describeValue(record, settings),
            style: theme.textTheme.headlineMedium,
          ),
          Text(
            '${kindLabel(context, record.kind)} · '
            '${material.formatMediumDate(record.createdAt)} '
            '${material.formatTimeOfDay(TimeOfDay.fromDateTime(record.createdAt))}',
          ),
          const SizedBox(height: 16),
          for (var i = 0; i < segments.length; i++)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text('${context.tr('Segment', '구간')} ${i + 1}'),
              trailing: Text(formatLength(segments[i], settings.unit)),
            ),
          const SizedBox(height: 8),
          Text(context.accuracyNotice, style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }

  Future<void> _rename(
    BuildContext context,
    WidgetRef ref,
    MeasurementRecord record,
  ) async {
    final records = ref.read(recordsProvider.notifier);
    var text = record.label;
    final label = await showDialog<String>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(context.tr('Rename', '이름 바꾸기')),
        content: TextFormField(
          initialValue: text,
          autofocus: true,
          maxLength: 60,
          onChanged: (value) => text = value,
          onFieldSubmitted: (value) => Navigator.pop(dialog, value),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: Text(context.tr('Cancel', '취소')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, text),
            child: Text(context.tr('Save', '저장')),
          ),
        ],
      ),
    );
    if (label == null || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final failed = context.tr(
      'Could not save. Try again.',
      '저장하지 못했습니다. 다시 시도하세요.',
    );
    try {
      await records.rename(record.id, label.trim());
    } on Exception {
      messenger.showSnackBar(SnackBar(content: Text(failed)));
    }
  }

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final records = ref.read(recordsProvider.notifier);
    final navigator = Navigator.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(context.tr('Delete this record?', '이 기록을 삭제할까요?')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: Text(context.tr('Cancel', '취소')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(context.tr('Delete', '삭제')),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final failed = context.tr('Could not delete.', '삭제하지 못했습니다.');
    navigator.pop();
    try {
      await records.remove(id);
    } on Exception {
      messenger.showSnackBar(SnackBar(content: Text(failed)));
    }
  }

  Future<void> _share(
    BuildContext button,
    WidgetRef ref,
    SavedMeasurement item,
    String title,
  ) async {
    // iPad anchors the share sheet to the button.
    final box = button.findRenderObject() as RenderBox?;
    final origin = box == null
        ? null
        : box.localToGlobal(Offset.zero) & box.size;
    final text =
        '$title: ${describeValue(item.record, ref.read(settingsProvider))}\n'
        '${button.accuracyNotice}';
    final messenger = ScaffoldMessenger.of(button);
    final failed = button.tr('Could not share.', '공유하지 못했습니다.');
    final share = ref.read(shareProvider);
    final store = ref.read(storeProvider);
    try {
      final photo = item.photo;
      await share(
        text,
        photo == null ? null : await store.filePath(photo),
        origin,
      );
    } on Exception {
      messenger.showSnackBar(SnackBar(content: Text(failed)));
    }
  }
}
