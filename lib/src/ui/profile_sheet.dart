import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../models/post.dart';
import '../services/reminders.dart';
import '../state/app_controller.dart';
import 'app_text.dart';
import 'drafts_screen.dart';
import 'navigation.dart';
import 'stats_screen.dart';
import 'widgets/common.dart';

Future<void> openProfile(BuildContext context, AppController controller) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => ProfileSheet(controller: controller, screen: context),
    );

class ProfileSheet extends StatefulWidget {
  const ProfileSheet({
    super.key,
    required this.controller,
    required this.screen,
  });

  final AppController controller;

  /// The screen below. The sheet closes before opening another screen, so
  /// its own context is no longer valid then.
  final BuildContext screen;

  @override
  State<ProfileSheet> createState() => _ProfileSheetState();
}

class _ProfileSheetState extends State<ProfileSheet> {
  bool _busy = false;

  AppController get controller => widget.controller;

  void _leaveTo(void Function(BuildContext screen) open) {
    Navigator.pop(context);
    if (widget.screen.mounted) open(widget.screen);
  }

  void _push(Widget page) => _leaveTo(
    (screen) => Navigator.of(
      screen,
    ).push(MaterialPageRoute<void>(builder: (_) => page)),
  );

  Future<void> _subscribe() async {
    setState(() => _busy = true);
    final done = await guard(context, controller.subscribe);
    if (!mounted) return;
    setState(() => _busy = false);
    if (done) showSnack(context, context.text.done);
  }

  Future<void> _setReminder(int? hour) async {
    final messenger = ScaffoldMessenger.of(widget.screen);
    final denied = context.text.reminderDenied;
    final allowed = await controller.setReminderHour(hour);
    if (!allowed) messenger.showSnackBar(SnackBar(content: Text(denied)));
  }

  Future<void> _pickHour(int current) async {
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: current, minute: 0),
    );
    if (time != null) await _setReminder(time.hour);
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(
      left: 16,
      right: 16,
      top: 16,
      bottom: MediaQuery.viewInsetsOf(context).bottom + 16,
    ),
    child: ListenableBuilder(
      listenable: controller,
      builder: (context, _) => ListView(
        shrinkWrap: true,
        children: controller.session == null
            ? [
                ..._signIn(context),
                if (ReminderService.supported) _reminder(context),
              ]
            : _account(context),
      ),
    ),
  );

  List<Widget> _account(BuildContext context) {
    final text = context.text;
    final session = controller.session!;
    return [
      ListTile(
        leading: UserAvatar(url: session.avatarUrl, radius: 20),
        title: Text(session.username),
        subtitle: Text(
          [
            ?session.email,
            ?session.roleName,
            if (session.confirmed == true) text.confirmed,
          ].join(' · '),
        ),
      ),
      if (ReminderService.supported) _reminder(context),
      ListTile(
        leading: const Icon(Icons.edit_note_outlined),
        title: Text(text.myDrafts),
        onTap: () => _push(DraftsScreen(controller: controller)),
      ),
      ListTile(
        leading: const Icon(Icons.article_outlined),
        title: Text(text.myPosts),
        onTap: () => _leaveTo(
          (screen) => openAuthor(
            screen,
            controller,
            Author(
              id: session.id,
              username: session.username,
              avatarUrl: session.avatarUrl,
            ),
          ),
        ),
      ),
      ListTile(
        leading: const Icon(Icons.query_stats_outlined),
        title: Text(text.stats),
        onTap: () => _push(StatsScreen(controller: controller)),
      ),
      ListTile(
        leading: const Icon(Icons.mail_outline),
        title: Text(text.subscribe),
        enabled: !_busy,
        onTap: _subscribe,
      ),
      ListTile(
        leading: const Icon(Icons.logout),
        title: Text(text.logout),
        onTap: controller.logout,
      ),
    ];
  }

  Widget _reminder(BuildContext context) {
    final text = context.text;
    final hour = controller.reminderHour;
    return SwitchListTile(
      value: hour != null,
      onChanged: (on) => _setReminder(on ? 9 : null),
      secondary: const Icon(Icons.notifications_outlined),
      title: Text(text.dailyReminder),
      subtitle: hour == null
          ? Text(text.reminderOff)
          : Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                style: TextButton.styleFrom(padding: EdgeInsets.zero),
                onPressed: () => _pickHour(hour),
                child: Text(
                  text.reminderAt(
                    TimeOfDay(hour: hour, minute: 0).format(context),
                  ),
                ),
              ),
            ),
    );
  }

  List<Widget> _signIn(BuildContext context) {
    final text = context.text;
    final theme = Theme.of(context);
    return [
      Text(text.signIn, style: theme.textTheme.titleLarge),
      const SizedBox(height: 6),
      Text(
        text.signInCopy,
        style: theme.textTheme.bodyMedium?.copyWith(color: theme.hintColor),
      ),
      const SizedBox(height: 18),
      FilledButton.icon(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(54),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        onPressed: () => _leaveTo(
          (screen) => guard(screen, () => signIn(screen, controller)),
        ),
        icon: const FaIcon(FontAwesomeIcons.github),
        label: Text(text.continueGithub),
      ),
      const SizedBox(height: 12),
    ];
  }
}
