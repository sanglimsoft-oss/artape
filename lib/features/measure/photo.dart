import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';

import 'overlay_painter.dart';

/// The camera image with the measurement drawn on it, as PNG.
Future<Uint8List?> composePhoto(
  Uint8List camera,
  OverlayPainter Function(double scale) overlay, {
  required double viewWidth,
}) async {
  try {
    final buffer = await ui.ImmutableBuffer.fromUint8List(camera);
    final descriptor = await ui.ImageDescriptor.encoded(buffer);
    final codec = await descriptor.instantiateCodec(
      targetWidth: descriptor.width > 1080 ? 1080 : null,
    );
    final image = (await codec.getNextFrame()).image;
    final size = Size(image.width.toDouble(), image.height.toDouble());
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..drawImage(image, Offset.zero, Paint());
    overlay(size.width / viewWidth).paint(canvas, size);
    final picture = recorder.endRecording();
    final result = await picture.toImage(image.width, image.height);
    final png = await result.toByteData(format: ui.ImageByteFormat.png);
    result.dispose();
    picture.dispose();
    image.dispose();
    codec.dispose();
    descriptor.dispose();
    buffer.dispose();
    return png?.buffer.asUint8List();
  } on Exception catch (error) {
    debugPrint('Photo could not be made: $error');
    return null;
  }
}
