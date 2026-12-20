import 'package:shared_preferences/shared_preferences.dart';

import 'archive_storage.dart';

ArchiveStorage createArchiveStorage() => _BrowserArchiveStorage();

class _BrowserArchiveStorage implements ArchiveStorage {
  static const _key = 'blog.archive';

  @override
  Future<String?> read() async =>
      (await SharedPreferences.getInstance()).getString(_key);

  @override
  Future<void> write(String content) async {
    await (await SharedPreferences.getInstance()).setString(_key, content);
  }
}
