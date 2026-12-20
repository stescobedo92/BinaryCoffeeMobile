import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:intl/intl.dart';
import 'package:xml/xml.dart';

import '../models/draft.dart';
import '../models/podcast_episode.dart';
import '../models/post.dart';
import '../models/recent_comment.dart';
import '../models/user_session.dart';

class BinaryCoffeeApi {
  BinaryCoffeeApi({http.Client? client}) : _client = client ?? http.Client();

  static const apiUrl = 'https://api.binarycoffee.dev';
  static const graphqlUrl = '$apiUrl/graphql';
  static const siteUrl = 'https://binarycoffee.dev';
  static const dashboardUrl = 'https://binarycoffee.dev/dashboard';
  static const githubClientId = 'c37fad75ee13b3261065';
  static const appAuthCallback = 'binarycoffee://auth';
  static const espacioBinarioSpotifyUrl =
      'https://open.spotify.com/show/4Qj5q7Y76QLCtmPaWYv4Yk';
  static const espacioBinarioFeedUrl =
      'https://anchor.fm/s/1c6df2b0/podcast/rss';
  static const espacioBinarioArtworkUrl =
      'https://d3t3ozftmdmh3i.cloudfront.net/production/podcast_uploaded/4669676/4669676-1586574061149-68b8b3e2af157.jpg';

  final http.Client _client;

