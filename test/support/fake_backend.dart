import 'dart:convert';

import 'package:binary_coffee_mobile/src/api/binary_coffee_api.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

typedef GraphqlHandler =
    Map<String, dynamic>? Function(
      String query,
      Map<String, dynamic> variables,
      http.Request request,
    );

/// In-memory stand-in for api.binarycoffee.dev: only the network is replaced,
/// the real [BinaryCoffeeApi] builds the requests and parses the answers.
class FakeBackend {
  FakeBackend({this.onGraphql, List<Map<String, dynamic>>? posts})
    : posts = posts ?? [];

  GraphqlHandler? onGraphql;
  List<Map<String, dynamic>> posts;
  final List<Map<String, dynamic>> graphqlBodies = [];
  final List<http.BaseRequest> requests = [];

  /// When true every request fails as if the device were offline.
  bool offline = false;

  late final BinaryCoffeeApi api = BinaryCoffeeApi(client: MockClient(_handle));

  Iterable<String> get queries =>
      graphqlBodies.map((body) => body['query'] as String);

  Future<http.Response> _handle(http.Request request) async {
    if (offline) throw http.ClientException('offline');
    requests.add(request);
    if (request.url.path != '/graphql') return http.Response('', 404);
    final body = jsonDecode(request.body) as Map<String, dynamic>;
    graphqlBodies.add(body);
    final query = body['query'] as String;
    final variables = (body['variables'] as Map<String, dynamic>?) ?? const {};
    final custom = onGraphql?.call(query, variables, request);
    if (custom != null) return _json(custom);
    if (query.contains('posts(')) return _json({'data': _posts(variables)});
    if (query.contains('tags(')) {
      return _json({
        'data': {
          'tags': {'data': <dynamic>[]},
        },
      });
    }
    return _json({'data': <String, dynamic>{}});
  }

  Map<String, dynamic> _posts(Map<String, dynamic> variables) {
    final filters = (variables['filters'] as Map<String, dynamic>?) ?? const {};
    final name = variables['name'] as String?;
    final either = (filters['or'] as List<dynamic>?)?.cast<Map>();
    final word = either?.first['title']['containsi'] as String?;
    final authorId =
        ((filters['author'] as Map<String, dynamic>?)?['id']
            as Map<String, dynamic>?)?['eq'];
    final matching = posts.where((post) {
      final attributes = post['attributes'] as Map<String, dynamic>;
      if (name != null && attributes['name'] != name) return false;
      if (word != null &&
          !'${attributes['title']} ${attributes['body']}'
              .toLowerCase()
              .contains(word.toLowerCase())) {
        return false;
      }
      if (authorId != null &&
          (attributes['author'] as Map)['data']['id'] != authorId) {
        return false;
      }
      return true;
    }).toList();
    if (variables['sort'] case ['publishedAt:desc', ...]) {
      matching.sort(
        (a, b) => (b['attributes']['publishedAt'] as String).compareTo(
          a['attributes']['publishedAt'] as String,
        ),
      );
    }
    final start = (variables['start'] as int?) ?? 0;
    final limit = (variables['limit'] as int?) ?? 100;
    return {
      'posts': {
        'meta': {
          'pagination': {'total': matching.length},
        },
        'data': matching.skip(start).take(limit).toList(),
      },
    };
  }

  http.Response _json(Map<String, dynamic> body) => http.Response.bytes(
    utf8.encode(jsonEncode(body)),
    200,
    headers: {'content-type': 'application/json'},
  );
}

/// Builds an article the way Strapi 4 serialises it.
Map<String, dynamic> postJson(
  int id, {
  String? title,
  String? name,
  String body = 'Contenido',
  int views = 0,
  int likes = 0,
  int comments = 0,
  int readingTime = 60,
  String authorId = '1',
  String username = 'autor',
  List<String> tags = const [],
  DateTime? publishedAt,
  List<Map<String, dynamic>> commentsList = const [],
}) => {
  'id': '$id',
  'attributes': {
    'title': title ?? 'Articulo $id',
    'name': name ?? 'articulo-$id',
    'body': body,
    'views': '$views',
    'likes': '$likes',
    'comments': '$comments',
    'readingTime': '$readingTime',
    'publishedAt': (publishedAt ?? DateTime.utc(2020, 1, 1 + id))
        .toIso8601String(),
    'banner': {'data': null},
    'author': {
      'data': {
        'id': authorId,
        'attributes': {
          'username': username,
          'email': '$username@example.com',
          'avatarUrl': 'https://example.com/$username.png',
        },
      },
    },
    'tags': {
      'data': [
        for (final (index, tag) in tags.indexed)
          {
            'id': '${index + 1}',
            'attributes': {'name': tag},
          },
      ],
    },
    'commentsList': {'data': commentsList},
  },
};
