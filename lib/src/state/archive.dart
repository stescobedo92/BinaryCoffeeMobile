import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../api/binary_coffee_api.dart';
import '../content/article_markdown.dart';
import '../models/post.dart';
import 'archive_storage.dart';

export 'archive_storage.dart' show ArchiveStorage;

class SearchHit {
  const SearchHit({required this.post, required this.snippet});
  final Post post;

  /// Part of the body around the match, empty when only the title matches.
  final String snippet;
}

/// The whole blog on the device. All the Markdown takes less than 1 MB, so it
/// is kept in memory: searching it needs no database.
class ArticleArchive extends ChangeNotifier {
  ArticleArchive({
    required this.api,
    ArchiveStorage? storage,
    DateTime Function()? clock,
  }) : _storage = storage ?? createArchiveStorage(),
       _now = clock ?? DateTime.now;

  static const _pageSize = 50;
  static const _maxAge = Duration(days: 7);

  final BinaryCoffeeApi api;
  final ArchiveStorage _storage;
  final DateTime Function() _now;

  List<Post> _posts = const [];
  final Map<String, Post> _byId = {};
  final Map<String, Post> _byName = {};
  final Map<String, _SearchText> _searchText = {};

  DateTime? syncedAt;
  bool syncing = false;
  String? error;

  /// Newest first.
  List<Post> get posts => _posts;
  bool get isEmpty => _posts.isEmpty;
  bool get isNotEmpty => _posts.isNotEmpty;
  Post? byId(String id) => _byId[id];
  Post? byName(String name) => _byName[name];

  Future<void> load() async {
    try {
      final raw = await _storage.read();
      if (raw == null) return;
      final json = jsonDecode(raw) as Map<String, dynamic>;
      _replace([
        for (final post in json['posts'] as List<dynamic>)
          Post.fromJson(post as Map<String, dynamic>),
      ]);
      syncedAt = DateTime.tryParse(json['syncedAt'] as String? ?? '');
      notifyListeners();
    } catch (error) {
      debugPrint('Ignoring damaged archive: $error');
    }
  }

  /// Downloads the blog when the copy is missing, old or behind the feed.
  Future<void> syncIfNeeded({String? latestPostId}) async {
    final last = syncedAt;
    final outdated = last == null || _now().difference(last) > _maxAge;
    final behind = latestPostId != null && !_byId.containsKey(latestPostId);
    if (outdated || behind) await sync();
  }

  Future<void> sync() async {
    if (syncing) return;
    syncing = true;
    error = null;
    notifyListeners();
    try {
      final downloaded = <Post>[];
      while (true) {
        final page = await api.getPosts(
          limit: _pageSize,
          start: downloaded.length,
        );
        downloaded.addAll(page);
        if (page.length < _pageSize) break;
      }
      if (downloaded.isNotEmpty) {
        _replace(downloaded);
        syncedAt = _now();
        await _storage.write(
          jsonEncode({
            'syncedAt': syncedAt!.toIso8601String(),
            'posts': [for (final post in _posts) post.toJson()],
          }),
        );
      }
    } catch (e) {
      error = e.toString();
    } finally {
      syncing = false;
      notifyListeners();
    }
  }

  void _replace(List<Post> posts) {
    _posts = List.unmodifiable(
      [...posts]..sort((a, b) => b.publishedAt.compareTo(a.publishedAt)),
    );
    _byId
      ..clear()
      ..addEntries(_posts.map((post) => MapEntry(post.id, post)));
    _byName
      ..clear()
      ..addEntries(_posts.map((post) => MapEntry(post.name, post)));
    _searchText.clear();
  }

  /// Articles that contain every word, best matches first.
  List<SearchHit> search(
    String query, {
    Set<String> tags = const {},
    String? authorId,
  }) {
    final words = foldText(
      query,
    ).split(RegExp(r'\s+')).where((word) => word.isNotEmpty).toSet();
    if (words.isEmpty) return const [];
    final hits = <({SearchHit hit, double score})>[];
    for (final post in filter(tags: tags, authorId: authorId)) {
      final text = _searchText[post.id] ??= _SearchText(post);
      var score = 0.0;
      for (final word in words) {
        final inBody = word.allMatches(text.body).length;
        final points =
            (text.title.contains(word) ? 20 : 0) +
            (text.tags.contains(word) ? 8 : 0) +
            (inBody == 0 ? 0 : 1 + log(inBody));
        if (points == 0) {
          score = 0;
          break;
        }
        score += points;
      }
      if (score > 0) {
        hits.add((
          hit: SearchHit(post: post, snippet: text.around(words)),
          score: score,
        ));
      }
    }
    hits.sort((a, b) {
      final byScore = b.score.compareTo(a.score);
      return byScore != 0
          ? byScore
          : b.hit.post.publishedAt.compareTo(a.hit.post.publishedAt);
    });
    return [for (final entry in hits) entry.hit];
  }

