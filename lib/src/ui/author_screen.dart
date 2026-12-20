import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../api/binary_coffee_api.dart';
import '../models/post.dart';
import '../state/app_controller.dart';
import 'app_text.dart';
import 'article_screen.dart';
import 'widgets/common.dart';
import 'widgets/feed.dart';

class AuthorDetailScreen extends StatefulWidget {
  const AuthorDetailScreen({
    super.key,
    required this.controller,
    required this.author,
  });

  final AppController controller;
  final Author author;

  @override
  State<AuthorDetailScreen> createState() => _AuthorDetailScreenState();
}

class _AuthorDetailScreenState extends State<AuthorDetailScreen> {
  late Future<List<Post>> _future = widget.controller.api.getAuthorPosts(
    widget.author.id,
  );

  @override
  Widget build(BuildContext context) {
    final text = context.text;
    final isMe = widget.controller.session?.id == widget.author.id;
    final session = widget.controller.session;
    return Scaffold(
      appBar: AppBar(
        title: Text(isMe ? text.myProfile : widget.author.username),
        actions: [
          IconButton(
            tooltip: text.filterPosts,
            icon: const Icon(Icons.filter_alt_outlined),
            onPressed: () {
              widget.controller.filterByAuthor(widget.author);
              Navigator.pop(context);
            },
          ),
        ],
      ),
      body: FutureBuilder<List<Post>>(
        future: _future,
        builder: (context, snapshot) {
          final posts = snapshot.data ?? const <Post>[];
          return RefreshIndicator(
            onRefresh: () async {
              setState(() {
                _future = widget.controller.api.getAuthorPosts(
                  widget.author.id,
                );
              });
              await _future;
            },
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
              children: [
                Constrained(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 34,
                            backgroundImage: NetworkImage(
                              widget.author.avatarUrl ??
                                  'https://github.com/${widget.author.username}.png?size=128',
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  widget.author.username,
                                  style: Theme.of(context)
                                      .textTheme
                                      .headlineSmall
                                      ?.copyWith(fontWeight: FontWeight.w900),
                                ),
                                if (isMe && session != null)
                                  Text(
                                    [
                                      if (session.email != null) session.email!,
                                      if (session.roleName != null)
                                        session.roleName!,
                                      if (session.confirmed == true)
                                        text.confirmed,
                                    ].join(' · '),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          StatPill(label: 'Posts', value: '${posts.length}'),
                          const SizedBox(width: 8),
                          StatPill(
                            label: 'Views',
                            value:
                                '${posts.fold<int>(0, (sum, post) => sum + post.views)}',
                          ),
                          const SizedBox(width: 8),
                          StatPill(
                            label: 'Likes',
                            value:
                                '${posts.fold<int>(0, (sum, post) => sum + post.likes)}',
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                    ],
                  ),
                ),
                if (snapshot.connectionState == ConnectionState.waiting)
                  const Padding(
                    padding: EdgeInsets.all(28),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                if (snapshot.hasError)
                  ErrorState(
                    message: snapshot.error.toString(),
                    onRetry: () => setState(() {
                      _future = widget.controller.api.getAuthorPosts(
                        widget.author.id,
                      );
                    }),
                  ),
                for (var i = 0; i < posts.length; i++)
                  Constrained(
                    child: PostCard(
                      post: posts[i],
                      index: i + 1,
                      signedIn: widget.controller.session != null,
                      favorite: widget.controller.favoritePostIds.contains(
                        posts[i].id,
                      ),
                      liked: widget.controller.likedPostIds.contains(
                        posts[i].id,
                      ),
                      onAuthor: (_) {},
                      onLike: () => widget.controller.like(posts[i]),
                      onFavorite: () =>
                          widget.controller.toggleFavorite(posts[i]),
                      onShare: () => SharePlus.instance.share(
                        ShareParams(
                          text:
                              '${posts[i].title}\n${BinaryCoffeeApi.siteUrl}/post/${posts[i].name}',
                        ),
                      ),
                      onOpen: () {
                        widget.controller.markOpened(posts[i]);
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => PostDetailScreen(
                              controller: widget.controller,
                              post: posts[i],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}
