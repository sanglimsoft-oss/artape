import 'dart:typed_data';

import 'package:artape_core/artape_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/strings.dart';
import '../../core/units_ui.dart';
import '../../data/providers.dart';
import 'record_detail_page.dart';
import 'share.dart';

class RecordsPage extends ConsumerWidget {
  const RecordsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final records = ref.watch(recordsProvider);
    final settings = ref.watch(settingsProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('Records', '기록')),
        actions: [
          if (records.value case final list? when list.isNotEmpty)
            Builder(
              builder: (context) => IconButton(
                tooltip: context.tr('Export CSV', 'CSV 내보내기'),
                icon: const Icon(Icons.ios_share),
                onPressed: () => _export(context, ref, [
                  for (final item in list) item.record,
                ]),
              ),
            ),
          const UnitMenu(),
        ],
      ),
      body: records.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(
          child: Text(context.tr('Could not read records.', '기록을 읽지 못했습니다.')),
        ),
        data: (list) => list.isEmpty
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Text(
                    context.tr(
                      'Saved measurements appear here.',
                      '저장한 측정이 여기에 표시됩니다.',
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              )
            : ListView.separated(
                itemCount: list.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final item = list[index];
                  final record = item.record;
                  return ListTile(
                    leading: SizedBox.square(
                      dimension: 56,
                      child: StoredPhoto(name: item.photo, cacheWidth: 168),
                    ),
                    title: Text(
                      record.label.isEmpty
                          ? kindLabel(context, record.kind)
                          : record.label,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      '${describeValue(record, settings)}\n'
                      '${MaterialLocalizations.of(context).formatMediumDate(record.createdAt)}',
                    ),
                    isThreeLine: true,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => RecordDetailPage(id: record.id),
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }

  Future<void> _export(
    BuildContext context,
    WidgetRef ref,
    List<MeasurementRecord> records,
  ) async {
    final settings = ref.read(settingsProvider);
    final messenger = ScaffoldMessenger.of(context);
    final failed = context.tr('Could not share the file.', '파일을 공유하지 못했습니다.');
    final csv = recordsToCsv(
      records,
      header: [
        context.tr('Name', '이름'),
        context.tr('Kind', '종류'),
        context.tr('Value', '값'),
        context.tr('Estimated error', '추정 오차'),
        context.tr('Date', '날짜'),
      ],
      kindName: (kind) => kindLabel(context, kind),
      lengthUnit: settings.unit,
      areaUnit: settings.areaUnit,
    );
    final box = context.findRenderObject() as RenderBox?;
    try {
      await ref.read(shareCsvProvider)(
        csv,
        box == null ? null : box.localToGlobal(Offset.zero) & box.size,
      );
    } on Exception {
      messenger.showSnackBar(SnackBar(content: Text(failed)));
    }
  }
}

/// A photo from the store, or a placeholder when there is none.
class StoredPhoto extends ConsumerStatefulWidget {
  const StoredPhoto({super.key, required this.name, this.cacheWidth});

  final String? name;
  final int? cacheWidth;

  @override
  ConsumerState<StoredPhoto> createState() => _StoredPhotoState();
}

class _StoredPhotoState extends ConsumerState<StoredPhoto> {
  Future<Uint8List?>? _bytes;

  Future<Uint8List?>? _read() {
    final name = widget.name;
    return name == null ? null : ref.read(storeProvider).readBytes(name);
  }

  @override
  void initState() {
    super.initState();
    _bytes = _read();
  }

  @override
  void didUpdateWidget(StoredPhoto oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.name != widget.name) _bytes = _read();
  }

  @override
  Widget build(BuildContext context) {
    const placeholder = Icon(Icons.straighten);
    return FutureBuilder<Uint8List?>(
      future: _bytes,
      builder: (context, snapshot) {
        final bytes = snapshot.data;
        return bytes == null
            ? placeholder
            : Image.memory(
                bytes,
                fit: BoxFit.cover,
                cacheWidth: widget.cacheWidth,
                errorBuilder: (_, _, _) => placeholder,
              );
      },
    );
  }
}
