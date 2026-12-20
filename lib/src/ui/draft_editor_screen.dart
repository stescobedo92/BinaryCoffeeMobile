import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../content/article_markdown.dart';
import '../content/markdown_editing.dart';
import '../state/app_controller.dart';
import '../state/drafts.dart';
import 'app_text.dart';
import 'navigation.dart';
import 'widgets/article_body.dart';
import 'widgets/common.dart';

Future<void> openDraftEditor(
  BuildContext context,
  AppController controller,
  Draft draft,
) => Navigator.of(context).push(
  MaterialPageRoute<void>(
    builder: (_) => DraftEditorScreen(controller: controller, draft: draft),
  ),
);

/// Writes an article. Every change is kept on the device at once; the user
/// decides when to send it to the blog.
class DraftEditorScreen extends StatefulWidget {
  const DraftEditorScreen({
    super.key,
    required this.controller,
    required this.draft,
  });

  final AppController controller;
  final Draft draft;

  @override
  State<DraftEditorScreen> createState() => _DraftEditorScreenState();
}

class _DraftEditorScreenState extends State<DraftEditorScreen> {
  late Draft _draft = widget.draft;
  late final _title = TextEditingController(text: _draft.title);
  late final _body = TextEditingController(text: _draft.body);
  final _bodyFocus = FocusNode();
  bool _preview = false;
  bool _uploading = false;
  bool _uploadingImage = false;

  AppController get controller => widget.controller;
  bool get _busy => _uploading || _uploadingImage;

  List<String> get _tagNames => [
    for (final tag in controller.tags)
      if (_draft.tagIds.contains(tag.id)) tag.name,
  ];

