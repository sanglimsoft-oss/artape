import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

/// Where the app keeps its JSON documents and photos, on this device only.
abstract class Store {
  Future<Object?> readJson(String name);

  Future<void> writeJson(String name, Object value);

  Future<void> writeBytes(String name, Uint8List bytes);

  Future<Uint8List?> readBytes(String name);

  Future<void> delete(String name);

  /// File path of a stored file, or null when there is no file on disk.
  Future<String?> filePath(String name);
}

class FileStore implements Store {
  FileStore([Directory? directory])
    : _directory = directory == null ? null : Future.value(directory);

  Future<Directory>? _directory;

  Future<File> _file(String name) async {
    final directory = await (_directory ??= getApplicationDocumentsDirectory());
    return File('${directory.path}/$name');
  }

  @override
  Future<Object?> readJson(String name) async {
    final file = await _file(name);
    if (!await file.exists()) return null;
    try {
      // Decoding here turns invalid UTF-8 into a FormatException as well.
      return jsonDecode(utf8.decode(await file.readAsBytes()));
    } on FormatException {
      // Keep the unreadable file aside so that a later save cannot destroy it.
      await file.rename('${file.path}.broken');
      return null;
    }
  }

  @override
  Future<void> writeJson(String name, Object value) async {
    final file = await _file(name);
    final temporary = File('${file.path}.tmp');
    await temporary.writeAsString(jsonEncode(value), flush: true);
    await temporary.rename(file.path);
  }

  @override
  Future<void> writeBytes(String name, Uint8List bytes) async {
    await (await _file(name)).writeAsBytes(bytes, flush: true);
  }

  @override
  Future<Uint8List?> readBytes(String name) async {
    final file = await _file(name);
    return await file.exists() ? file.readAsBytes() : null;
  }

  @override
  Future<void> delete(String name) async {
    final file = await _file(name);
    if (await file.exists()) await file.delete();
  }

  @override
  Future<String?> filePath(String name) async {
    final file = await _file(name);
    return await file.exists() ? file.path : null;
  }
}

/// Keeps everything in memory; used by tests.
class MemoryStore implements Store {
  final documents = <String, String>{};
  final files = <String, Uint8List>{};

  @override
  Future<Object?> readJson(String name) async {
    final text = documents[name];
    return text == null ? null : jsonDecode(text);
  }

  @override
  Future<void> writeJson(String name, Object value) async {
    documents[name] = jsonEncode(value);
  }

  @override
  Future<void> writeBytes(String name, Uint8List bytes) async {
    files[name] = bytes;
  }

  @override
  Future<Uint8List?> readBytes(String name) async => files[name];

  @override
  Future<void> delete(String name) async {
    files.remove(name);
    documents.remove(name);
  }

  @override
  Future<String?> filePath(String name) async => null;
}
