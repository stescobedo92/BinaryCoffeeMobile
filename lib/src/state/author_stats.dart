import '../models/post.dart';

/// What the articles of an author have achieved.
class AuthorStats {
  const AuthorStats({
    required this.articles,
    required this.views,
    required this.likes,
    required this.comments,
    required this.readingMinutes,
    required this.mostViewed,
    required this.topTags,
    required this.byYear,
  });

  factory AuthorStats.of(List<Post> posts) {
    int sum(int Function(Post post) value) =>
        posts.fold(0, (total, post) => total + value(post));
    final tags = <String, int>{};
    final years = <int, int>{};
    for (final post in posts) {
      years.update(
        post.publishedAt.year,
        (count) => count + 1,
        ifAbsent: () => 1,
      );
      for (final tag in post.tags) {
        tags.update(tag.name, (count) => count + 1, ifAbsent: () => 1);
      }
    }
    return AuthorStats(
      articles: posts.length,
      views: sum((post) => post.views),
      likes: sum((post) => post.likes),
      comments: sum((post) => post.comments),
      readingMinutes: (sum((post) => post.readingTime ?? 0) / 60).round(),
      mostViewed: ([
        ...posts,
      ]..sort((a, b) => b.views.compareTo(a.views))).take(5).toList(),
      topTags:
          ([for (final MapEntry(:key, :value) in tags.entries) (key, value)]
                ..sort((a, b) {
                  final byCount = b.$2.compareTo(a.$2);
                  return byCount != 0 ? byCount : a.$1.compareTo(b.$1);
                }))
              .take(6)
              .toList(),
      byYear: {
        for (final year in years.keys.toList()..sort()) year: years[year]!,
      },
    );
  }

  final int articles;
  final int views;
  final int likes;
  final int comments;
  final int readingMinutes;
  final List<Post> mostViewed;
  final List<(String, int)> topTags;
  final Map<int, int> byYear;

  int get averageViews => articles == 0 ? 0 : (views / articles).round();
}
