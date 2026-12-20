import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../state/app_controller.dart';
import '../state/author_stats.dart';
import 'app_text.dart';
import 'navigation.dart';
import 'widgets/common.dart';

/// Results of the articles of the user.
class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key, required this.controller});
  final AppController controller;

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  late Future<AuthorStats> _stats = _load();

  Future<AuthorStats> _load() async {
    final user = widget.controller.session;
    if (user == null) return AuthorStats.of(const []);
    return AuthorStats.of(await widget.controller.authorPosts(user.id));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(context.text.stats)),
    body: FutureBuilder(
      future: _stats,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return ErrorState(
            message: snapshot.error.toString(),
            onRetry: () => setState(() {
              _stats = _load();
            }),
          );
        }
        final stats = snapshot.data;
        if (stats == null) {
          return const Center(child: CircularProgressIndicator());
        }
        if (stats.articles == 0) {
          return Center(child: Text(context.text.noArticles));
        }
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [Constrained(child: _content(context, stats))],
        );
      },
    ),
  );

  Widget _content(BuildContext context, AuthorStats stats) {
    final text = context.text;
    final number = NumberFormat.decimalPattern(text.locale);
    Widget row(List<(String, int)> values) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        spacing: 8,
        children: [
          for (final (label, value) in values)
            StatPill(label: label, value: number.format(value)),
        ],
      ),
    );
    Widget chips(Iterable<String> labels) => Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [for (final label in labels) Chip(label: Text(label))],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        row([
          (text.articles, stats.articles),
          (text.views, stats.views),
          (text.averageViews, stats.averageViews),
        ]),
        row([
          (text.likes, stats.likes),
          (text.comments, stats.comments),
          (text.writtenMinutes, stats.readingMinutes),
        ]),
        SectionTitle(text.mostViewed),
        for (final post in stats.mostViewed)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(post.title),
            trailing: Text(
              number.format(post.views),
              style: Theme.of(context).textTheme.titleSmall,
            ),
            onTap: () => openArticle(context, widget.controller, post),
          ),
        if (stats.topTags.isNotEmpty) ...[
          SectionTitle(text.topTags),
          chips([for (final (tag, count) in stats.topTags) '$tag · $count']),
        ],
        SectionTitle(text.byYear),
        chips([
          for (final MapEntry(:key, :value) in stats.byYear.entries)
            '$key · $value',
        ]),
      ],
    );
  }
}
