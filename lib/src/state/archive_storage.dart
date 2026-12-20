export 'archive_storage_io.dart'
    if (dart.library.js_interop) 'archive_storage_web.dart';

/// Where the offline copy of the blog lives.
abstract interface class ArchiveStorage {
  Future<String?> read();
  Future<void> write(String content);
}
