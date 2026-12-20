import 'package:flutter/material.dart';

import '../state/app_controller.dart';
import '../state/reading_paths.dart';
import 'app_text.dart';
import 'navigation.dart';
import 'widgets/common.dart';

class PathScreen extends StatelessWidget {
  const PathScreen({super.key, required this.controller, required this.path});
  final AppController controller;
  final ReadingPath path;

  @override
  Widget build(BuildContext context) {
    final text = context.text;
    return Scaffold(
      appBar: AppBar(title: Text(path.title(text.languageCode))),
      body: ListenableBuilder(
        listenable: Listenable.merge([controller.archive, controller.progress]),
        builder: (context, _) => ListView(
          padding: const EdgeInsets.all(16),
          children: [Constrained(child: _content(context))],
        ),
      ),
    );
  }

  Widget _content(BuildContext context) {
    final text = context.text;
    final theme = Theme.of(context);
    final progress = controller.progress;
    final posts = path.resolve(controller.archive.byName);
    final read = posts.where((post) => progress.isRead(post.id)).length;
    final next = posts.where((post) => !progress.isRead(post.id)).firstOrNull;
    final started = read > 0 || (next != null && progress.of(next.id) > 0);
    final minutes = posts.fold(0, (sum, post) => sum + post.readingMinutes);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(path.description(text.languageCode)),
        const SizedBox(height: 14),
        LinearProgressIndicator(
          value: posts.isEmpty ? 0 : read / posts.length,
          minHeight: 6,
          borderRadius: BorderRadius.circular(3),
        ),
        const SizedBox(height: 6),
        Text(
          '${text.pathProgress(read, posts.length)} · $minutes min',
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 14),
        if (next == null)
          Row(
            children: [
              Icon(Icons.verified, color: theme.colorScheme.primary),
              const SizedBox(width: 8),
              Text(text.pathFinished),
            ],
          )
        else
          FilledButton.icon(
            onPressed: () => openArticle(context, controller, next, path: path),
            icon: const Icon(Icons.play_arrow_rounded),
            label: Text(started ? text.continuePath : text.startPath),
          ),
        const SizedBox(height: 12),
        for (final (index, post) in posts.indexed)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: CircleAvatar(
              radius: 15,
              child: progress.isRead(post.id)
                  ? const Icon(Icons.check_rounded, size: 18)
                  : Text('${index + 1}', style: const TextStyle(fontSize: 12)),
            ),
            title: Text(post.title),
            subtitle: Text('${post.readingMinutes} min'),
            onTap: () => openArticle(context, controller, post, path: path),
          ),
      ],
    );
  }
}
