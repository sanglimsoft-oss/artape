import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:artape/app.dart';
import 'package:artape/data/providers.dart';
import 'package:artape/data/store.dart';
import 'package:artape/features/measure/ar_platform.dart';
import 'package:artape/features/measure/measure_session.dart';
import 'package:artape/features/measure/projection.dart';
import 'package:artape/features/records/share.dart';
import 'package:artape/features/tools/level_view.dart';
import 'package:artape_core/artape_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeSession implements ArSession {
  @override
  Future<Uint8List?> snapshot() async => null;
}

class FakeAr implements ArPlatform {
  FakeAr({
    this.supportValue = ArSupport.supported,
    this.permissionValue = CameraPermission.granted,
  });

  ArSupport supportValue;
  CameraPermission permissionValue;
  ValueChanged<ArFrame>? frame;

  @override
  Future<ArSupport> support() async => supportValue;

  @override
  Future<CameraPermission> permission() async => permissionValue;

  @override
  Future<CameraPermission> requestPermission() async =>
      permissionValue = CameraPermission.granted;

  @override
  Future<void> installSupport() async {}

  @override
  Future<void> openSettings() async {}

  @override
  Widget buildView({
    required ValueChanged<ArSession> onCreated,
    required ValueChanged<ArFrame> onFrame,
    required ValueChanged<String> onError,
  }) {
    onCreated(FakeSession());
    frame = onFrame;
    return const SizedBox.expand();
  }
}

const identity = <double>[1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1];

ArFrame hitAt(double x) =>
    ArFrame(tracking: true, hit: Vec3(x, 0, 0), viewProjection: identity);

Widget app(FakeAr ar, MemoryStore store, {List<String>? shared}) =>
    ProviderScope(
      overrides: [
        arPlatformProvider.overrideWithValue(ar),
        storeProvider.overrideWithValue(store),
        shareProvider.overrideWithValue((text, _, _) async {
          shared?.add(text);
        }),
        accelerationProvider.overrideWithValue(
          () => Stream.value(const Vec3(0, 0, 9.8)),
        ),
      ],
      child: const App(),
    );

void smallScreen(WidgetTester tester, {String language = 'en'}) {
  tester.view.physicalSize = const Size(360, 640);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.localesTestValue = [Locale(language)];
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearLocalesTestValue);
}

Future<void> place(WidgetTester tester, FakeAr ar, double x) async {
  ar.frame!(hitAt(x));
  await tester.pump();
  await tester.tap(find.byIcon(Icons.add));
  await tester.pump();
}

