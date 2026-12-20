import 'package:flutter/material.dart';

import '../../state/notes.dart';
import '../app_text.dart';

/// Asks for the comment of a highlighted passage.
Future<void> editNote(
  BuildContext context,
  NotesController notes,
  Note note,
) async {
  final comment = await showDialog<String>(
    context: context,
    builder: (_) => _NoteDialog(note: note),
  );
  if (comment != null) await notes.setComment(note.id, comment);
}

class _NoteDialog extends StatefulWidget {
  const _NoteDialog({required this.note});
  final Note note;

  @override
  State<_NoteDialog> createState() => _NoteDialogState();
}

class _NoteDialogState extends State<_NoteDialog> {
  late final _comment = TextEditingController(text: widget.note.comment);

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = context.text;
    return AlertDialog(
      title: Text(text.yourNote),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.note.quote,
            maxLines: 4,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _comment,
            autofocus: true,
            minLines: 2,
            maxLines: 6,
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(text.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _comment.text),
          child: Text(text.save),
        ),
      ],
    );
  }
}
