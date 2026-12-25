import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/strings.dart';
import '../../core/units_ui.dart';
import '../../data/providers.dart';
import 'record_detail_page.dart';

class RecordsPage extends ConsumerWidget {
  const RecordsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final records = ref.watch(recordsProvider);
    final settings = ref.watch(settingsProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('Records', '기록')),
        actions: const [UnitMenu()],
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
