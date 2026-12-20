import 'dart:async';

import 'package:binary_coffee_mobile/src/api/binary_coffee_api.dart';
import 'package:binary_coffee_mobile/src/models/post.dart';
import 'package:binary_coffee_mobile/src/models/user_session.dart';
import 'package:binary_coffee_mobile/src/state/app_controller.dart';
import 'package:binary_coffee_mobile/src/state/archive.dart';
import 'package:binary_coffee_mobile/src/state/session_store.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_backend.dart';

UserSession session() =>
    UserSession(id: '7', username: 'ana', email: 'ana@example.com', jwt: 'JWT');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  group('session token', () {
    test('is kept in secure storage, never in preferences', () async {
      final store = SessionStore();
      await store.save(session());

      final prefs = await SharedPreferences.getInstance();
      final stored = {for (final key in prefs.getKeys()) key: prefs.get(key)};
      expect(stored.toString(), isNot(contains('JWT')));
      expect((await store.load())?.jwt, 'JWT');
    });

    test('from an older version is moved out of preferences', () async {
      SharedPreferences.setMockInitialValues({
        'session.jwt': 'OLD',
        'session.username': 'ana',
        'session.id': '7',
      });

      final loaded = await SessionStore().load();

      final prefs = await SharedPreferences.getInstance();
      expect(loaded?.jwt, 'OLD');
      expect(prefs.getString('session.jwt'), isNull);
      expect((await SessionStore().load())?.jwt, 'OLD');
    });

    test('is removed on sign out', () async {
      final store = SessionStore();
      await store.save(session());
      await store.clear();

      expect(await store.load(), isNull);
      expect(await const FlutterSecureStorage().readAll(), isEmpty);
    });

    test('that takes forever to unlock does not block the app', () async {
      final controller = AppController(
        api: FakeBackend(posts: [postJson(1)]).api,
        store: _LockedStore(),
        archiveStorage: _NoStorage(),
      );

      await controller.init().timeout(const Duration(seconds: 5));

      expect(controller.posts, hasLength(1));
      expect(controller.session, isNull);
    });

    test('arrives later and brings the likes of the user', () async {
      final store = SessionStore();
      await store.save(session());
      final backend = FakeBackend(
        onGraphql: (query, _, _) => query.contains('opinions(')
            ? {
                'data': {
                  'opinions': {
                    'data': [
                      {
                        'attributes': {
                          'post': {
                            'data': {'id': '3'},
                          },
                        },
                      },
                    ],
                  },
                },
              }
            : null,
      );
      final controller = AppController(
        api: backend.api,
        store: store,
        archiveStorage: _NoStorage(),
      );

      await controller.init();
      await pumpEventQueue();

      expect(controller.session?.username, 'ana');
      expect(controller.likedPostIds, {'3'});
    });

    test('expired in the server signs the user out', () async {
      final controller = AppController(
        api: BinaryCoffeeApi(
          client: MockClient(
            (_) async => http.Response(
              '{"data":null,"error":{"status":401,'
              '"message":"Missing or invalid credentials"}}',
              401,
            ),
          ),
        ),
      )..session = session();

      await expectLater(
        controller.like(Post.fromJson(postJson(1))),
        throwsA(
          isA<BinaryCoffeeApiException>().having(
            (e) => e.unauthorized,
            'unauthorized',
            isTrue,
          ),
        ),
      );
      expect(controller.session, isNull);
    });
  });

  group('likes', () {
    test('use the opinion mutations the server offers today', () async {
      final backend = FakeBackend(posts: [postJson(1, likes: 4)]);
      final controller = AppController(api: backend.api)..session = session();
      await controller.refresh();
      backend.graphqlBodies.clear();

      await controller.like(controller.posts.single);
      expect(controller.likedPostIds, {'1'});
      expect(controller.posts.single.likes, 5);

      await controller.like(controller.posts.single);
      expect(controller.likedPostIds, isEmpty);
      expect(controller.posts.single.likes, 4);

      expect(backend.graphqlBodies, hasLength(2));
      expect(backend.graphqlBodies.first['query'], contains('createOpinion'));
      expect(backend.graphqlBodies.first['variables'], {
        'post': '1',
        'user': '7',
      });
      expect(backend.graphqlBodies.last['query'], contains('deleteOpinion'));
      expect(backend.graphqlBodies.last['variables'], {'post': '1'});
    });

    test('given on the website show up after signing in', () async {
      final backend = FakeBackend(
        onGraphql: (query, variables, _) {
          if (query.contains('opinions(')) {
            return {
              'data': {
                'opinions': {
                  'data': [
                    for (final id in ['3', '8'])
                      {
                        'attributes': {
                          'post': {
                            'data': {'id': id},
                          },
                        },
                      },
                  ],
                },
              },
            };
          }
          if (query.contains('me {')) {
            return {
              'data': {
                'me': {'id': '7', 'username': 'ana'},
              },
            };
          }
          return null;
        },
      );
      final controller = AppController(api: backend.api);

      await controller.loginWithJwt('JWT');

      expect(controller.likedPostIds, {'3', '8'});
    });
  });

  test('subscribing asks for the fields the server requires', () async {
    final backend = FakeBackend();
    await backend.api.subscribe('ana@example.com', 'JWT');
    expect(backend.queries.single, matches(r'subscribe\(.*\)\s*\{\s*verified'));
  });

  test('article queries never ask for the email of the author', () async {
    final backend = FakeBackend(posts: [postJson(1)]);
    await backend.api.getPosts();
    await backend.api.getPostByName('articulo-1');
    expect(backend.queries, hasLength(2));
    expect(backend.queries.join(), isNot(contains('email')));
  });
}

class _LockedStore extends SessionStore {
  @override
  Future<UserSession?> load() => Completer<UserSession?>().future;
}

class _NoStorage implements ArchiveStorage {
  @override
  Future<String?> read() async => null;
  @override
  Future<void> write(String content) async {}
}
