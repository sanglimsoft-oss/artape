import 'dart:convert';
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

/// Opens the system share sheet with a CSV file.
typedef ShareCsv = Future<void> Function(String csv, Rect? origin);

final shareCsvProvider = Provider<ShareCsv>(
  (ref) => (csv, origin) async {
    await SharePlus.instance.share(
      ShareParams(
        // The byte order mark lets spreadsheets read Korean names.
        files: [
          XFile.fromData(utf8.encode('\uFEFF$csv'), mimeType: 'text/csv'),
        ],
        fileNameOverrides: const ['artape-records.csv'],
        sharePositionOrigin: origin,
      ),
    );
  },
);
