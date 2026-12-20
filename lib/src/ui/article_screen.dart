import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api/binary_coffee_api.dart';
import '../models/post.dart';
import '../state/app_controller.dart';
import 'app_text.dart';
import 'widgets/common.dart';

class PostDetailScreen extends StatefulWidget {
  const PostDetailScreen({
    super.key,
    required this.controller,
    required this.post,
  });

  final AppController controller;
  final Post post;

  @override
  State<PostDetailScreen> createState() => _PostDetailScreenState();
}

class _PostDetailScreenState extends State<PostDetailScreen> {
  late Future<Post?> _future = widget.controller.getPostDetail(widget.post);
  final _commentController = TextEditingController();
  bool _readingMode = false;
  double _fontSize = 15;

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = context.text;
    return Scaffold(
      appBar: AppBar(
        title: Text(text.article),
        actions: [
          IconButton(
            tooltip: _readingMode ? text.normalView : text.readingMode,
            onPressed: () => setState(() => _readingMode = !_readingMode),
            icon: Icon(
              _readingMode ? Icons.view_agenda : Icons.menu_book_outlined,
            ),
          ),
          IconButton(
            tooltip: text.share,
            onPressed: () => SharePlus.instance.share(
              ShareParams(
                text:
                    '${widget.post.title}\n${BinaryCoffeeApi.siteUrl}/post/${widget.post.name}',
              ),
            ),
            icon: const Icon(Icons.ios_share_outlined),
          ),
          IconButton(
            onPressed: () => launchUrl(
              Uri.parse('${BinaryCoffeeApi.siteUrl}/post/${widget.post.name}'),
            ),
            icon: const Icon(Icons.open_in_new),
          ),
        ],
      ),
      body: FutureBuilder<Post?>(
        future: _future,
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            if (snapshot.hasError) {
              return ErrorState(
                message: snapshot.error.toString(),
                onRetry: () => setState(() {
                  _future = widget.controller.api.getPostByName(
                    widget.post.name,
                  );
                }),
              );
            }
            return const Center(child: CircularProgressIndicator());
          }
          final post = snapshot.data!;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Constrained(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (!_readingMode && post.bannerUrl != null)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: CachedNetworkImage(
                          imageUrl: post.bannerUrl!,
                          height: 190,
                          width: double.infinity,
                          fit: BoxFit.cover,
                          errorWidget: (_, _, _) => FallbackBanner(),
                        ),
                      ),
                    const SizedBox(height: 14),
                    Text(
                      post.title,
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${post.author.username} · ${post.readingMinutes} ${text.minRead} · ${DateFormat.yMMMd(text.locale).format(post.publishedAt)}',
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 10,
                      children: [
                        Metric(
                          icon: Icons.visibility_outlined,
                          label: '${post.views}',
                        ),
                        Metric(
                          icon: Icons.favorite_border,
                          label: '${post.likes}',
                        ),
                        Metric(
                          icon: Icons.chat_bubble_outline,
                          label: '${post.comments}',
                        ),
                      ],
                    ),
                    if (_readingMode) ...[
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          const Icon(Icons.format_size, size: 18),
                          Expanded(
                            child: Slider(
                              min: 13,
                              max: 21,
                              divisions: 8,
                              value: _fontSize,
                              onChanged: (value) =>
                                  setState(() => _fontSize = value),
                            ),
                          ),
                        ],
                      ),
                    ],
                    const Divider(height: 28),
                    MarkdownBody(
                      data: post.body,
                      styleSheet:
                          MarkdownStyleSheet.fromTheme(
                            Theme.of(context),
                          ).copyWith(
                            p: Theme.of(context).textTheme.bodyLarge?.copyWith(
                              fontSize: _fontSize,
                              height: _readingMode ? 1.62 : 1.42,
                            ),
                          ),
                    ),
                    const Divider(height: 32),
                    Text(
                      text.commentsCount(post.commentsList.length),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    if (post.commentsList.isEmpty) Text(text.noComments),
                    ...post.commentsList.map(
                      (comment) => ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: CircleAvatar(
                          backgroundImage: NetworkImage(
                            comment.author.avatarUrl ??
                                'https://github.com/${comment.author.username}.png?size=64',
                          ),
                        ),
                        title: Text(comment.author.username),
                        subtitle: Text(comment.body),
                      ),
                    ),
                    if (widget.controller.session != null) ...[
                      const SizedBox(height: 12),
                      TextField(
                        controller: _commentController,
                        minLines: 2,
                        maxLines: 5,
                        decoration: InputDecoration(
                          hintText: text.writeComment,
                        ),
                      ),
                      const SizedBox(height: 8),
                      FilledButton.icon(
                        onPressed: () async {
                          final body = _commentController.text.trim();
                          if (body.isEmpty) return;
                          await widget.controller.comment(post, body);
                          _commentController.clear();
                          setState(
                            () => _future = widget.controller.getPostDetail(
                              widget.post,
                            ),
                          );
                        },
                        icon: const Icon(Icons.send_outlined),
                        label: Text(text.comment),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
