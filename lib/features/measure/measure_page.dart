import 'dart:async';

import 'package:artape_core/artape_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sanglimsoft_design/sanglimsoft_design.dart';

import '../../core/strings.dart';
import '../../core/units_ui.dart';
import '../../data/providers.dart';
import 'ar_platform.dart';
import 'measure_session.dart';
import 'overlay_painter.dart';
import 'photo.dart';
import 'save_sheet.dart';

enum _Stage {
  checking,
  unsupported,
  needsInstall,
  askPermission,
  denied,
  ready,
  failed,
}

class MeasurePage extends ConsumerStatefulWidget {
  const MeasurePage({super.key, required this.onOpenTools});

  final VoidCallback onOpenTools;

  @override
  ConsumerState<MeasurePage> createState() => _MeasurePageState();
}

class _MeasurePageState extends ConsumerState<MeasurePage> {
  final _session = MeasureSession();
  late final AppLifecycleListener _lifecycle;
  _Stage _stage = _Stage.checking;
  ArSession? _ar;
  Size _viewSize = Size.zero;
  bool _saving = false;
  int _viewGeneration = 0;

  ArPlatform get _platform => ref.read(arPlatformProvider);

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onResume: () {
        // Coming back from system settings or the store.
        if (_stage != _Stage.ready) unawaited(_check());
      },
    );
    unawaited(_check());
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _session.dispose();
    super.dispose();
  }

  Future<void> _check() async {
    final support = await _platform.support();
    var stage = switch (support) {
      ArSupport.unsupported => _Stage.unsupported,
      ArSupport.needsInstall => _Stage.needsInstall,
      ArSupport.supported => _Stage.ready,
    };
    if (stage == _Stage.ready) {
      stage = switch (await _platform.permission()) {
        CameraPermission.granted => _Stage.ready,
        CameraPermission.undetermined => _Stage.askPermission,
        CameraPermission.denied => _Stage.denied,
      };
    }
    if (mounted) setState(() => _stage = stage);
  }

  Future<void> _allowCamera() async {
    await _platform.requestPermission();
    if (mounted) await _check();
  }

  Future<void> _save() async {
    if (_saving) return;
    final now = DateTime.now();
    final record = _session.toRecord(
      id: '${now.microsecondsSinceEpoch}',
      now: now,
    );
    if (record == null) return;
    setState(() => _saving = true);
    var saved = false;
    try {
      final matrix = _session.frame.viewProjection;
      final settings = ref.read(settingsProvider);
      final camera = await _ar?.snapshot();
      final photo = camera == null
          ? null
          : await composePhoto(
              camera,
              (scale) => OverlayPainter(
                points: record.points,
                kind: record.kind,
                settings: settings,
                matrix: matrix,
                scale: scale,
              ),
              viewWidth: _viewSize.width,
            );
      if (!mounted) return;
      saved =
          await showModalBottomSheet<bool>(
            context: context,
            isScrollControlled: true,
            useSafeArea: true,
            showDragHandle: true,
            builder: (_) => SaveSheet(record: record, photo: photo),
          ) ??
          false;
    } finally {
      if (mounted) setState(() => _saving = false);
    }
    if (!mounted || !saved) return;
    _session.clear();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.tr('Saved to records.', '기록에 저장했습니다.'))),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ready = _stage == _Stage.ready;
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('Measure', '측정')),
        actions: const [UnitMenu()],
      ),
      bottomNavigationBar: ready
          ? ListenableBuilder(
              listenable: _session,
              builder: (context, _) => _dock(context),
            )
          : null,
      body: switch (_stage) {
        _Stage.checking => const Center(child: CircularProgressIndicator()),
        _Stage.ready => _camera(context),
        _Stage.unsupported => _notice(
          context,
          Icons.view_in_ar_outlined,
          context.tr(
            'This device does not support AR measuring. The screen ruler and '
                'level still work.',
            '이 기기는 AR 측정을 지원하지 않습니다. 화면 자와 수평계는 사용할 수 있습니다.',
          ),
        ),
        _Stage.needsInstall => _notice(
          context,
          Icons.download_outlined,
          context.tr(
            'Measuring needs Google Play Services for AR.',
            '측정하려면 AR용 Google Play 서비스가 필요합니다.',
          ),
          action: context.tr('Install', '설치'),
          onAction: () async {
            await _platform.installSupport();
          },
        ),
        _Stage.askPermission => _notice(
          context,
          Icons.photo_camera_outlined,
          context.tr(
            'The camera finds surfaces so that you can place points and measure '
                'between them. The video stays on this device.',
            '카메라로 표면을 찾아 점을 찍고 길이를 잽니다. 영상은 이 기기 안에서만 처리합니다.',
          ),
          action: context.tr('Allow camera', '카메라 허용'),
          onAction: _allowCamera,
          footnote: defaultTargetPlatform == TargetPlatform.android
              ? context.arCoreNotice
              : null,
        ),
        _Stage.denied => _notice(
          context,
          Icons.no_photography_outlined,
          context.tr(
            'Camera access is off. Turn it on in system settings to measure.',
            '카메라 권한이 꺼져 있습니다. 측정하려면 시스템 설정에서 켜 주세요.',
          ),
          action: context.tr('Open settings', '설정 열기'),
          onAction: _platform.openSettings,
        ),
        _Stage.failed => _notice(
          context,
          Icons.error_outline,
          context.tr('The camera could not start.', '카메라를 시작하지 못했습니다.'),
          action: context.tr('Try again', '다시 시도'),
          onAction: () {
            setState(() {
              _viewGeneration++;
              _stage = _Stage.checking;
            });
            unawaited(_check());
          },
        ),
      },
    );
  }

  Widget _notice(
    BuildContext context,
    IconData icon,
    String message, {
    String? action,
    VoidCallback? onAction,
    String? footnote,
  }) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(SlGap.xl),
        child: Column(
          children: [
            Icon(icon, size: 48),
            const SizedBox(height: 16),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 24),
            if (action != null) ...[
              FilledButton(onPressed: onAction, child: Text(action)),
              const SizedBox(height: 8),
            ],
            OutlinedButton(
              onPressed: widget.onOpenTools,
              child: Text(context.tr('Use ruler and level', '자·수평계 사용')),
            ),
            if (footnote != null) ...[
              const SizedBox(height: 24),
              Text(
                footnote,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _camera(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    return LayoutBuilder(
      builder: (context, constraints) => Column(
        children: [
          Expanded(child: _view(context, settings)),
          // Scrolls with large text, so the camera keeps some room.
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: constraints.maxHeight * 0.6),
            child: SingleChildScrollView(child: _panel(context)),
          ),
        ],
      ),
    );
  }

  Widget _view(BuildContext context, Settings settings) => LayoutBuilder(
    builder: (context, constraints) {
      _viewSize = constraints.biggest;
      return Stack(
        fit: StackFit.expand,
        children: [
          const ColoredBox(color: Colors.black),
          KeyedSubtree(
            key: ValueKey(_viewGeneration),
            child: _platform.buildView(
              onCreated: (ar) => _ar = ar,
              onFrame: (frame) {
                // The picture is frozen out of date while the sheet is open.
                if (mounted && !_saving) _session.update(frame);
              },
              onError: (message) {
                debugPrint('AR error: $message');
                if (mounted) setState(() => _stage = _Stage.failed);
              },
            ),
          ),
          ListenableBuilder(
            listenable: _session,
            builder: (context, _) => IgnorePointer(
              child: CustomPaint(
                painter: OverlayPainter(
                  points: _session.points,
                  kind: _session.kind,
                  settings: settings,
                  matrix: _session.frame.viewProjection,
                  liveTarget: _session.finished ? null : _session.target,
                ),
              ),
            ),
          ),
          // Exactly at the centre, where the native hit test looks.
          ListenableBuilder(
            listenable: _session,
            builder: (context, _) => Center(
              child: IgnorePointer(
                child: Icon(
                  _session.target == null
                      ? Icons.filter_center_focus
                      : Icons.control_point,
                  size: 40,
                  color: _session.stable ? measureColor : Colors.white,
                  shadows: const [Shadow(blurRadius: 4)],
                ),
              ),
            ),
          ),
          Positioned(
            left: SlGap.m,
            right: SlGap.m,
            top: SlGap.s,
            child: ListenableBuilder(
              listenable: _session,
              builder: (context, _) => Center(child: _hint(context)),
            ),
          ),
          Positioned(
            left: SlGap.s,
            right: SlGap.s,
            bottom: SlGap.s,
            child: ListenableBuilder(
              listenable: _session,
              builder: (context, _) => _result(context, settings),
            ),
          ),
        ],
      );
    },
  );

  /// A surface that stays readable over the camera picture.
  Widget _plate(BuildContext context, Widget child) => DecoratedBox(
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surface.withValues(alpha: 0.8),
      borderRadius: slCorners,
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: SlGap.m,
        vertical: SlGap.xs,
      ),
      child: child,
    ),
  );

  Widget _hint(BuildContext context) {
    final frame = _session.frame;
    final hint = !frame.tracking
        ? context.tr(
            'Move the phone slowly from side to side.',
            '휴대폰을 천천히 좌우로 움직여 주세요.',
          )
        : _session.finished
        ? context.tr('Save the result or clear it.', '결과를 저장하거나 지우세요.')
        : _session.target == null
        ? context.tr(
            'Aim at a surface with some texture.',
            '무늬가 있는 표면을 비춰 주세요.',
          )
        : !_session.stable
        ? context.tr('Hold still…', '잠시 멈춰 주세요…')
        : context.tr('Place a point.', '점을 찍으세요.');
    return _plate(context, Text(hint, textAlign: TextAlign.center));
  }

  String? _reading(Settings settings) {
    final points = _session.points;
    if (points.isEmpty) return null;
    final live = _session.finished ? null : _session.target;
    final chain = [...points, ?live];
    if (chain.length < 2) return null;
    if (_session.kind != MeasurementKind.area) {
      return formatLength(pathLength(chain), settings.unit);
    }
    if (chain.length < 3) return null;
    final area = polygonArea(chain);
    final text = formatArea(area.area, settings.areaUnit);
    return area.selfIntersecting ? '$text (!)' : text;
  }

  /// The measured value and the ways to end a loop, over the camera.
  Widget _result(BuildContext context, Settings settings) {
    final theme = Theme.of(context);
    final reading = _reading(settings);
    final crossed =
        _session.kind == MeasurementKind.area &&
        _session.points.length == 4 &&
        polygonArea(_session.points).selfIntersecting;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (reading != null) _plate(context, HeroNumber(reading)),
        if (crossed)
          _plate(
            context,
            Text(
              context.tr(
                'The edges cross. Tap the corners in order.',
                '변이 엇갈립니다. 꼭짓점을 순서대로 찍으세요.',
              ),
              style: TextStyle(color: theme.colorScheme.error),
            ),
          ),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: SlGap.s,
          children: [
            if (_session.canClose)
              FilledButton.tonal(
                onPressed: _session.close,
                child: Text(context.tr('Close loop', '둘레 닫기')),
              ),
            if (_session.canFinish)
              FilledButton.tonal(
                onPressed: _session.finish,
                child: Text(context.tr('Done', '완료')),
              ),
          ],
        ),
      ],
    );
  }

  /// What to measure, and how far to trust it.
  Widget _panel(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(SlGap.m, SlGap.s, SlGap.m, 0),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 60 + MediaQuery.textScalerOf(context).scale(28),
          child: ListenableBuilder(
            listenable: _session,
            builder: (context, _) => Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: SlGap.s,
              children: [
                for (final kind in MeasurementKind.values)
                  Expanded(
                    child: SlTile(
                      icon: switch (kind) {
                        MeasurementKind.length => Icons.horizontal_rule,
                        MeasurementKind.path => Icons.route,
                        MeasurementKind.area => Icons.square_foot,
                      },
                      label: kindLabel(context, kind),
                      selected: _session.kind == kind,
                      onTap: () {
                        if (!_saving) _session.setKind(kind);
                      },
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: SlGap.xs),
        Text(
          context.accuracyNotice,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    ),
  );

  Widget _dock(BuildContext context) {
    final finished = _session.finished;
    final title = finished
        ? context.tr('Save', '저장')
        : context.tr('Add point', '점 찍기');
    final VoidCallback? act = finished
        ? (_saving ? null : _save)
        : _session.canAdd
        ? () {
            unawaited(HapticFeedback.selectionClick());
            _session.add();
          }
        : null;
    final count = _session.points.length;
    final editable = _session.canUndo && !_saving;
    return ActionDock(
      action: ActionDot(
        icon: finished ? Icons.save_outlined : Icons.add,
        tooltip: title,
        onPressed: act,
      ),
      title: title,
      caption: context.tr('Points: $count', '점 $count개'),
      onTap: act,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: context.tr('Undo', '실행 취소'),
            icon: const Icon(Icons.undo),
            onPressed: editable ? _session.undo : null,
          ),
          IconButton(
            tooltip: context.tr('Clear', '모두 지우기'),
            icon: const Icon(Icons.delete_outline),
            onPressed: editable ? _session.clear : null,
          ),
        ],
      ),
    );
  }
}
