import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'archive_storage.dart';

ArchiveStorage createArchiveStorage() => _FileArchiveStorage();

class _FileArchiveStorage implements ArchiveStorage {
  Future<File> _file() async {
    final directory = await getApplicationSupportDirectory();
    return File('${directory.path}${Platform.pathSeparator}archive.json');
  }

  @override
  Future<String?> read() async {
    final file = await _file();
    return await file.exists() ? file.readAsString() : null;
  }

  /// Writes aside and renames: closing the app halfway keeps the old copy.
  @override
  Future<void> write(String content) async {
    final file = await _file();
    final partial = File('${file.path}.tmp');
    await partial.writeAsString(content, flush: true);
    await partial.rename(file.path);
  }
}