  Iterable<Post> filter({Set<String> tags = const {}, String? authorId}) =>
      _posts.where(
        (post) =>
            (tags.isEmpty || post.tags.any((tag) => tags.contains(tag.name))) &&
            (authorId == null || post.author.id == authorId),
      );

  /// Articles that share tags. A rare tag ("wireguard") says much more about
  /// the subject than a common one ("hack").
  List<Post> relatedTo(Post post, {int limit = 4}) {
    final uses = <String, int>{};
    for (final other in _posts) {
      for (final tag in other.tags) {
        uses.update(tag.name, (count) => count + 1, ifAbsent: () => 1);
      }
    }
    final names = {for (final tag in post.tags) tag.name};
    final scored = <({Post post, double score})>[];
    for (final other in _posts) {
      if (other.id == post.id) continue;
      var score = 0.0;
      for (final tag in other.tags) {
        if (names.contains(tag.name)) {
          score += 1 + log(_posts.length / uses[tag.name]!);
        }
      }
      if (score > 0) scored.add((post: other, score: score));
    }
    scored.sort((a, b) {
      final byScore = b.score.compareTo(a.score);
      return byScore != 0 ? byScore : b.post.views.compareTo(a.post.views);
    });
    return [for (final entry in scored.take(limit)) entry.post];
  }
}

class _SearchText {
  _SearchText(Post post)
    : title = foldText(post.title),
      tags = foldText(post.tags.map((tag) => tag.name).join(' ')),
      original = plainText(post.body) {
    body = foldText(original);
  }

  final String title;
  final String tags;
  final String original;
  late final String body;

  String around(Set<String> words) {
    var first = -1;
    for (final word in words) {
      final index = body.indexOf(word);
      if (index >= 0 && (first < 0 || index < first)) first = index;
    }
    if (first < 0) return '';
    // Folding keeps the length, so positions match the original text.
    var start = max(0, first - 60);
    if (start > 0) start = original.indexOf(' ', start) + 1;
    if (start > first) start = first;
    final end = min(original.length, start + 180);
    return '${start > 0 ? '… ' : ''}${original.substring(start, end).trim()}'
        '${end < original.length ? '…' : ''}';
  }
}

const _accents = {
  'á': 'a', 'à': 'a', 'ä': 'a', 'â': 'a', 'ã': 'a', //
  'é': 'e', 'è': 'e', 'ë': 'e', 'ê': 'e',
  'í': 'i', 'ì': 'i', 'ï': 'i', 'î': 'i',
  'ó': 'o', 'ò': 'o', 'ö': 'o', 'ô': 'o', 'õ': 'o',
  'ú': 'u', 'ù': 'u', 'ü': 'u', 'û': 'u',
  'ñ': 'n', 'ç': 'c',
};

/// Lower case without accents, one character for each original one.
String foldText(String text) {
  final result = StringBuffer();
  for (var i = 0; i < text.length; i++) {
    final lower = text[i].toLowerCase();
    final char = lower.length == 1 ? lower : text[i];
    result.write(_accents[char] ?? char);
  }
  return result.toString();
}

/// The same article for everybody during the whole day. Each one appears once
/// before any of them repeats.
Post? articleOfTheDay(List<Post> posts, DateTime date) {
  if (posts.isEmpty) return null;
  final shuffled = [...posts]
    ..sort((a, b) {
      final byHash = _stableHash(a.id).compareTo(_stableHash(b.id));
      return byHash != 0 ? byHash : a.id.compareTo(b.id);
    });
  return shuffled[_dayNumber(date) % shuffled.length];
}

/// Days since 1970 in the local calendar, free of daylight saving jumps.
int _dayNumber(DateTime date) =>
    DateTime.utc(date.year, date.month, date.day).millisecondsSinceEpoch ~/
    Duration.millisecondsPerDay;

/// [String.hashCode] may change between platforms; this one does not.
int _stableHash(String text) {
  var hash = 17;
  for (final unit in 'bc:$text'.codeUnits) {
    hash = (hash * 31 + unit) % 1000003;
  }
  return (hash * 7919) % 1000003;
}

/// Articles published around this date in previous years.
List<Post> anniversaries(List<Post> posts, DateTime today) {
  final day = DateTime.utc(today.year, today.month, today.day);
  return [
    for (final post in posts)
      if (post.publishedAt.toLocal() case final published
          when [today.year - 1, today.year, today.year + 1].any((year) {
            final moment = DateTime.utc(year, published.month, published.day);
            return year > published.year &&
                day.difference(moment).inDays.abs() <= 3;
          }))
        post,
  ];
}
