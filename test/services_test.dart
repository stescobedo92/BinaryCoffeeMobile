import 'dart:convert';
import 'dart:io';

import 'package:binary_coffee_mobile/src/api/binary_coffee_api.dart';
import 'package:binary_coffee_mobile/src/models/podcast_episode.dart';
import 'package:binary_coffee_mobile/src/services/browser_login.dart';
import 'package:binary_coffee_mobile/src/state/login_answer.dart';
import 'package:binary_coffee_mobile/src/state/app_controller.dart';
import 'package:binary_coffee_mobile/src/state/podcast_controller.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_backend.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    // The binding blocks real connections; the loopback login needs them.
    HttpOverrides.global = null;
  });

  Future<(int, String)> visit(Uri uri) async {
    final client = HttpClient();
    final response = await (await client.getUrl(uri)).close();
    final body = await response.transform(utf8.decoder).join();
    client.close();
    return (response.statusCode, body);
  }

  group('sign in with the browser of the system', () {
    test('receives the token through a local address', () async {
      late Uri callback;
      final token = loginWithBrowser(
        open: (address) async {
          callback = Uri.parse(address);
          return true;
        },
        message: 'Vuelve a la app',
      );
      await pumpEventQueue();
      expect(callback.host, '127.0.0.1');
      expect(callback.scheme, 'http');

      expect((await visit(callback.replace(path: '/otro'))).$1, 404);
      final (status, page) = await visit(Uri.parse('$callback?token=abc'));

      expect(status, 200);
      expect(page, contains('Vuelve a la app'));
      expect(page, isNot(contains('abc')));
      expect(await token, 'abc');
    });

    test('gives up when the user never comes back', () async {
      final token = await loginWithBrowser(
        open: (_) async => true,
        message: '',
        timeout: const Duration(milliseconds: 30),
      );
      expect(token, isNull);
    });

    test('fails when there is no browser', () async {
      expect(
        await loginWithBrowser(open: (_) async => false, message: ''),
        isNull,
      );
    });

    test('the callback travels inside the GitHub address', () {
      final uri = FakeBackend().api.githubAuthorizeUri(
        callback: 'http://127.0.0.1:5000/x',
      );
      final redirect = Uri.parse(uri.queryParameters['redirect_uri']!);
      expect(redirect.queryParameters['redir'], 'http://127.0.0.1:5000/x');
      expect(redirect.queryParameters['tokenOn'], 'true');
    });
  });

  group('a link with a token', () {
    AppController controller() => AppController(
      api: FakeBackend(
        onGraphql: (query, _, _) => query.contains('me {')
            ? {
                'data': {
                  'me': {'id': '7', 'username': 'ana'},
                },
              }
            : null,
      ).api,
    );
    test('signs in when it answers the request of the user', () async {
      final app = controller();
      final callback = await app.beginLogin();
      expect(callback, startsWith('binarycoffee://auth/'));

      final done = await app.handleAuthRedirect(
        Uri.parse('$callback?token=JWT'),
      );

      expect(done, isTrue);
      expect(app.session?.username, 'ana');
    });

    test('is ignored when nobody started to sign in', () async {
      final app = controller();
      expect(
        await app.handleAuthRedirect(Uri.parse('binarycoffee://auth?token=J')),
        isFalse,
      );
      expect(app.session, isNull);
    });

    test('of somebody else is ignored while the user signs in', () async {
      final app = controller();
      final callback = await app.beginLogin();

      for (final link in [
        'binarycoffee://auth?token=EVIL',
        'binarycoffee://auth/guess?token=EVIL',
      ]) {
        expect(
          await app.handleAuthRedirect(Uri.parse(link)),
          isFalse,
          reason: link,
        );
      }
      expect(app.session, isNull);

      // The real answer still works after the attempts.
      expect(
        await app.handleAuthRedirect(Uri.parse('$callback?token=JWT')),
        isTrue,
      );
    });

    test('works only once', () async {
      final app = controller();
      final answer = Uri.parse('${await app.beginLogin()}?token=JWT');
      await app.handleAuthRedirect(answer);
      await app.logout();
      expect(await app.handleAuthRedirect(answer), isFalse);
    });

    test('each attempt has its own address', () async {
      final app = controller();
      expect(await app.beginLogin(), isNot(await app.beginLogin()));
    });

    test('is also recognised in the address of the web page', () {
      final answer = LoginAnswer.parse(
        Uri.parse('https://app.example/lector/#/login/abc?token=JWT'),
        page: Uri.parse('https://app.example/lector/'),
      );
      expect((answer?.request, answer?.token), ('abc', 'JWT'));
      expect(
        LoginAnswer.parse(
          Uri.parse('https://evil.example/#/login/abc?token=JWT'),
          page: Uri.parse('https://app.example/lector/'),
        ),
        isNull,
      );
    });
  });

  group('podcast', () {
    test('remembers the position of each episode', () async {
      final positions = EpisodePositions();
      positions.save(
        'a',
        const Duration(minutes: 12),
        total: const Duration(hours: 1),
      );
      positions.save(
        'b',
        const Duration(minutes: 3),
        total: const Duration(hours: 1),
      );
      await positions.flush();

      final restarted = EpisodePositions();
      await restarted.load();
      expect(restarted.of('a'), const Duration(minutes: 12));
      expect(restarted.of('b'), const Duration(minutes: 3));
      expect(restarted.of('c'), Duration.zero);
    });

    test('a finished episode starts again from the beginning', () {
      final positions = EpisodePositions()
        ..save(
          'a',
          const Duration(minutes: 30),
          total: const Duration(hours: 1),
        )
        ..save(
          'a',
          const Duration(minutes: 59, seconds: 45),
          total: const Duration(hours: 1),
        );
      expect(positions.of('a'), Duration.zero);
    });

    test('the feed is read with its dates, accents and durations', () async {
      final api = BinaryCoffeeApi(
        client: MockClient(
          (_) async => http.Response.bytes(
            utf8.encode(_feed),
            200,
            headers: {'content-type': 'application/rss+xml'},
          ),
        ),
      );
      final PodcastEpisode episode =
          (await api.getEspacioBinarioEpisodes()).single;
      expect(episode.title, 'Programación en Cuba');
      expect(episode.publishedAt.toUtc(), DateTime.utc(2023, 4, 10, 2, 0, 55));
      expect(episode.duration, const Duration(minutes: 41, seconds: 7));
    });
  });
}

const _feed = '''
<?xml version="1.0" encoding="UTF-8"?>
<rss xmlns:itunes="http://www.itunes.com/dtds/podcast-1.0.dtd"><channel>
<item><title>Programación en Cuba</title>
<pubDate>Mon, 10 Apr 2023 02:00:55 GMT</pubDate>
<enclosure url="https://a.b/1.mp3" type="audio/mpeg"/>
<itunes:duration>00:41:07</itunes:duration></item>
</channel></rss>''';
