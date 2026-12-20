import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../content/article_markdown.dart';
import '../models/post.dart';
import '../state/app_controller.dart';
import '../state/reading_paths.dart';
import 'app_text.dart';
import 'navigation.dart';
import 'path_screen.dart';
import 'widgets/common.dart';
import 'widgets/feed.dart';

/// Ways into the archive: most of the blog is worth reading years later.
class ExploreTab extends StatelessWidget {
  const ExploreTab({super.key, required this.controller});
  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final text = context.text;
    if (controller.archive.isEmpty) {
      return SliverFillRemaining(
        hasScrollBody: false,
        child: controller.archive.syncing || !controller.initialized
            ? const Center(child: CircularProgressIndicator())
            : ErrorState(
                message: controller.archive.error == null
                    ? text.exploreEmpty
                    : '${text.exploreEmpty}\n${controller.archive.error}',
                onRetry: controller.archive.sync,
              ),
      );
    }
    final today = controller.todaysArticle;
    final anniversaries = controller.weekAnniversaries;
    final year = DateTime.now().year;
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 32),
      sliver: SliverList.list(
        children: [
          Constrained(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SectionTitle(
                  text.articleOfTheDay,
                  trailing: TextButton.icon(
                    onPressed: () {
                      final post = controller.randomArticle();
                      if (post != null) openArticle(context, controller, post);
                    },
                    icon: const Icon(Icons.shuffle_rounded, size: 18),
                    label: Text(text.surpriseMe),
                  ),
                ),
                if (today != null) _Today(controller: controller, post: today),
                SectionTitle(text.readingPaths),
                for (final path in controller.paths)
                  _PathTile(controller: controller, path: path),
                if (anniversaries.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  HighlightRail(
                    title: text.thisWeekYearsAgo,
                    posts: anniversaries,
                    caption: (post) => text.yearsAgo(
                      (year - post.publishedAt.year).clamp(1, 100),
                    ),
                    onOpen: (post) => openArticle(context, controller, post),
                  ),
                ],
                _RecentComments(controller: controller),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Today extends StatelessWidget {
  const _Today({required this.controller, required this.post});
  final AppController controller;
  final Post post;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final date = DateFormat.yMMMd(context.text.locale).format(post.publishedAt);
    return Card(
      clipBehavior: Clip.antiAlias,
      margin: EdgeInsets.zero,
      child: InkWell(
        onTap: () => openArticle(context, controller, post),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 150,
              child: post.bannerUrl == null
                  ? const FallbackBanner()
                  : CachedNetworkImage(
                      imageUrl: post.bannerUrl!,
                      fit: BoxFit.cover,
                      placeholder: (_, _) => const FallbackBanner(),
                      errorWidget: (_, _, _) => const FallbackBanner(),
                    ),
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    post.title,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${post.author.username} · $date · '
                    '${post.readingMinutes} min',
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    excerpt(post.body),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Icons named by the file with the paths.
IconData pathIcon(String name) => switch (name) {
  'git' => Icons.account_tree_outlined,
  'docker' => Icons.directions_boat_outlined,
  'node' => Icons.hub_outlined,
  'javascript' => Icons.javascript_rounded,
  'angular' => Icons.web_outlined,
  'python' => Icons.terminal_rounded,
  'algorithms' => Icons.functions_rounded,
  'server' => Icons.dns_outlined,
  'rust' => Icons.settings_outlined,
  'ai' => Icons.psychology_outlined,
  _ => Icons.route_outlined,
};

class _PathTile extends StatelessWidget {
  const _PathTile({required this.controller, required this.path});
  final AppController controller;
  final ReadingPath path;

  @override
  Widget build(BuildContext context) {
    final text = context.text;
    final posts = path.resolve(controller.archive.byName);
    if (posts.isEmpty) return const SizedBox.shrink();
    final read = posts
        .where((post) => controller.progress.isRead(post.id))
        .length;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          ListTile(
            leading: Icon(
              read == posts.length ? Icons.verified : pathIcon(path.icon),
              color: Theme.of(context).colorScheme.primary,
            ),
            title: Text(
              path.title(text.languageCode),
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: Text(text.pathProgress(read, posts.length)),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => PathScreen(controller: controller, path: path),
              ),
            ),
          ),
          if (read > 0)
            LinearProgressIndicator(value: read / posts.length, minHeight: 2),
        ],
      ),
    );
  }
}

class _RecentComments extends StatelessWidget {
  const _RecentComments({required this.controller});
  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final text = context.text;
    final conversations = controller.conversations;
    if (conversations.recent.isEmpty) return const SizedBox.shrink();
    final unseen = conversations.unseen;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(
          text.recentComments,
          trailing: unseen.isEmpty
              ? null
              : TextButton.icon(
                  onPressed: conversations.markSeen,
                  icon: const Icon(Icons.done_all, size: 18),
                  label: Text(text.newReplies(unseen.length)),
                ),
        ),
        for (final item in conversations.recent.take(8))
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Badge(
              isLabelVisible: unseen.contains(item),
              child: UserAvatar(url: item.author.avatarUrl),
            ),
            title: Text(
              plainText(item.comment.body),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text(
              '${item.author.username} · ${item.postTitle}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            onTap: () => openArticleByName(context, controller, item.postName),
          ),
      ],
    );
  }
}
