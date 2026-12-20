import 'package:binary_coffee_mobile/src/models/post.dart';
import 'package:binary_coffee_mobile/src/state/app_controller.dart';
import 'package:binary_coffee_mobile/src/state/archive.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_backend.dart';

class MemoryStorage implements ArchiveStorage {
  String? content;
  @override
  Future<String?> read() async => content;
  @override
  Future<void> write(String value) async => content = value;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  Future<ArticleArchive> archiveWith(
    List<Map<String, dynamic>> posts, {
    MemoryStorage? storage,
  }) async {
    final archive = ArticleArchive(
      api: FakeBackend(posts: posts).api,
      storage: storage ?? MemoryStorage(),
    );
    await archive.sync();
    return archive;
  }

  test('downloads every page and is there after a restart', () async {
    final storage = MemoryStorage();
    await archiveWith([
      for (var i = 1; i <= 230; i++) postJson(i),
    ], storage: storage);

    final restarted = ArticleArchive(api: FakeBackend().api, storage: storage);
    await restarted.load();

    expect(restarted.posts, hasLength(230));
    expect(restarted.byName('articulo-230')?.id, '230');
    expect(restarted.syncedAt, isNotNull);
  });

  test('a failed download keeps the previous copy', () async {
    final backend = FakeBackend(posts: [postJson(1)]);
    final archive = ArticleArchive(api: backend.api, storage: MemoryStorage());
    await archive.sync();

    backend.offline = true;
    await archive.sync();

    expect(archive.posts, hasLength(1));
    expect(archive.error, isNotNull);
    expect(archive.syncing, isFalse);
  });

  test('a damaged file is ignored', () async {
    final archive = ArticleArchive(
      api: FakeBackend().api,
      storage: MemoryStorage()..content = '{"posts": [',
    );
    await archive.load();
    expect(archive.posts, isEmpty);
  });

  group('search', () {
    test('finds words in the body, ignoring accents and case', () async {
      final archive = await archiveWith([
        postJson(1, title: 'Redes', body: 'Configuración de un SERVIDOR'),
        postJson(2, title: 'Otro', body: 'Nada'),
      ]);

      final hits = archive.search('configuracion servidor');

      expect(hits.map((hit) => hit.post.id), ['1']);
      expect(hits.single.snippet, contains('Configuración'));
    });

    test('puts title matches before body matches', () async {
      final archive = await archiveWith([
        postJson(1, title: 'Varios', body: 'docker docker docker'),
        postJson(2, title: 'Docker desde cero', body: 'texto'),
        postJson(3, title: 'Contenedores', body: 'texto', tags: ['docker']),
      ]);

      expect(archive.search('docker').map((hit) => hit.post.id), [
        '2',
        '3',
        '1',
      ]);
    });

    test('can be narrowed by tag and author', () async {
      final archive = await archiveWith([
        postJson(1, title: 'Git a', tags: ['git'], authorId: '1'),
        postJson(2, title: 'Git b', tags: ['git'], authorId: '2'),
        postJson(3, title: 'Git c', tags: ['linux'], authorId: '2'),
      ]);

      expect(
        archive
            .search('git', tags: {'git'}, authorId: '2')
            .map((hit) => hit.post.id),
        ['2'],
      );
    });
  });

  test('related articles share the rarest tags', () async {
    final archive = await archiveWith([
      postJson(1, title: 'Base', tags: ['hack', 'wireguard']),
      postJson(2, title: 'A', tags: ['hack'], views: 9000),
      postJson(3, title: 'B', tags: ['wireguard']),
      postJson(4, title: 'C', tags: ['hack']),
      postJson(5, title: 'D', tags: ['react']),
    ]);

    final related = archive.relatedTo(archive.byName('articulo-1')!, limit: 2);

    expect(related.map((post) => post.id), ['3', '2']);
  });

  group('article of the day', () {
    final posts = [for (var i = 1; i <= 20; i++) Post.fromJson(postJson(i))];

    test('is the same all day and does not depend on the order', () {
      final morning = articleOfTheDay(posts, DateTime(2026, 12, 20, 6));
      final night = articleOfTheDay(
        posts.reversed.toList(),
        DateTime(2026, 12, 20, 23),
      );
      expect(morning?.id, night?.id);
    });

    test('goes through the whole archive before repeating', () {
      final picks = {
        for (var day = 0; day < 20; day++)
          articleOfTheDay(posts, DateTime(2026, 10, 15 + day))!.id,
      };
      expect(picks, hasLength(20));
    });

    test('is empty without articles', () {
      expect(articleOfTheDay(const [], DateTime(2026)), isNull);
    });
  });

  test('anniversaries are articles of the same week in other years', () {
    final posts = [
      Post.fromJson(postJson(1, publishedAt: DateTime(2020, 12, 22))),
      Post.fromJson(postJson(2, publishedAt: DateTime(2021, 7, 1))),
      Post.fromJson(postJson(3, publishedAt: DateTime(2026, 12, 19))),
      Post.fromJson(postJson(4, publishedAt: DateTime(2021, 1, 1))),
    ];
    expect(
      anniversaries(posts, DateTime(2026, 12, 20)).map((post) => post.id),
      ['1'],
    );
    expect(
      anniversaries(posts, DateTime(2026, 12, 30)).map((post) => post.id),
      ['4'],
    );
  });

  group('the feed', () {
    test('searches the full text once the archive is ready', () async {
      final backend = FakeBackend(
        posts: [
          postJson(1, title: 'Redes', body: 'usa wireguard aqui'),
          postJson(2, title: 'Otro'),
        ],
      );
      final controller = AppController(
        api: backend.api,
        archiveStorage: MemoryStorage(),
      );
      await controller.archive.sync();

      await controller.setSearch('wireguard');

      expect(controller.posts.map((post) => post.id), ['1']);
      expect(controller.snippets['1'], contains('wireguard'));
    });

    test('shows the archive when there is no connection', () async {
      final backend = FakeBackend(posts: [postJson(1), postJson(2)]);
      final controller = AppController(
        api: backend.api,
        archiveStorage: MemoryStorage(),
      );
      await controller.archive.sync();
      backend.offline = true;

      await controller.refresh();

      expect(controller.posts.map((post) => post.id), ['2', '1']);
      expect(controller.error, isNull);
      expect(controller.offline, isTrue);
    });
  });
}
