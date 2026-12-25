import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

/// Opens the system share sheet with a text and, if there is one, a photo.
typedef ShareMeasurement = Future<void> Function(
  String text,
  String? photoPath,
  Rect? origin,
);

final shareProvider = Provider<ShareMeasurement>(
  (ref) => (text, photoPath, origin) async {
    await SharePlus.instance.share(
      ShareParams(
        text: text,
        files: photoPath == null ? null : [XFile(photoPath)],
        sharePositionOrigin: origin,
      ),
    );
  },
);
