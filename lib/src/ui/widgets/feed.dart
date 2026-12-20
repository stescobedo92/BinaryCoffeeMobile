import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../models/post.dart';
import '../../state/app_controller.dart';
import '../../state/reading_progress.dart';
import '../app_text.dart';
import '../navigation.dart';
import 'common.dart';

class FeedHeader extends StatelessWidget {
  const FeedHeader({
    super.key,
    required this.controller,
    required this.searchController,
    required this.onSearch,
    required this.onFilters,
  });

  final AppController controller;
  final TextEditingController searchController;
  final ValueChanged<String> onSearch;
  final VoidCallback onFilters;

  @override
  Widget build(BuildContext context) {
    final text = context.text;
    return Constrained(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color:
                      controller.selectedTag.isEmpty &&
                          controller.selectedTags.isEmpty
                      ? Theme.of(context).dividerColor.withValues(alpha: .35)
                      : Theme.of(context).colorScheme.primary,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: .08),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: TextField(
                controller: searchController,
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
                  hintText: text.searchArticles,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 15),
                  suffixIcon: IconButton(
                    tooltip: text.filters,
                    onPressed: onFilters,
                    icon: Badge(
                      isLabelVisible:
                          controller.selectedTag.isNotEmpty ||
                          controller.selectedTags.isNotEmpty,
                      smallSize: 8,
                      child: const Icon(Icons.tune_rounded),
                    ),
                  ),
                ),
                onChanged: onSearch,
              ),
            ),
            if (controller.selectedTag.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: InputChip(
                  label: Text(controller.selectedTag),
                  avatar: const Icon(Icons.sell_outlined, size: 16),
                  onDeleted: () => controller.toggleTag(controller.selectedTag),
                ),
              ),
            if (controller.selectedTags.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (final tag in controller.selectedTags)
                      InputChip(
                        label: Text(tag),
                        avatar: const Icon(Icons.sell_outlined, size: 16),
                        onDeleted: () => controller.toggleAdvancedTag(tag),
                      ),
                  ],
                ),
              ),
            if (controller.recentSearches.isNotEmpty &&
                controller.search.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: SizedBox(
                  height: 34,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: controller.recentSearches.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      final search = controller.recentSearches[index];
                      return ActionChip(
                        avatar: const Icon(Icons.history, size: 15),
                        label: Text(search),
                        onPressed: () {
                          searchController.text = search;
                          onSearch(search);
                        },
                      );
                    },
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class FilterSheet extends StatelessWidget {
  const FilterSheet({super.key, required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final text = context.text;
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  text.filterByTag,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                if (controller.selectedTag.isNotEmpty ||
                    controller.selectedTags.isNotEmpty)
                  TextButton(
                    onPressed: controller.clearTags,
                    child: Text(text.clear),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Flexible(
              child: SingleChildScrollView(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: controller.tags.map((tag) {
                    final selected = controller.selectedTag == tag.name;
                    return FilterChip(
                      selected:
                          selected ||
                          controller.selectedTags.contains(tag.name),
                      label: Text(tag.name),
                      onSelected: (_) {
                        controller.toggleAdvancedTag(tag.name);
                      },
                    );
                  }).toList(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class HighlightRail extends StatelessWidget {
  const HighlightRail({
    super.key,
    required this.title,
    required this.posts,
    required this.onOpen,
    this.caption,
    this.progress,
  });

  final String title;
  final List<Post> posts;
  final ValueChanged<Post> onOpen;

  /// Text above each title, its position by default.
  final String Function(Post post)? caption;

  /// Shows how much was read instead of the metrics.
  final double Function(Post post)? progress;

  @override
  Widget build(BuildContext context) {
    if (posts.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8, top: 4),
          child: Text(
            title,
            style: Theme.of(
              context,
            ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
          ),
        ),
        SizedBox(
          height: 118,
          // The cards paint on this surface, which cuts them at its edges.
          child: Material(
            type: MaterialType.transparency,
            clipBehavior: Clip.hardEdge,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: posts.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (context, index) {
                final post = posts[index];
                return SizedBox(
                  width: 250,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => onOpen(post),
                    child: Ink(
                      decoration: BoxDecoration(
                        color: Theme.of(context).cardColor,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: Theme.of(
                            context,
                          ).dividerColor.withValues(alpha: .35),
                        ),
                      ),
                      padding: const EdgeInsets.all(10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            caption?.call(post) ?? '#${index + 1}',
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.primary,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            post.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          const Spacer(),
                          if (progress != null)
                            LinearProgressIndicator(
                              value: progress!(post),
                              minHeight: 4,
                              borderRadius: BorderRadius.circular(2),
                            )
                          else
                            Row(
                              children: [
                                Metric(
                                  icon: Icons.visibility_outlined,
                                  label: '${post.views}',
                                ),
                                const SizedBox(width: 10),
                                Metric(
                                  icon: Icons.chat_bubble_outline,
                                  label: '${post.comments}',
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 10),
      ],
    );
  }
}

/// Card of an article, the same in every list of the app.
class PostCard extends StatelessWidget {
  const PostCard({
    super.key,
    required this.controller,
    required this.post,
    this.index,
    this.onAuthor,
  });

  final AppController controller;
  final Post post;
  final int? index;

  /// By default opens the author; pass a function to replace it.
  final ValueChanged<Author>? onAuthor;

  @override
  Widget build(BuildContext context) {
    final text = context.text;
    final theme = Theme.of(context);
    final signedIn = controller.session != null;
    final favorite = controller.favoritePostIds.contains(post.id);
    final liked = controller.likedPostIds.contains(post.id);
    final read = controller.progress.isRead(post.id);
    final progress = controller.progress.of(post.id);
    final snippet = controller.snippets[post.id];
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => openArticle(context, controller, post),
        child: Column(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (index != null)
                  Container(
                    width: 34,
                    constraints: const BoxConstraints(minHeight: 120),
                    color: theme.colorScheme.primary.withValues(alpha: 0.10),
                    alignment: Alignment.topCenter,
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
                      '$index',
                      style: TextStyle(
                        color: theme.colorScheme.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (post.bannerUrl != null) ...[
                          ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: CachedNetworkImage(
                              imageUrl: post.bannerUrl!,
                              height: 82,
                              width: double.infinity,
                              fit: BoxFit.cover,
                              placeholder: (_, _) => const FallbackBanner(),
                              errorWidget: (_, _, _) => const FallbackBanner(),
                            ),
                          ),
                          const SizedBox(height: 8),
                        ],
                        Text(
                          post.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: theme.colorScheme.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Row(
                          children: [
                            UserAvatar(url: post.author.avatarUrl, radius: 9),
                            const SizedBox(width: 6),
                            Flexible(
                              child: InkWell(
                                onTap: () => onAuthor != null
                                    ? onAuthor!(post.author)
                                    : openAuthor(
                                        context,
                                        controller,
                                        post.author,
                                      ),
                                child: Text(
                                  post.author.username,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '${DateFormat.yMMMd(text.locale).format(post.publishedAt)}'
                              ' · ${post.readingMinutes} min',
                              style: theme.textTheme.bodySmall,
                            ),
                            if (read) ...[
                              const SizedBox(width: 6),
                              Tooltip(
                                message: text.read,
                                child: Icon(
                                  Icons.check_circle,
                                  size: 14,
                                  color: theme.colorScheme.primary,
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          snippet ?? excerpt(post.body),
                          maxLines: snippet == null ? 2 : 4,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall,
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Metric(
                              icon: Icons.visibility_outlined,
                              label: '${post.views}',
                            ),
                            const SizedBox(width: 12),
                            InkWell(
                              onTap: signedIn
                                  ? () => guard(
                                      context,
                                      () => controller.like(post),
                                    )
                                  : null,
                              child: Metric(
                                icon: liked
                                    ? Icons.favorite
                                    : Icons.favorite_border,
                                label: '${post.likes}',
                                faded: !signedIn,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Metric(
                              icon: Icons.chat_bubble_outline,
                              label: '${post.comments}',
                            ),
                            const Spacer(),
                            IconButton(
                              tooltip: favorite ? text.removeSaved : text.save,
                              visualDensity: VisualDensity.compact,
                              icon: Icon(
                                favorite
                                    ? Icons.bookmark
                                    : Icons.bookmark_border,
                                size: 18,
                              ),
                              onPressed: () => controller.toggleFavorite(post),
                            ),
                            IconButton(
                              tooltip: text.share,
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(
                                Icons.ios_share_outlined,
                                size: 18,
                              ),
                              onPressed: () => sharePost(post),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            if (!read && progress >= ReadingProgress.started)
              LinearProgressIndicator(value: progress, minHeight: 2),
          ],
        ),
      ),
    );
  }
}

String excerpt(String markdown) {
  final clean = markdown
      .replaceAll(RegExp(r'<[^>]+>|\]\([^)]*\)'), '')
      .replaceAll(RegExp(r'[#*_`>\[\]()!]'), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  return clean.length > 180 ? '${clean.substring(0, 180)}...' : clean;
}
