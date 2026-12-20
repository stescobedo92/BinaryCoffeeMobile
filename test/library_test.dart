import 'dart:async';

import 'package:binary_coffee_mobile/src/api/binary_coffee_api.dart';
import 'package:binary_coffee_mobile/src/models/post.dart';
import 'package:binary_coffee_mobile/src/state/app_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_backend.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  Post post(int id) => Post.fromJson(postJson(id));

  test('a saved article survives opening many others', () async {
    final controller = AppController(api: FakeBackend().api);
    await controller.toggleFavorite(post(1));

    for (var id = 2; id <= 60; id++) {
      await controller.markOpened(post(id));
    }

    expect(controller.favoritePosts.map((p) => p.id), ['1']);
    expect(controller.favoritePosts.single.body, 'Contenido');
  });

  test('a saved article that is also in the feed is listed once', () async {
    final backend = FakeBackend(posts: [postJson(1), postJson(2)]);
    final controller = AppController(api: backend.api);
    await controller.refresh();

    await controller.toggleFavorite(controller.posts.first);
    await controller.markOpened(controller.posts.first);

    expect(controller.favoritePosts.map((p) => p.id), ['1']);
    expect(controller.readHistoryPosts.map((p) => p.id), ['1']);
  });

  test('a slow earlier search does not leak into the latest one', () async {
    final slow = Completer<void>();
    final controller = AppController(api: _SlowSearchApi(slow.future));

    final first = controller.setSearch('lento');
    final second = controller.setSearch('rapido');
    await second;
    slow.complete();
    await first;

    expect(controller.posts.map((p) => p.title), ['rapido']);
    expect(controller.loading, isFalse);
  });

  group('new articles notice', () {
    test('searching does not announce new articles', () async {
      final backend = FakeBackend(
        posts: [
          postJson(1, title: 'Rust'),
          postJson(2, title: 'Docker'),
        ],
      );
      final controller = AppController(api: backend.api);
      await controller.refresh();

      await controller.setSearch('docker');
      expect(controller.posts.single.title, 'Docker');
      expect(controller.newPostName, isNull);

      await controller.setSearch('');
      expect(controller.newPostName, isNull);
    });

    test('a really new article is announced', () async {
      final backend = FakeBackend(posts: [postJson(1)]);
      final controller = AppController(api: backend.api);
      await controller.refresh();

      backend.posts = [postJson(9), ...backend.posts];
      await controller.refresh();

      expect(controller.newPostName, 'articulo-9');
    });
  });
}

class _SlowSearchApi extends BinaryCoffeeApi {
  _SlowSearchApi(this.gate);
  final Future<void> gate;

  @override
  Future<List<Post>> getPosts({
    int limit = 12,
    int start = 0,
    String search = '',
    String tag = '',
    List<String> tags = const [],
    String authorId = '',
    List<String> sort = const ['publishedAt:desc'],
  }) async {
    if (search == 'lento') await gate;
    return [Post.fromJson(postJson(1, title: search))];
  }
}
