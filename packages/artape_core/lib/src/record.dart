import 'area.dart';
import 'measure.dart';
import 'vector.dart';

/// What a saved measurement describes.
enum MeasurementKind {
  /// The distance between two points.
  length,

  /// The total length of a chain of points.
  path,

  /// The area inside a closed outline.
  area,
}

/// A saved measurement. Values are derived from the stored points.
final class MeasurementRecord {
  /// Creates a record.
  ///
  /// A length needs exactly two points, a path at least two and an area at
  /// least three; otherwise [ArgumentError] is thrown.
  MeasurementRecord({
    required this.id,
    required this.kind,
    required List<Vec3> points,
    required this.createdAt,
    this.label = '',
    this.error,
  }) : points = List.unmodifiable(points) {
    final ok = switch (kind) {
      MeasurementKind.length => points.length == 2,
      MeasurementKind.path => points.length >= 2,
      MeasurementKind.area => points.length >= 3,
    };
    if (!ok || !points.every((p) => p.isFinite)) {
      throw ArgumentError('Wrong points for a ${kind.name} measurement.');
    }
    final e = error;
    if (e != null && !(e >= 0 && e.isFinite)) {
      throw ArgumentError.value(e, 'error');
    }
  }

  /// Reads the form written by [toJson]; unknown fields are ignored.
  factory MeasurementRecord.fromJson(Map<String, Object?> json) {
    if (json['version'] != 1) {
      throw FormatException('Unsupported version: ${json['version']}.');
    }
    final id = json['id'];
    final kind = MeasurementKind.values.asNameMap()[json['kind']];
    final points = json['points'];
    final created = json['createdAt'];
    final label = json['label'] ?? '';
    final error = json['error'];
    if (id is! String ||
        kind == null ||
        points is! List ||
        created is! String ||
        label is! String ||
        (error != null && error is! num)) {
      throw const FormatException('Invalid measurement record.');
    }
    try {
      return MeasurementRecord(
        id: id,
        kind: kind,
        points: [for (final p in points) Vec3.fromJson(p)],
        createdAt: DateTime.parse(created),
        label: label,
        error: (error as num?)?.toDouble(),
      );
    } on ArgumentError catch (e) {
      throw FormatException('Invalid measurement record: ${e.message}');
    }
  }

  /// Identifier chosen by the app.
  final String id;

  /// What was measured.
  final MeasurementKind kind;

  /// Points in metres, in the order they were placed.
  final List<Vec3> points;

  /// When the measurement was taken.
  final DateTime createdAt;

  /// Name given by the user.
  final String label;

  /// Estimated error in metres, if known. It is an estimate only.
  final double? error;

  /// Metres for a length or path, square metres for an area.
  double get value => kind == MeasurementKind.area
      ? polygonArea(points).area
      : pathLength(points);

  /// Returns a copy with the given values replaced.
  MeasurementRecord copyWith({
    String? id,
    MeasurementKind? kind,
    List<Vec3>? points,
    DateTime? createdAt,
    String? label,
    double? error,
  }) =>
      MeasurementRecord(
        id: id ?? this.id,
        kind: kind ?? this.kind,
        points: points ?? this.points,
        createdAt: createdAt ?? this.createdAt,
        label: label ?? this.label,
        error: error ?? this.error,
      );

  /// The JSON form, with `version: 1`.
  Map<String, Object?> toJson() => {
        'version': 1,
        'id': id,
        'kind': kind.name,
        'points': [for (final p in points) p.toJson()],
        'createdAt': createdAt.toIso8601String(),
        'label': label,
        if (error != null) 'error': error,
      };
}
