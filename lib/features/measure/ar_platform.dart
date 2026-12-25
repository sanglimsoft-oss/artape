import 'package:artape_core/artape_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum ArSupport { supported, needsInstall, unsupported }

enum CameraPermission { granted, denied, undetermined }

/// One camera frame reported by the native view.
class ArFrame {
  const ArFrame({required this.tracking, this.hit, this.viewProjection});

  /// Whether the device currently knows where it is.
  final bool tracking;

  /// Surface point under the centre of the view, in metres.
  final Vec3? hit;

  /// Column-major 4x4 matrix from world to clip space.
  final List<double>? viewProjection;

  static ArFrame fromMap(Map<Object?, Object?> map) {
    final hit = map['hit'];
    final matrix = map['matrix'];
    Vec3? point;
    if (hit is List && hit.length == 3) {
      final [x, y, z] = hit.cast<num>();
      final candidate = Vec3(x.toDouble(), y.toDouble(), z.toDouble());
      if (candidate.isFinite) point = candidate;
    }
    return ArFrame(
      tracking: map['tracking'] == true,
      hit: point,
      viewProjection: matrix is List && matrix.length == 16
          ? [for (final v in matrix.cast<num>()) v.toDouble()]
          : null,
    );
  }
}

/// Access to one running camera view.
abstract class ArSession {
  /// The camera image without overlays, encoded as JPEG.
  Future<Uint8List?> snapshot();
}

/// The native AR side: ARKit on iOS, ARCore on Android.
abstract class ArPlatform {
  Future<ArSupport> support();

  Future<CameraPermission> permission();

  Future<CameraPermission> requestPermission();

  Future<void> installSupport();

  Future<void> openSettings();

  Widget buildView({
    required ValueChanged<ArSession> onCreated,
    required ValueChanged<ArFrame> onFrame,
    required ValueChanged<String> onError,
  });
}

final arPlatformProvider = Provider<ArPlatform>(
  (ref) => const ChannelArPlatform(),
);

const _viewType = 'app.artape/ar_view';

class ChannelArPlatform implements ArPlatform {
  const ChannelArPlatform();

  static const _channel = MethodChannel('app.artape/ar');

  Future<String?> _invoke(String method) async {
    try {
      return await _channel.invokeMethod<String>(method);
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  @override
  Future<ArSupport> support() async =>
      ArSupport.values.asNameMap()[await _invoke('support')] ??
      ArSupport.unsupported;

  CameraPermission _permissionOf(String? name) =>
      CameraPermission.values.asNameMap()[name] ?? CameraPermission.denied;

  @override
  Future<CameraPermission> permission() async =>
      _permissionOf(await _invoke('permission'));

  @override
  Future<CameraPermission> requestPermission() async =>
      _permissionOf(await _invoke('requestPermission'));

  @override
  Future<void> installSupport() => _invoke('install');

  @override
  Future<void> openSettings() => _invoke('openSettings');

  @override
  Widget buildView({
    required ValueChanged<ArSession> onCreated,
    required ValueChanged<ArFrame> onFrame,
    required ValueChanged<String> onError,
  }) {
    void attach(int id) {
      final session = _ChannelArSession(id);
      session.channel.setMethodCallHandler((call) async {
        switch (call.method) {
          case 'frame':
            onFrame(ArFrame.fromMap(call.arguments as Map<Object?, Object?>));
          case 'error':
            onError('${call.arguments}');
        }
      });
      onCreated(session);
    }

    if (defaultTargetPlatform == TargetPlatform.iOS) {
      return UiKitView(viewType: _viewType, onPlatformViewCreated: attach);
    }
    // The camera is drawn on a GL surface, which needs hybrid composition.
    return PlatformViewLink(
      viewType: _viewType,
      surfaceFactory: (context, controller) => AndroidViewSurface(
        controller: controller as AndroidViewController,
        gestureRecognizers: const <Factory<OneSequenceGestureRecognizer>>{},
        hitTestBehavior: PlatformViewHitTestBehavior.transparent,
      ),
      onCreatePlatformView: (params) {
        return PlatformViewsService.initExpensiveAndroidView(
            id: params.id,
            viewType: _viewType,
            layoutDirection: TextDirection.ltr,
          )
          ..addOnPlatformViewCreatedListener(params.onPlatformViewCreated)
          ..addOnPlatformViewCreatedListener(attach)
          ..create();
      },
    );
  }
}

class _ChannelArSession implements ArSession {
  _ChannelArSession(int id) : channel = MethodChannel('${_viewType}_$id');

  final MethodChannel channel;

  @override
  Future<Uint8List?> snapshot() async {
    try {
      return await channel.invokeMethod<Uint8List>('snapshot');
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }
}