  Future<List<Post>> getPosts({
    int limit = 12,
    int start = 0,
    String search = '',
    String tag = '',
    List<String> tags = const [],
    String authorId = '',
    List<String> sort = const ['publishedAt:desc'],
  }) async {
    final filters = <String, dynamic>{
      'enable': {'eq': true},
      if (search.trim().isNotEmpty)
        'or': [
          {
            'title': {'containsi': search.trim()},
          },
          {
            'body': {'containsi': search.trim()},
          },
        ],
      if (tag.isNotEmpty || tags.isNotEmpty)
        'tags': {
          'name': tags.isEmpty ? {'eq': tag} : {'in': tags},
        },
      if (authorId.isNotEmpty)
        'author': {
          'id': {'eq': authorId},
        },
    };
    final data = await _graphql(_postsQuery, {
      'limit': limit,
      'start': start,
      'sort': sort,
      'filters': filters,
    });
    return ((data['posts']?['data'] as List<dynamic>?) ?? const [])
        .map((item) => Post.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<List<Tag>> getTags() async {
    final data = await _graphql(
      'query { tags(pagination: { limit: 100 }) { data { id, attributes { name } } } }',
    );
    return ((data['tags']?['data'] as List<dynamic>?) ?? const [])
        .map((item) => Tag.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<Post?> getPostByName(String name) async {
    final data = await _graphql(_postDetailQuery, {'name': name});
    final posts = (data['posts']?['data'] as List<dynamic>?) ?? const [];
    return posts.isEmpty
        ? null
        : Post.fromJson(posts.first as Map<String, dynamic>);
  }

  Future<List<Post>> getTopPosts({
    String metric = 'views',
    int limit = 6,
  }) async {
    return getPosts(limit: limit, sort: ['$metric:desc', 'publishedAt:desc']);
  }

  /// Every article of the author, newest first.
  Future<List<Post>> getAuthorPosts(String authorId) async {
    const pageSize = 50;
    final posts = <Post>[];
    while (true) {
      final page = await getPosts(
        limit: pageSize,
        start: posts.length,
        authorId: authorId,
      );
      posts.addAll(page);
      if (page.length < pageSize) return posts;
    }
  }

  Future<UserSession> getMe(String jwt) async {
    final data = await _graphql(
      'query { me { id, username, email, confirmed, blocked, role { id name description type } } }',
      const {},
      jwt,
    );
    return UserSession.fromMe(data['me'] as Map<String, dynamic>, jwt);
  }

  /// Ids of the articles the user likes, as known by the server.
  Future<Set<String>> getLikedPostIds(String userId, String jwt) async {
    const pageSize = 100;
    final ids = <String>{};
    for (var start = 0; ; start += pageSize) {
      final data = await _graphql(_likedPostsQuery, {
        'user': userId,
        'limit': pageSize,
        'start': start,
      }, jwt);
      final page = (data['opinions']?['data'] as List<dynamic>?) ?? const [];
      for (final item in page) {
        final id = item['attributes']?['post']?['data']?['id']?.toString();
        if (id != null) ids.add(id);
      }
      if (page.length < pageSize) return ids;
    }
  }

  Future<void> likePost(String postId, String userId, String jwt) async {
    await _graphql(
      r'mutation($post: ID!, $user: ID!) { createOpinion(data: { post: $post, user: $user, type: "like" }) { data { id } } }',
      {'post': postId, 'user': userId},
      jwt,
    );
  }

  /// The server resolves the opinion to delete from the id of the article.
  Future<void> unlikePost(String postId, String jwt) async {
    await _graphql(
      r'mutation($post: ID!) { deleteOpinion(id: $post) { data { id } } }',
      {'post': postId},
      jwt,
    );
  }

  Future<void> createComment(String postId, String body, String jwt) async {
    await _graphql(
      r'mutation($data: CommentInput!) { createComment(data: $data) { data { id } } }',
      {
        'data': {'body': body, 'post': postId},
      },
      jwt,
    );
  }

  /// Saves a disabled article, only visible for its author. Returns its id.
  Future<String> saveDraft(
    String jwt, {
    String? id,
    required String title,
    required String body,
    required List<String> tagIds,
    String? bannerId,
  }) async {
    final input = {
      'title': title,
      'body': body,
      'enable': false,
      'tags': tagIds,
      'banner': bannerId,
    };
    final data = id == null
        ? await _graphql(
            r'mutation($data: PostInput!) { createPost(data: $data) { data { id } } }',
            {'data': input},
            jwt,
          )
        : await _graphql(
            r'mutation($id: ID!, $data: PostInput!) { updatePost(id: $id, data: $data) { data { id } } }',
            {'id': id, 'data': input},
            jwt,
          );
    final saved = data[id == null ? 'createPost' : 'updatePost'];
    return saved['data']['id'].toString();
  }

  Future<List<Draft>> getDrafts(String userId, String jwt) async {
    final data = await _graphql(_draftsQuery, {'author': userId}, jwt);
    return [
      for (final item in (data['posts']?['data'] as List<dynamic>?) ?? const [])
        _draftFrom(item as Map<String, dynamic>),
    ];
  }

  Draft _draftFrom(Map<String, dynamic> json) {
    final attributes = json['attributes'] as Map<String, dynamic>;
    final banner = attributes['banner'] as Map<String, dynamic>?;
    return Draft(
      localId: 'r${json['id']}',
      remoteId: json['id'].toString(),
      title: attributes['title'] as String? ?? '',
      body: attributes['body'] as String? ?? '',
      tagIds: [
        for (final tag
            in (attributes['tags']?['data'] as List<dynamic>?) ?? const [])
          tag['id'].toString(),
      ],
      bannerId: banner?['data']?['id']?.toString(),
      bannerUrl: MediaAsset.fromJson(banner).best,
      synced: true,
      updatedAt:
          DateTime.tryParse(attributes['updatedAt'] as String? ?? '') ??
          DateTime.now(),
    );
  }

  Future<({String id, String url})> uploadImage(
    Uint8List bytes,
    String fileName,
    String jwt,
  ) async {
    final extension = fileName.split('.').last.toLowerCase();
    final request =
        http.MultipartRequest('POST', Uri.parse('$apiUrl/api/upload'))
          ..headers['Authorization'] = 'Bearer $jwt'
          ..files.add(
            http.MultipartFile.fromBytes(
              'files',
              bytes,
              filename: fileName,
              contentType: MediaType('image', switch (extension) {
                'png' || 'gif' || 'webp' => extension,
                _ => 'jpeg',
              }),
            ),
          );
    final response = await http.Response.fromStream(
      await _client.send(request),
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw BinaryCoffeeApiException(
        'HTTP ${response.statusCode}',
        unauthorized: response.statusCode == 401,
      );
    }
    final file = (jsonDecode(response.body) as List<dynamic>).first;
    final url = file['url'] as String;
    return (
      id: file['id'].toString(),
      url: url.startsWith('http') ? url : '$apiUrl$url',
    );
  }

  Future<List<RecentComment>> getRecentComments({int limit = 15}) async {
    final data = await _graphql(_recentCommentsQuery, {'limit': limit});
    return [
      for (final item in (data['recentComments'] as List<dynamic>?) ?? const [])
        if (item['post']?['data'] case final Map<String, dynamic> post)
          RecentComment(
            comment: Comment.fromJson({
              'id': '${item['createdAt']}',
              'attributes': item,
            }),
            postId: post['id'].toString(),
            postName: post['attributes']['name'] as String? ?? '',
            postTitle: post['attributes']['title'] as String? ?? '',
          ),
    ];
  }

  Future<void> subscribe(String email, String jwt) async {
    await _graphql(
      r'mutation($email: String!) { subscribe(email: $email) { verified } }',
      {'email': email},
      jwt,
    );
  }

  Future<List<PodcastEpisode>> getEspacioBinarioEpisodes() async {
    final response = await _client.get(Uri.parse(espacioBinarioFeedUrl));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw BinaryCoffeeApiException('HTTP ${response.statusCode}');
    }
    final document = XmlDocument.parse(
      utf8.decode(response.bodyBytes, allowMalformed: true),
    );
    final channelImage =
        document
            .findAllElements('image')
            .firstOrNull
            ?.getElement('url')
            ?.innerText
            .trim() ??
        document
            .findAllElements('itunes:image')
            .firstOrNull
            ?.getAttribute('href');
    return document
        .findAllElements('item')
        .map((item) {
          final enclosure = item.getElement('enclosure');
          final guid = item.getElement('guid')?.innerText.trim();
          final title = item.getElement('title')?.innerText.trim() ?? 'Episode';
          final audioUrl = enclosure?.getAttribute('url') ?? '';
          final publishedAt = _parsePodcastDate(
            item.getElement('pubDate')?.innerText,
          );
          return PodcastEpisode(
            id: guid?.isNotEmpty == true ? guid! : audioUrl,
            title: title,
            description: _plainText(
              item.getElement('description')?.innerText ??
                  item.getElement('itunes:summary')?.innerText ??
                  '',
            ),
            audioUrl: audioUrl,
            publishedAt: publishedAt ?? DateTime.fromMillisecondsSinceEpoch(0),
            duration: _parseDuration(
              item.getElement('itunes:duration')?.innerText,
            ),
            imageUrl: channelImage ?? espacioBinarioArtworkUrl,
            episodeNumber: int.tryParse(
              item.getElement('itunes:episode')?.innerText.trim() ?? '',
            ),
          );
        })
        .where((episode) => episode.audioUrl.isNotEmpty)
        .toList();
  }

  /// [callback] is the address that receives the session token.
  Uri githubAuthorizeUri({String callback = appAuthCallback}) {
    final redirect = Uri.parse(
      '$dashboardUrl/provider/github',
    ).replace(queryParameters: {'tokenOn': 'true', 'redir': callback});
    return Uri.https('github.com', '/login/oauth/authorize', {
      'client_id': githubClientId,
      'scope': 'read:user read:email read:follow',
      'redirect_uri': redirect.toString(),
    });
  }

  Future<Map<String, dynamic>> _graphql(
    String query, [
    Map<String, dynamic> variables = const {},
    String? jwt,
  ]) async {
    final response = await _client.post(
      Uri.parse(graphqlUrl),
      headers: {
        'Content-Type': 'application/json',
        if (jwt != null && jwt.isNotEmpty) 'Authorization': 'Bearer $jwt',
      },
      body: jsonEncode({'query': query, 'variables': variables}),
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw BinaryCoffeeApiException(
        'HTTP ${response.statusCode}',
        unauthorized: response.statusCode == 401,
      );
    }
    final decoded = jsonDecode(response.body) as Map<String, dynamic>;
    final errors = decoded['errors'] as List<dynamic>?;
    if (errors != null && errors.isNotEmpty) {
      throw BinaryCoffeeApiException(
        errors.first['message']?.toString() ?? 'GraphQL error',
      );
    }
    return decoded['data'] as Map<String, dynamic>;
  }

  static Duration? _parseDuration(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    final parts = value.trim().split(':').map(int.tryParse).toList();
    if (parts.any((part) => part == null)) return null;
    if (parts.length == 3) {
      return Duration(hours: parts[0]!, minutes: parts[1]!, seconds: parts[2]!);
    }
    if (parts.length == 2) {
      return Duration(minutes: parts[0]!, seconds: parts[1]!);
    }
    if (parts.length == 1) return Duration(seconds: parts[0]!);
    return null;
  }

  static DateTime? _parsePodcastDate(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    final trimmed = value.trim();
    return DateTime.tryParse(trimmed) ??
        DateFormat(
          'EEE, dd MMM yyyy HH:mm:ss z',
          'en_US',
        ).tryParseUtc(trimmed)?.toLocal();
  }

  static String _plainText(String value) => value
      .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
      .replaceAll(RegExp(r'</p>', caseSensitive: false), '\n')
      .replaceAll(RegExp(r'<[^>]+>'), '')
      .replaceAll('&nbsp;', ' ')
      .replaceAll('&amp;', '&')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'")
      .replaceAll(RegExp(r'\n{3,}'), '\n\n')
      .trim();
}

class BinaryCoffeeApiException implements Exception {
  BinaryCoffeeApiException(this.message, {this.unauthorized = false});
  final String message;

  /// The session token is missing, expired or revoked.
  final bool unauthorized;

  @override
  String toString() => message;
}

const _postsQuery = r'''
query($limit: Int, $start: Int, $sort: [String], $filters: PostFiltersInput) {
  posts(pagination: { limit: $limit, start: $start }, sort: $sort, filters: $filters) {
    data {
      id
      attributes {
        title name body views likes comments readingTime createdAt publishedAt
        banner { data { attributes { url, formats } } }
        author { data { id, attributes { username, avatarUrl, avatar { data { attributes { url, formats } } } } } }
        tags { data { id, attributes { name } } }
      }
    }
  }
}
''';

const _postDetailQuery = r'''
query($name: String!) {
  posts(filters: { name: { eq: $name } }) {
    data {
      id
      attributes {
        title name body views likes comments readingTime createdAt publishedAt
        banner { data { attributes { url, formats } } }
        author { data { id, attributes { username, avatarUrl, avatar { data { attributes { url, formats } } } } } }
        tags { data { id, attributes { name } } }
        commentsList {
          data {
            id
            attributes {
              body
              createdAt
              user {
                data {
                  attributes {
                    username
                    avatarUrl
                    avatar { data { attributes { url, formats } } }
                  }
                }
              }
            }
          }
        }
      }
    }
  }
}
''';

const _likedPostsQuery = r'''
query($user: ID!, $limit: Int, $start: Int) {
  opinions(
    pagination: { limit: $limit, start: $start }
    filters: { type: { eq: "like" }, user: { id: { eq: $user } } }
  ) {
    data { attributes { post { data { id } } } }
  }
}
''';

const _draftsQuery = r'''
query($author: ID!) {
  posts(
    publicationState: PREVIEW
    pagination: { limit: 50 }
    sort: ["updatedAt:desc"]
    filters: {
      author: { id: { eq: $author } }
      or: [{ enable: { eq: false } }, { enable: { null: true } }]
    }
  ) {
    data {
      id
      attributes {
        title body updatedAt
        banner { data { id attributes { url formats } } }
        tags { data { id attributes { name } } }
      }
    }
  }
}
''';

const _recentCommentsQuery = r'''
query($limit: Int) {
  recentComments(limit: $limit) {
    body createdAt
    user { data { id attributes { username avatarUrl avatar { data { attributes { url formats } } } } } }
    post { data { id attributes { title name } } }
  }
}
''';