void main() {
  for (final language in ['en', 'ko']) {
    final korean = language == 'ko';
    String t(String en, String ko) => korean ? ko : en;

    testWidgets('measure, save, open, share, delete ($language)', (
      tester,
    ) async {
      smallScreen(tester, language: language);
      final ar = FakeAr();
      final store = MemoryStore();
      final shared = <String>[];
      await tester.pumpWidget(app(ar, store, shared: shared));
      await tester.pumpAndSettle();

      await place(tester, ar, 0);
      await place(tester, ar, 0.5);
      expect(find.text('50.0 cm'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.save_outlined));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextField),
        'A very long name for the kitchen table top edge 식탁 긴 변',
      );
      await tester.tap(find.widgetWithText(FilledButton, t('Save', '저장')).last);
      await tester.pumpAndSettle();
      expect(store.documents['measurements.json'], contains('kitchen'));

      await tester.tap(find.text(t('Records', '기록')));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('kitchen'));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.share_outlined));
      await tester.pumpAndSettle();
      expect(shared.single, contains('50.0 cm'));

      await tester.tap(find.byIcon(Icons.delete_outline));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, t('Delete', '삭제')));
      await tester.pumpAndSettle();
      expect(store.documents['measurements.json'], '[]');
      expect(tester.takeException(), isNull);
    });

    testWidgets('tools and settings fit a small screen ($language)', (
      tester,
    ) async {
      smallScreen(tester, language: language);
      final store = MemoryStore();
      await tester.pumpWidget(
        app(FakeAr(supportValue: ArSupport.unsupported), store),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(t('Use ruler and level', '자·수평계 사용')));
      await tester.pumpAndSettle();

      await tester.tap(find.text(t('Calibrate', '보정')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(t('Done', '완료')));
      await tester.pumpAndSettle();
      expect(store.documents['settings.json'], contains('pixelsPerInch'));

      await tester.tap(find.text(t('Level', '수평계')));
      await tester.pumpAndSettle();
      expect(find.text('0.0°'), findsOneWidget);

      await tester.tap(find.text(t('Convert', '단위 변환')));
      await tester.pumpAndSettle();
      expect(find.text('1.00 m'), findsOneWidget);

      await tester.tap(find.text(t('Settings', '설정')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('asks for the camera before opening it', (tester) async {
    smallScreen(tester);
    final ar = FakeAr(permissionValue: CameraPermission.undetermined);
    await tester.pumpWidget(app(ar, MemoryStore()));
    await tester.pumpAndSettle();
    expect(ar.frame, isNull);
    await tester.tap(find.text('Allow camera'));
    await tester.pumpAndSettle();
    expect(ar.frame, isNotNull);
  });

  test('area finishes at four corners and undo reopens it', () {
    final session = MeasureSession()..setKind(MeasurementKind.area);
    for (final (x, y) in [(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)]) {
      session
        ..update(ArFrame(tracking: true, hit: Vec3(x, y, 0)))
        ..add();
    }
    final record = session.toRecord(id: '1', now: DateTime(2026))!;
    expect(record.value, closeTo(1, 1e-9));
    session.undo();
    expect(session.finished, isFalse);
  });

  test('records and settings come back after a restart', () async {
    final directory = await Directory.systemTemp.createTemp('artape');
    addTearDown(() => directory.delete(recursive: true));
    Future<ProviderContainer> start() async {
      final container = ProviderContainer(
        overrides: [storeProvider.overrideWithValue(FileStore(directory))],
      );
      addTearDown(container.dispose);
      container.listen(recordsProvider, (_, _) {});
      await container.read(recordsProvider.future);
      return container;
    }

    final first = await start();
    await first
        .read(recordsProvider.notifier)
        .add(
          MeasurementRecord(
            id: '1',
            kind: MeasurementKind.length,
            points: const [Vec3(0, 0, 0), Vec3(1, 0, 0)],
            createdAt: DateTime(2026),
            label: 'table',
          ),
        );

    final second = await start();
    final restored = await second.read(recordsProvider.future);
    expect(restored.single.record.label, 'table');
    expect(restored.single.record.value, closeTo(1, 1e-9));

    // One bad entry is skipped and the original is kept aside.
    final file = File('${directory.path}/measurements.json');
    final text = await file.readAsString();
    await file.writeAsString('[{"record": 1},${text.substring(1)}');
    final third = await start();
    expect((await third.read(recordsProvider.future)).length, 1);
    expect(
      File('${directory.path}/measurements.damaged.json').existsSync(),
      isTrue,
    );

    // Bytes that are not UTF-8 do not stop the app.
    await file.writeAsBytes([0xff, 0xfe, 0x00]);
    final fourth = await start();
    expect(await fourth.read(recordsProvider.future), isEmpty);
    expect(File('${file.path}.broken').existsSync(), isTrue);
  });

  test('lost tracking removes the target', () {
    final session = MeasureSession()..update(hitAt(0));
    expect(session.canAdd, isTrue);
    session.update(const ArFrame(tracking: false));
    expect(session.canAdd, isFalse);
  });

  test('projection clips what is behind the camera', () {
    // Looking down -z: w = -z.
    const m = <double>[1, 0, 0, 0, 0, 1, 0, 0, 0, 0, -1, -1, 0, 0, 0, 0];
    const size = Size(100, 200);
    expect(projectPoint(const Vec3(0, 0, -1), m, size), const Offset(50, 100));
    expect(projectPoint(const Vec3(0, 0, 1), m, size), isNull);
    expect(
      projectSegment(const Vec3(0, 0, -1), const Vec3(0, 0, 1), m, size),
      isNotNull,
    );
  });
}
