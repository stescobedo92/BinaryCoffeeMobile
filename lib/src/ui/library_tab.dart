import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../models/post.dart';
import '../state/app_controller.dart';
import '../state/notes.dart';
import 'app_text.dart';
import 'navigation.dart';
import 'widgets/common.dart';
import 'widgets/feed.dart';
import 'widgets/note_dialog.dart';

enum _Section { saved, history, offline, notes }

/// Everything the user keeps on the device.
class LibraryTab extends StatefulWidget {
  const LibraryTab({super.key, required this.controller});
  final AppController controller;

  @override
  State<LibraryTab> createState() => _LibraryTabState();
}

class _LibraryTabState extends State<LibraryTab> {
  _Section _section = _Section.saved;

  AppController get controller => widget.controller;

  @override
  Widget build(BuildContext context) {
    final text = context.text;
    // Icon above the name: the four sections fit in a narrow phone.
    ButtonSegment<_Section> segment(
      _Section value,
      IconData icon,
      String label,
    ) => ButtonSegment(
      value: value,
      label: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 10),
            ),
          ],
        ),
      ),
    );
    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: Constrained(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 14, 12, 6),
              child: SegmentedButton<_Section>(
                showSelectedIcon: false,
                expandedInsets: EdgeInsets.zero,
                style: const ButtonStyle(
                  padding: WidgetStatePropertyAll(
                    EdgeInsets.symmetric(horizontal: 4),
                  ),
                ),
                segments: [
                  segment(_Section.saved, Icons.bookmark_border, text.saved),
                  segment(_Section.history, Icons.history, text.history),
                  segment(
                    _Section.offline,
                    Icons.offline_pin_outlined,
                    text.offline,
                  ),
                  segment(
                    _Section.notes,
                    Icons.format_quote_outlined,
                    text.notes,
                  ),
                ],
                selected: {_section},
                onSelectionChanged: (value) =>
                    setState(() => _section = value.single),
              ),
            ),
          ),
        ),
        ...switch (_section) {
          _Section.saved => [
            _posts(controller.favoritePosts, text.saved, text.savedEmpty),
          ],
          _Section.history => [
            _posts(
              controller.readHistoryPosts,
              text.history,
              text.historyEmpty,
            ),
          ],
          _Section.offline => [
            SliverToBoxAdapter(child: _OfflineStatus(controller: controller)),
            _posts(controller.archive.posts, text.offline, text.offlineEmpty),
          ],
          _Section.notes => [_NotesList(controller: controller)],
        },
      ],
    );
  }

  Widget _posts(List<Post> posts, String title, String empty) => posts.isEmpty
      ? SliverFillRemaining(
          hasScrollBody: false,
          child: EmptyLibrary(title: title, message: empty),
        )
      : SliverPadding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 32),
          sliver: SliverList.builder(
            itemCount: posts.length,
            itemBuilder: (context, index) => Constrained(
              child: PostCard(
                controller: controller,
                post: posts[index],
                index: index + 1,
              ),
            ),
          ),
        );
}

class _OfflineStatus extends StatelessWidget {
  const _OfflineStatus({required this.controller});
  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final text = context.text;
    final archive = controller.archive;
    final syncedAt = archive.syncedAt;
    return Constrained(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
        child: Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        archive.isEmpty
                            ? text.offlineEmpty
                            : text.offlineReady(archive.posts.length),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        [
                          if (syncedAt != null)
                            text.updatedOn(
                              DateFormat.yMMMd(
                                text.locale,
                              ).add_Hm().format(syncedAt),
                            ),
                          text.offlineImages,
                          ?archive.error,
                        ].join('\n'),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                FilledButton.tonal(
                  onPressed: archive.syncing ? null : archive.sync,
                  child: Text(
                    archive.syncing
                        ? text.downloading
                        : archive.isEmpty
                        ? text.download
                        : text.update,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NotesList extends StatelessWidget {
  const _NotesList({required this.controller});
  final AppController controller;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller.notes,
    builder: (context, _) {
      final text = context.text;
      final notes = controller.notes.all.reversed.toList();
      if (notes.isEmpty) {
        return SliverFillRemaining(
          hasScrollBody: false,
          child: EmptyLibrary(title: text.notes, message: text.notesEmpty),
        );
      }
      return SliverPadding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 32),
        sliver: SliverList.builder(
          itemCount: notes.length + 1,
          itemBuilder: (context, index) => Constrained(
            child: index == 0
                ? Align(
                    alignment: Alignment.centerRight,
                    child: _ExportButton(notes: controller.notes),
                  )
                : _NoteCard(controller: controller, note: notes[index - 1]),
          ),
        ),
      );
    },
  );
}

class _ExportButton extends StatelessWidget {
  const _ExportButton({required this.notes});
  final NotesController notes;

  /// Linux has no system dialog to share files.
  static bool get _canShareFiles =>
      kIsWeb || defaultTargetPlatform != TargetPlatform.linux;

  Future<void> _export(BuildContext context, {required bool asFile}) async {
    final text = context.text;
    final markdown = notes.toMarkdown(title: text.myNotes);
    if (!asFile) {
      await Clipboard.setData(ClipboardData(text: markdown));
      if (context.mounted) showSnack(context, text.copied);
      return;
    }
    await guard(
      context,
      () => SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(utf8.encode(markdown), mimeType: 'text/markdown'),
          ],
          fileNameOverrides: const ['binary-coffee-notes.md'],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final text = context.text;
    return PopupMenuButton<bool>(
      tooltip: text.exportNotes,
      onSelected: (asFile) => _export(context, asFile: asFile),
      itemBuilder: (_) => [
        PopupMenuItem(value: false, child: Text(text.copyMarkdown)),
        if (_canShareFiles)
          PopupMenuItem(value: true, child: Text(text.shareFile)),
      ],
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.file_download_outlined, size: 18),
            const SizedBox(width: 6),
            Text(text.exportNotes),
          ],
        ),
      ),
    );
  }
}

class _NoteCard extends StatelessWidget {
  const _NoteCard({required this.controller, required this.note});
  final AppController controller;
  final Note note;

  @override
  Widget build(BuildContext context) {
    final text = context.text;
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => openArticleByName(context, controller, note.postName),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 4, 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      note.postTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: theme.colorScheme.primary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.only(left: 10),
                      decoration: BoxDecoration(
                        border: Border(
                          left: BorderSide(
                            color: theme.colorScheme.primary,
                            width: 3,
                          ),
                        ),
                      ),
                      child: Text(note.quote),
                    ),
                    if (note.comment.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        note.comment,
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Column(
                children: [
                  IconButton(
                    tooltip: text.editNote,
                    iconSize: 18,
                    onPressed: () => editNote(context, controller.notes, note),
                    icon: const Icon(Icons.edit_outlined),
                  ),
                  IconButton(
                    tooltip: text.delete,
                    iconSize: 18,
                    onPressed: () => controller.notes.remove(note.id),
                    icon: const Icon(Icons.delete_outline),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
