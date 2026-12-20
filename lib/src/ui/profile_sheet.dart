import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../models/post.dart';
import '../state/app_controller.dart';
import 'app_text.dart';
import 'github_auth_screen.dart';
import 'widgets/common.dart';

class ProfileSheet extends StatefulWidget {
  const ProfileSheet({super.key, required this.controller});

  final AppController controller;

  @override
  State<ProfileSheet> createState() => _ProfileSheetState();
}

class _ProfileSheetState extends State<ProfileSheet> {
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final session = widget.controller.session;
    final text = context.text;
    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.viewInsetsOf(context).bottom + 16,
      ),
      child: AnimatedBuilder(
        animation: widget.controller,
        builder: (context, _) => ListView(
          shrinkWrap: true,
          children: [
            if (session != null) ...[
              ListTile(
                leading: CircleAvatar(
                  backgroundImage: NetworkImage(
                    session.avatarUrl ??
                        'https://github.com/${session.username}.png?size=96',
                  ),
                ),
                title: Text(session.username),
                subtitle: Text(
                  [
                    if (session.email != null) session.email!,
                    if (session.roleName != null) session.roleName!,
                    if (session.confirmed == true) text.confirmed,
                  ].join(' · '),
                ),
              ),
              SwitchListTile(
                value: widget.controller.notificationsEnabled,
                onChanged: widget.controller.setNotifications,
                title: Text(text.localNotifications),
                secondary: const Icon(Icons.notifications_outlined),
              ),
              ListTile(
                leading: const Icon(Icons.article_outlined),
                title: Text(text.myPosts),
                onTap: () => _openMyPosts(context),
              ),
              ListTile(
                leading: const Icon(Icons.query_stats_outlined),
                title: Text(text.stats),
                onTap: () => _openStats(context),
              ),
              ListTile(
                leading: const Icon(Icons.mail_outline),
                title: Text(text.subscribe),
                onTap: () => _run(() => widget.controller.subscribe()),
              ),
              ListTile(
                leading: const Icon(Icons.logout),
                title: Text(text.logout),
                onTap: () => widget.controller.logout(),
              ),
            ] else ...[
              Text(text.signIn, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 6),
              Text(
                text.signInCopy,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).hintColor,
                ),
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(54),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                onPressed: _busy
                    ? null
                    : () async {
                        setState(() => _busy = true);
                        try {
                          if (!mounted) return;
                          await Navigator.of(context).push(
                            MaterialPageRoute(
                              fullscreenDialog: true,
                              builder: (_) => GitHubAuthScreen(
                                controller: widget.controller,
                              ),
                            ),
                          );
                        } finally {
                          if (mounted) setState(() => _busy = false);
                        }
                      },
                icon: const FaIcon(FontAwesomeIcons.github),
                label: Text(text.continueGithub),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
      if (mounted) showSnack(context, context.text.done);
    } catch (e) {
      if (mounted) showSnack(context, e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _openMyPosts(BuildContext context) {
    Navigator.pop(context);
    widget.controller.filterByAuthor(
      Author(
        id: widget.controller.session!.id,
        username: widget.controller.session!.username,
      ),
    );
  }

  void _openStats(BuildContext context) {
    final posts = widget.controller.posts
        .where((post) => post.author.id == widget.controller.session?.id)
        .toList();
    showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(context.text.stats),
        content: Text(
          context.text.loadedStats(
            posts.length,
            posts.fold<int>(0, (s, p) => s + p.views),
            posts.fold<int>(0, (s, p) => s + p.likes),
            posts.fold<int>(0, (s, p) => s + p.comments),
          ),
        ),
      ),
    );
  }
}
