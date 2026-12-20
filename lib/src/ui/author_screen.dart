import 'package:flutter/material.dart';

import '../models/post.dart';
import '../state/app_controller.dart';
import 'app_text.dart';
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
  late Future<List<Post>> _future = widget.controller.authorPosts(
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
              Navigator.of(context).popUntil((route) => route.isFirst);
            },
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: Listenable.merge([
          widget.controller,
          widget.controller.progress,
        ]),
        builder: (context, _) => FutureBuilder<List<Post>>(
          future: _future,
          builder: (context, snapshot) {
            final posts = snapshot.data ?? const <Post>[];
            return RefreshIndicator(
              onRefresh: () async {
                setState(() {
                  _future = widget.controller.authorPosts(widget.author.id);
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
                            UserAvatar(
                              url: widget.author.avatarUrl,
                              radius: 34,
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
                                        if (session.email != null)
                                          session.email!,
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
                            StatPill(
                              label: text.articles,
                              value: '${posts.length}',
                            ),
                            const SizedBox(width: 8),
                            StatPill(
                              label: text.views,
                              value:
                                  '${posts.fold<int>(0, (sum, post) => sum + post.views)}',
                            ),
                            const SizedBox(width: 8),
                            StatPill(
                              label: text.likes,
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
                        _future = widget.controller.authorPosts(
                          widget.author.id,
                        );
                      }),
                    ),
                  for (final (index, post) in posts.indexed)
                    Constrained(
                      child: PostCard(
                        controller: widget.controller,
                        post: post,
                        index: index + 1,
                        onAuthor: (_) {},
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
