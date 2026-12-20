import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';

import '../state/app_controller.dart';
import 'app_text.dart';
import 'widgets/common.dart';

class DraftSheet extends StatefulWidget {
  const DraftSheet({super.key, required this.controller});
  final AppController controller;
  @override
  State<DraftSheet> createState() => _DraftSheetState();
}

class _DraftSheetState extends State<DraftSheet> {
  final _title = TextEditingController();
  final _body = TextEditingController();
  bool _busy = false;
  bool _preview = false;

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = context.text;
    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.viewInsetsOf(context).bottom + 16,
      ),
      child: ListView(
        shrinkWrap: true,
        children: [
          Text(text.createDraft, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          TextField(
            controller: _title,
            decoration: InputDecoration(labelText: text.title),
          ),
          const SizedBox(height: 10),
          SegmentedButton<bool>(
            segments: [
              ButtonSegment(
                value: false,
                icon: const Icon(Icons.edit_outlined),
                label: Text(text.edit),
              ),
              ButtonSegment(
                value: true,
                icon: const Icon(Icons.preview_outlined),
                label: Text(text.preview),
              ),
            ],
            selected: {_preview},
            onSelectionChanged: (value) =>
                setState(() => _preview = value.first),
          ),
          const SizedBox(height: 10),
          if (_preview)
            DecoratedBox(
              decoration: BoxDecoration(
                border: Border.all(color: Theme.of(context).dividerColor),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: MarkdownBody(data: _body.text),
              ),
            )
          else
            TextField(
              controller: _body,
              minLines: 8,
              maxLines: 14,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(labelText: text.markdownContent),
            ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _busy
                ? null
                : () async {
                    setState(() => _busy = true);
                    try {
                      await widget.controller.createDraft(
                        _title.text.trim(),
                        _body.text.trim(),
                      );
                      if (context.mounted) Navigator.pop(context);
                    } catch (e) {
                      if (context.mounted) showSnack(context, e.toString());
                    } finally {
                      if (mounted) setState(() => _busy = false);
                    }
                  },
            icon: const Icon(Icons.save_outlined),
            label: Text(text.createDraft),
          ),
        ],
      ),
    );
  }
}
