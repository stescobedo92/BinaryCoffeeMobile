import 'dart:convert';
import 'dart:io';

import 'package:binary_coffee_mobile/src/models/post.dart';
import 'package:binary_coffee_mobile/src/state/author_stats.dart';
import 'package:binary_coffee_mobile/src/state/conversations.dart';
import 'package:binary_coffee_mobile/src/state/daily_article.dart';
import 'package:binary_coffee_mobile/src/state/reading_paths.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_backend.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('daily article', () {
    final posts = [for (var i = 1; i <= 30; i++) Post.fromJson(postJson(i))];

    test('reminders start at the next occurrence of the hour', () {
      final before = dailyPlan(
        posts,
        from: DateTime(2026, 12, 20, 8),
        hour: 9,
        days: 3,
      );
      expect(before.map((pick) => pick.when), [
        DateTime(2026, 12, 20, 9),
        DateTime(2026, 12, 21, 9),
        DateTime(2026, 12, 22, 9),
      ]);

      final after = dailyPlan(
        posts,
        from: DateTime(2026, 12, 20, 9, 1),
        hour: 9,
        days: 1,
      );
      expect(after.single.when, DateTime(2026, 12, 21, 9));
    });

    test('each reminder brings the article of its day', () {
      final plan = dailyPlan(
        posts,
        from: DateTime(2026, 12, 20),
        hour: 9,
        days: 10,
      );
      expect({for (final pick in plan) pick.post.id}, hasLength(10));
    });

    test('there is nothing to schedule without articles', () {
      expect(
        dailyPlan(const [], from: DateTime(2026), hour: 9, days: 5),
        isEmpty,
      );
    });
  });

  test('author statistics add up all the articles', () {
    final stats = AuthorStats.of([
      Post.fromJson(
        postJson(
          1,
          views: 100,
          likes: 4,
          comments: 1,
          readingTime: 120,
          tags: ['git', 'linux'],
          publishedAt: DateTime(2020, 5),
        ),
      ),
      Post.fromJson(
        postJson(
          2,
          views: 300,
          likes: 1,
          comments: 5,
          readingTime: 60,
          tags: ['git'],
          publishedAt: DateTime(2021, 5),
        ),
      ),
    ]);

    expect(
      (stats.articles, stats.views, stats.likes, stats.comments),
      (2, 400, 5, 6),
    );
    expect(stats.averageViews, 200);
    expect(stats.readingMinutes, 3);
    expect(stats.mostViewed.map((post) => post.id), ['2', '1']);
    expect(stats.topTags.first, ('git', 2));
    expect(stats.byYear, {2020: 1, 2021: 1});
  });

  test('author statistics of somebody without articles are zero', () {
    expect(AuthorStats.of(const []).averageViews, 0);
  });

  group('reading paths', () {
    final file = File('assets/data/reading_paths.json');

    test('the bundled file is valid and repeats no article in a path', () {
      final paths = parseReadingPaths(file.readAsStringSync());
      expect(paths, isNotEmpty);
      expect({for (final path in paths) path.id}, hasLength(paths.length));
      for (final path in paths) {
        expect(path.title('es'), isNotEmpty);
        expect(path.title('en'), isNotEmpty);
        expect(path.articles.length, greaterThanOrEqualTo(3));
        expect(path.articles.toSet(), hasLength(path.articles.length));
      }
    });

    test('articles that are no longer in the blog are left out', () {
      final path = parseReadingPaths(
        jsonEncode([
          {
            'id': 'x',
            'icon': 'git',
            'title': {'es': 'Equis', 'en': 'X'},
            'description': {'es': 'd', 'en': 'd'},
            'articles': ['articulo-1', 'borrado', 'articulo-2'],
          },
        ]),
      ).single;
      final posts = {
        for (var i = 1; i <= 2; i++) 'articulo-$i': Post.fromJson(postJson(i)),
      };

      final resolved = path.resolve((name) => posts[name]);

      expect(resolved.map((post) => post.id), ['1', '2']);
    });
  });

  group('conversations', () {
    Map<String, dynamic> comment(
      String user,
      String postId,
      String createdAt,
    ) => {
      'body': 'Hola',
      'createdAt': createdAt,
      'user': {
        'data': {
          'id': user,
          'attributes': {'username': 'user$user', 'avatarUrl': null},
        },
      },
      'post': {
        'data': {
          'id': postId,
          'attributes': {'title': 'Post $postId', 'name': 'post-$postId'},
        },
      },
    };

    test('announces answers only in followed articles', () async {
      var comments = [comment('2', '10', '2026-01-01T10:00:00.000Z')];
      final backend = FakeBackend(
        onGraphql: (query, _, _) => query.contains('recentComments')
            ? {
                'data': {'recentComments': comments},
              }
            : null,
      );
      final conversations = Conversations(api: backend.api);
      await conversations.load();
      await conversations.follow('10');
      await conversations.refresh(userId: '7');
      await conversations.markSeen();

      comments = [
        comment('3', '10', '2026-01-02T10:00:00.000Z'),
        comment('7', '10', '2026-01-02T11:00:00.000Z'),
        comment('3', '99', '2026-01-02T12:00:00.000Z'),
        ...comments,
      ];
      await conversations.refresh(userId: '7');

      expect(conversations.recent, hasLength(4));
      expect(conversations.unseen.map((c) => (c.author.username, c.postName)), [
        ('user3', 'post-10'),
      ]);

      await conversations.markSeen();
      expect(conversations.unseen, isEmpty);
    });
  });
}