  @override
  void initState() {
    super.initState();
    _title.addListener(_changed);
    _body.addListener(_changed);
  }

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    _bodyFocus.dispose();
    unawaited(controller.drafts.flush());
    super.dispose();
  }

  void _changed() =>
      _edit(_draft.copyWith(title: _title.text, body: _body.text));

  void _edit(Draft draft) {
    if (draft.sameContent(_draft)) return;
    controller.drafts.edit(draft);
    setState(() {
      _draft = controller.drafts.byLocalId(draft.localId) ?? draft;
    });
  }

  void _apply(TextEditingValue value) {
    _body.value = value;
    _bodyFocus.requestFocus();
  }

  Future<void> _upload() async {
    final text = context.text;
    if (_title.text.trim().isEmpty || _body.text.trim().isEmpty) {
      showSnack(context, text.needsTitleAndBody);
      return;
    }
    setState(() => _uploading = true);
    final saved = await guard(context, () async {
      final result = await controller.uploadDraft(_draft);
      if (mounted) _draft = result;
    });
    if (!mounted) return;
    setState(() => _uploading = false);
    if (saved) showSnack(context, '${text.savedOnBlog}. ${text.publishHint}');
  }

  /// Lets the user choose a picture and leaves it in the server.
  Future<({String id, String url})?> _uploadImage() async {
    ({String id, String url})? image;
    await guard(context, () async {
      final file = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1920,
        imageQuality: 88,
      );
      if (file == null || !mounted) return;
      setState(() => _uploadingImage = true);
      image = await controller.uploadImage(await file.readAsBytes(), file.name);
    });
    if (mounted) setState(() => _uploadingImage = false);
    return image;
  }

  Future<void> _insertImage() async {
    final image = await _uploadImage();
    if (image != null && mounted) {
      _apply(insertBlock(_body.value, '![](${image.url})'));
    }
  }

  Future<void> _pickBanner() async {
    final image = await _uploadImage();
    if (image != null && mounted) {
      _edit(_draft.copyWith(banner: (image.id, image.url)));
    }
  }

  void _toggleTag(String id, bool selected) => _edit(
    _draft.copyWith(
      tagIds: [
        for (final current in _draft.tagIds)
          if (current != id) current,
        if (selected) id,
      ],
    ),
  );

  Future<void> _pickTags() => showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => StatefulBuilder(
      builder: (sheet, refresh) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final tag in controller.tags)
              FilterChip(
                label: Text(tag.name),
                selected: _draft.tagIds.contains(tag.id),
                onSelected: (selected) {
                  _toggleTag(tag.id, selected);
                  refresh(() {});
                },
              ),
          ],
        ),
      ),
    ),
  );

  String _status(BuildContext context) {
    final text = context.text;
    if (_uploadingImage) return text.uploadingImage;
    if (_draft.synced) return text.savedOnBlog;
    return _draft.isEmpty ? '' : text.savedOnDevice;
  }

  @override
  Widget build(BuildContext context) {
    final text = context.text;
    final wide = MediaQuery.sizeOf(context).width >= 840;
    final status = _status(context);
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(text.draft, style: const TextStyle(fontSize: 16)),
            if (status.isNotEmpty)
              Text(status, style: Theme.of(context).textTheme.labelSmall),
          ],
        ),
        bottom: _busy
            ? const PreferredSize(
                preferredSize: Size.fromHeight(2),
                child: LinearProgressIndicator(minHeight: 2),
              )
            : null,
        actions: [
          if (!wide)
            IconButton(
              tooltip: _preview ? text.edit : text.preview,
              onPressed: () => setState(() => _preview = !_preview),
              icon: Icon(
                _preview ? Icons.edit_outlined : Icons.visibility_outlined,
              ),
            ),
          IconButton(
            tooltip: text.uploadDraft,
            onPressed: _busy ? null : _upload,
            icon: const Icon(Icons.cloud_upload_outlined),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: SafeArea(
        child: wide
            ? Row(
                children: [
                  Expanded(child: _editor(context)),
                  const VerticalDivider(width: 1),
                  Expanded(child: _previewPane(context)),
                ],
              )
            : _preview
            ? _previewPane(context)
            : _editor(context),
      ),
    );
  }

  Widget _previewPane(BuildContext context) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      Text(
        _title.text.isEmpty ? context.text.untitled : _title.text,
        style: Theme.of(
          context,
        ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
      ),
      const Divider(height: 28),
      ArticleBody(
        markdown: prepareMarkdown(_body.text),
        tags: _tagNames,
        onLink: (target) => followLink(context, controller, target),
      ),
    ],
  );

  Widget _editor(BuildContext context) {
    final text = context.text;
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              TextField(
                controller: _title,
                textInputAction: TextInputAction.next,
                style: Theme.of(context).textTheme.titleMedium,
                decoration: InputDecoration(labelText: text.title),
              ),
              const SizedBox(height: 10),
              _attachments(context),
              const SizedBox(height: 10),
              TextField(
                controller: _body,
                focusNode: _bodyFocus,
                minLines: 14,
                maxLines: null,
                keyboardType: TextInputType.multiline,
                decoration: InputDecoration(
                  labelText: text.markdownContent,
                  alignLabelWithHint: true,
                ),
              ),
            ],
          ),
        ),
        _toolbar(context),
      ],
    );
  }

  Widget _attachments(BuildContext context) {
    final text = context.text;
    final tags = _tagNames;
    final bannerUrl = _draft.bannerUrl;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        ActionChip(
          avatar: const Icon(Icons.sell_outlined, size: 16),
          label: Text(tags.isEmpty ? text.tags : tags.join(', ')),
          onPressed: _pickTags,
        ),
        if (bannerUrl == null)
          ActionChip(
            avatar: const Icon(Icons.image_outlined, size: 16),
            label: Text(text.banner),
            onPressed: _busy ? null : _pickBanner,
          )
        else
          InputChip(
            avatar: CircleAvatar(
              backgroundImage: CachedNetworkImageProvider(bannerUrl),
            ),
            label: Text(text.banner),
            onPressed: _busy ? null : _pickBanner,
            onDeleted: () => _edit(_draft.copyWith(removeBanner: true)),
          ),
      ],
    );
  }

  Widget _toolbar(BuildContext context) {
    final text = context.text;
    Widget button(IconData icon, String label, VoidCallback? action) =>
        IconButton(tooltip: label, onPressed: action, icon: Icon(icon));
    Widget wrap(IconData icon, String label, String before, String after) =>
        button(
          icon,
          label,
          () => _apply(
            wrapSelection(
              _body.value,
              before,
              after,
              placeholder: label.toLowerCase(),
            ),
          ),
        );
    Widget prefix(IconData icon, String label, String mark) =>
        button(icon, label, () => _apply(togglePrefix(_body.value, mark)));
    return Material(
      color: Theme.of(context).colorScheme.surfaceContainerHigh,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Row(
          children: [
            prefix(Icons.title_rounded, text.heading, '## '),
            wrap(Icons.format_bold_rounded, text.bold, '**', '**'),
            wrap(Icons.format_italic_rounded, text.italic, '_', '_'),
            wrap(Icons.code_rounded, text.code, '\n```\n', '\n```\n'),
            wrap(Icons.link_rounded, text.link, '[', '](https://)'),
            prefix(Icons.format_list_bulleted_rounded, text.list, '- '),
            prefix(Icons.format_quote_rounded, text.quote, '> '),
            button(
              Icons.add_photo_alternate_outlined,
              text.image,
              _busy ? null : _insertImage,
            ),
          ],
        ),
      ),
    );
  }
}
