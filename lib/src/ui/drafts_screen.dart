import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../state/app_controller.dart';
import '../state/drafts.dart';
import 'app_text.dart';
import 'draft_editor_screen.dart';
import 'widgets/common.dart';

class DraftsScreen extends StatefulWidget {
  const DraftsScreen({super.key, required this.controller});
  final AppController controller;

  @override
  State<DraftsScreen> createState() => _DraftsScreenState();
}

class _DraftsScreenState extends State<DraftsScreen> {
  AppController get controller => widget.controller;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
  }

  Future<void> _refresh() => guard(context, controller.refreshDrafts);

  Future<void> _discard(Draft draft) async {
    final text = context.text;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(text.discardDraft),
        content: Text(
          draft.remoteId == null ? text.discardLocal : text.discardRemote,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: Text(text.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(text.discardDraft),
          ),
        ],
      ),
    );
    if (confirmed ?? false) controller.drafts.discard(draft.localId);
  }

  @override
  Widget build(BuildContext context) {
    final text = context.text;
    return Scaffold(
      appBar: AppBar(title: Text(text.myDrafts)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () =>
            openDraftEditor(context, controller, controller.drafts.create()),
        icon: const Icon(Icons.add_rounded),
        label: Text(text.newDraft),
      ),
      body: ListenableBuilder(
        listenable: controller.drafts,
        builder: (context, _) {
          final drafts = controller.drafts.all;
          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 96),
              children: [
                if (controller.drafts.refreshing)
                  const LinearProgressIndicator(),
                if (drafts.isEmpty)
                  EmptyLibrary(title: text.myDrafts, message: text.draftsEmpty),
                for (final draft in drafts)
                  Constrained(child: _card(context, draft)),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _card(BuildContext context, Draft draft) {
    final text = context.text;
    final date = DateFormat.yMMMd(
      text.locale,
    ).add_Hm().format(draft.updatedAt.toLocal());
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        title: Text(draft.title.trim().isEmpty ? text.untitled : draft.title),
        subtitle: Text(
          '${draft.synced ? text.savedOnBlog : text.savedOnDevice} · $date',
        ),
        leading: Icon(
          draft.synced ? Icons.cloud_done_outlined : Icons.smartphone_outlined,
        ),
        trailing: IconButton(
          tooltip: text.discardDraft,
          onPressed: () => _discard(draft),
          icon: const Icon(Icons.delete_outline),
        ),
        onTap: () => openDraftEditor(context, controller, draft),
      ),
    );
  }
}
