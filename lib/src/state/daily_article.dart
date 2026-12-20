import '../models/post.dart';
import 'archive.dart';

typedef DailyPick = ({DateTime when, Post post});

/// Article of the day for the next [days], at [hour] o'clock.
List<DailyPick> dailyPlan(
  List<Post> posts, {
  required DateTime from,
  required int hour,
  required int days,
}) {
  if (posts.isEmpty) return const [];
  final first = DateTime(from.year, from.month, from.day, hour);
  final offset = first.isAfter(from) ? 0 : 1;
  return [
    for (var i = 0; i < days; i++)
      _pick(
        posts,
        DateTime(from.year, from.month, from.day + offset + i, hour),
      ),
  ];
}

DailyPick _pick(List<Post> posts, DateTime moment) =>
    (when: moment, post: articleOfTheDay(posts, moment)!);
