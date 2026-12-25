import 'dart:async';
import 'dart:typed_data';

import 'package:artape_core/artape_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'store.dart';

final storeProvider = Provider<Store>((ref) => FileStore());

const _settingsFile = 'settings.json';
const _recordsFile = 'measurements.json';

class Settings {
  const Settings({
    this.unit = LengthUnit.centimeter,
    this.pixelsPerInch,
    this.level = const LevelCalibration(),
  });

  final LengthUnit unit;

  /// Logical pixels per inch from card calibration, if done.
  final double? pixelsPerInch;

  final LevelCalibration level;

  AreaUnit get areaUnit => switch (unit) {
    LengthUnit.centimeter => AreaUnit.squareCentimeter,
    LengthUnit.meter => AreaUnit.squareMeter,
    LengthUnit.inch => AreaUnit.squareInch,
    LengthUnit.feetInches => AreaUnit.squareFoot,
  };
}

class SettingsController extends Notifier<Settings> {
  bool _changed = false;

  @override
  Settings build() {
    unawaited(_load());
    return const Settings();
  }

  Future<void> _load() async {
    final json = await ref.read(storeProvider).readJson(_settingsFile);
    if (_changed || !ref.mounted || json is! Map<String, Object?>) return;
    var level = const LevelCalibration();
    final stored = json['level'];
    if (stored is Map<String, Object?>) {
      try {
        level = LevelCalibration.fromJson(stored);
      } on FormatException {
        // Keep the default calibration.
      }
    }
    final ppi = json['pixelsPerInch'];
    state = Settings(
      unit:
          LengthUnit.values.asNameMap()[json['unit']] ?? LengthUnit.centimeter,
      pixelsPerInch: ppi is num && ppi > 0 ? ppi.toDouble() : null,
      level: level,
    );
  }

  void setUnit(LengthUnit unit) => _save(
    Settings(
      unit: unit,
      pixelsPerInch: state.pixelsPerInch,
      level: state.level,
    ),
  );

  void setPixelsPerInch(double? value) => _save(
    Settings(unit: state.unit, pixelsPerInch: value, level: state.level),
  );

  void setLevel(LevelCalibration level) => _save(
    Settings(
      unit: state.unit,
      pixelsPerInch: state.pixelsPerInch,
      level: level,
    ),
  );

  void _save(Settings next) {
    _changed = true;
    state = next;
    unawaited(
      ref.read(storeProvider).writeJson(_settingsFile, {
        'unit': next.unit.name,
        'pixelsPerInch': next.pixelsPerInch,
        'level': next.level.toJson(),
      }),
    );
  }
}

final settingsProvider = NotifierProvider<SettingsController, Settings>(
  SettingsController.new,
);

class SavedMeasurement {
  const SavedMeasurement(this.record, {this.photo});

  final MeasurementRecord record;

  /// File name of the photo in the [Store].
  final String? photo;
}

/// Saved measurements, newest first.
class RecordsController extends AsyncNotifier<List<SavedMeasurement>> {
  Future<void> _writing = Future.value();

  Store get _store => ref.read(storeProvider);

  @override
  Future<List<SavedMeasurement>> build() async {
    final json = await ref.watch(storeProvider).readJson(_recordsFile);
    final result = <SavedMeasurement>[];
    if (json is List) {
      for (final item in json) {
        if (item is! Map<String, Object?>) continue;
        final record = item['record'];
        final photo = item['photo'];
        if (record is! Map<String, Object?>) continue;
        try {
          result.add(
            SavedMeasurement(
              MeasurementRecord.fromJson(record),
              photo: photo is String ? photo : null,
            ),
          );
        } on FormatException {
          // Skip a single damaged entry.
        }
      }
    }
    return result;
  }

  Future<void> add(MeasurementRecord record, {Uint8List? photo}) async {
    String? name;
    if (photo != null) {
      name = 'photo_${record.id}.png';
      await _store.writeBytes(name, photo);
    }
    await _update((list) => [SavedMeasurement(record, photo: name), ...list]);
  }

  Future<void> rename(String id, String label) => _update(
    (list) => [
      for (final item in list)
        item.record.id == id
            ? SavedMeasurement(
                item.record.copyWith(label: label),
                photo: item.photo,
              )
            : item,
    ],
  );

  Future<void> remove(String id) async {
    final photos = [
      for (final item in await future)
        if (item.record.id == id) ?item.photo,
    ];
    await _update(
      (list) => [
        for (final item in list)
          if (item.record.id != id) item,
      ],
    );
    for (final photo in photos) {
      await _store.delete(photo);
    }
  }

  Future<void> _update(
    List<SavedMeasurement> Function(List<SavedMeasurement>) change,
  ) async {
    final current = await future;
    final next = change(state.value ?? current);
    state = AsyncData(next);
    // Writes are chained so that an older list never lands last.
    final write = _writing.then(
      (_) => _store.writeJson(_recordsFile, [
        for (final item in next)
          {'record': item.record.toJson(), 'photo': item.photo},
      ]),
    );
    _writing = write.catchError((Object _) {});
    await write;
  }
}

final recordsProvider =
    AsyncNotifierProvider<RecordsController, List<SavedMeasurement>>(
      RecordsController.new,
    );
