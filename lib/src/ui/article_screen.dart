import 'dart:async';
import 'dart:math';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:intl/intl.dart';

import '../api/binary_coffee_api.dart';
import '../content/article_markdown.dart';
import '../models/post.dart';
import '../services/translator.dart';
import '../state/app_controller.dart';
import '../state/reading_paths.dart';
import '../state/reading_progress.dart';
import 'app_text.dart';
import 'navigation.dart';
import 'widgets/article_body.dart';
import 'widgets/common.dart';
import 'widgets/note_dialog.dart';
import 'widgets/player_bar.dart';

class PostDetailScreen extends StatefulWidget {
  const PostDetailScreen({
    super.key,
    required this.controller,
    required this.post,
    this.path,
  });

  final AppController controller;
  final Post post;

  /// Reading path the article was opened from, to offer the next one.
  final ReadingPath? path;

  @override
  State<PostDetailScreen> createState() => _PostDetailScreenState();
}

class _PostDetailScreenState extends State<PostDetailScreen> {
  final _scroll = ScrollController();
  final _commentController = TextEditingController();
  final _commentFocus = FocusNode();

  /// Invisible mark right after the text: comments do not count as reading.
  final _end = GlobalKey();

  late Post _post = widget.post;
  late String _markdown = prepareMarkdown(_post.body);
  late List<Heading> _outline = outlineOf(_markdown);
  late List<GlobalKey> _headingKeys = _newKeys();

  bool _loading = true;
  bool _readingMode = false;
  double _fontSize = 15;
  String? _translation;
  bool _translating = false;
  bool _sending = false;
  String _selection = '';

  /// Position to recover, until the reader moves.
  double? _restore;

  AppController get controller => widget.controller;
  bool get _hasBody => _post.body.trim().isNotEmpty;

  List<GlobalKey> _newKeys() => [for (final _ in _outline) GlobalKey()];

  @override
  void initState() {
    super.initState();
    final progress = controller.progress.of(_post.id);
    if (progress >= ReadingProgress.started &&
        progress < ReadingProgress.finished) {
      _restore = progress;
    }
    _scroll.addListener(_saveProgress);
    WidgetsBinding.instance.addPostFrameCallback((_) => _firstLayout());
    unawaited(_load());
  }

  @override
  void dispose() {
    _scroll.dispose();
    _commentController.dispose();
    _commentFocus.dispose();
    unawaited(controller.progress.flush());
    super.dispose();
  }

  /// The copy at hand is shown at once and replaced by the latest one.
  Future<void> _load() async {
    final detail = await controller.getPostDetail(widget.post);
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (detail == null) return;
      final sameText = detail.body == _post.body;
      _post = detail;
      if (!sameText) _show(prepareMarkdown(detail.body));
    });
  }

  void _show(String markdown) {
    _markdown = markdown;
    _outline = outlineOf(markdown);
    _headingKeys = _newKeys();
  }

  // ---- Reading position

  /// Scroll offset at which the last line of the article is visible.
  double? get _endOffset {
    final box = _end.currentContext?.findRenderObject();
    if (box == null || !box.attached || !_scroll.hasClients) return null;
    return RenderAbstractViewport.of(box).getOffsetToReveal(box, 1).offset;
  }

  void _firstLayout() {
    if (!mounted) return;
    final end = _endOffset;
    if (_restore == null) {
      // It fits in the screen: there is nothing to scroll.
      if (end != null && end <= 0 && _hasBody) {
        controller.progress.update(_post.id, 1);
      }
      return;
    }
    _applyRestore();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(context.text.resumedReading),
        duration: const Duration(seconds: 4),
        action: SnackBarAction(
          label: context.text.fromTheStart,
          onPressed: () {
            _restore = null;
            if (_scroll.hasClients) _scroll.jumpTo(0);
          },
        ),
      ),
    );
  }

  void _applyRestore() {
    final progress = _restore;
    final end = _endOffset;
    if (progress == null || end == null || end <= 0) return;
    _scroll.jumpTo((progress * end).clamp(0, _scroll.position.maxScrollExtent));
  }

  /// Images arrive later and push the text: keep the place meanwhile.
  bool _onMetrics(ScrollMetricsNotification notification) {
    if (_restore != null && notification.metrics.axis == Axis.vertical) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _applyRestore();
      });
    }
    return false;
  }

  void _saveProgress() {
    if (_restore != null || !_hasBody) return;
    final end = _endOffset;
    if (end == null) return;
    final value = end <= 0 ? 1.0 : (_scroll.offset / end).clamp(0.0, 1.0);
    final previous = controller.progress.of(_post.id);
    if ((value - previous).abs() >= .01 || value >= ReadingProgress.finished) {
      controller.progress.update(_post.id, value);
    }
  }

  Future<void> _goToHeading(int index) async {
    final target = _headingKeys[index].currentContext;
    if (target == null) return;
    _restore = null;
    await Scrollable.ensureVisible(
      target,
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOutCubic,
    );
  }

  // ---- Actions

  void _onLink(LinkTarget target) {
    if (target case SectionLink(:final slug)) {
      final index = _outline.indexWhere((heading) => heading.slug == slug);
      if (index >= 0) unawaited(_goToHeading(index));
      return;
    }
    unawaited(followLink(context, controller, target));
  }

  Future<void> _showOutline() => showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    showDragHandle: true,
    builder: (sheet) => ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.only(bottom: 16),
      children: [
        for (final (index, heading) in _outline.indexed)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.only(
              left: 20.0 + 16 * (heading.level - 1),
              right: 16,
            ),
            title: Text(heading.title),
            onTap: () {
              Navigator.pop(sheet);
              unawaited(_goToHeading(index));
            },
          ),
      ],
    ),
  );

  Future<void> _highlight() async {
    final quote = _selection.trim();
    if (quote.isEmpty) return;
    final note = await controller.notes.add(_post, quote: quote);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(context.text.highlighted),
        action: SnackBarAction(
          label: context.text.addNote,
          onPressed: () => editNote(context, controller.notes, note),
        ),
      ),
    );
  }

  Future<void> _listen() async {
    final speech = controller.speech;
    if (!await speech.engine.available) {
      if (mounted) showSnack(context, context.text.noVoice);
      return;
    }
    await speech.play(_post, body: _translation ?? _post.body);
  }

  String get _otherLanguage => guessLanguage(_post.body) == 'es' ? 'en' : 'es';

  Future<void> _translate() async {
    final target = _otherLanguage;
    if (!ArticleTranslator.onDevice) {
      await openExternal(ArticleTranslator.webPage(_post.name, to: target));
      return;
    }
    setState(() => _translating = true);
    await guard(context, () async {
      final translation = await controller.translator.translate(
        prepareMarkdown(_post.body),
        from: target == 'en' ? 'es' : 'en',
        to: target,
      );
      if (!mounted) return;
      setState(() {
        _translation = translation;
        _show(translation);
      });
    });
    if (mounted) setState(() => _translating = false);
  }

  void _showOriginal() => setState(() {
    _translation = null;
    _show(prepareMarkdown(_post.body));
  });

  void _reply(Comment comment) {
    final mention = '@${comment.author.username} ';
    if (!_commentController.text.contains(mention)) {
      _commentController.text = '$mention${_commentController.text}';
    }
    _commentController.selection = TextSelection.collapsed(
      offset: _commentController.text.length,
    );
    _commentFocus.requestFocus();
  }

  Future<void> _sendComment() async {
    final body = _commentController.text.trim();
    if (body.isEmpty || _sending) return;
    setState(() => _sending = true);
    final sent = await guard(context, () => controller.comment(_post, body));
    if (sent) {
      _commentController.clear();
      await _load();
    }
    if (mounted) setState(() => _sending = false);
  }

  // ---- Interface

  @override
  Widget build(BuildContext context) {
    final text = context.text;
    return Scaffold(
      appBar: AppBar(
        title: Text(text.article),
        actions: [
          if (_outline.length > 1)
            IconButton(
              tooltip: text.contents,
              onPressed: _showOutline,
              icon: const Icon(Icons.toc_rounded),
            ),
          IconButton(
            tooltip: text.listen,
            onPressed: _hasBody ? _listen : null,
            icon: const Icon(Icons.headphones_outlined),
          ),
          IconButton(
            tooltip: _readingMode ? text.normalView : text.readingMode,
            onPressed: () => setState(() => _readingMode = !_readingMode),
            icon: Icon(
              _readingMode ? Icons.view_agenda : Icons.menu_book_outlined,
            ),
          ),
          ListenableBuilder(
            listenable: Listenable.merge([controller, controller.progress]),
            builder: (context, _) => _menu(context),
          ),
        ],
      ),
      bottomNavigationBar: PlayerBar(controller: controller),
      body: !_hasBody && _loading
          ? const Center(child: CircularProgressIndicator())
          : NotificationListener<ScrollMetricsNotification>(
              onNotification: _onMetrics,
              child: Listener(
                onPointerDown: (_) => _restore = null,
                onPointerSignal: (_) => _restore = null,
                child: Scrollbar(
                  controller: _scroll,
                  child: SingleChildScrollView(
                    controller: _scroll,
                    padding: const EdgeInsets.all(16),
                    child: Constrained(child: _content(context)),
                  ),
                ),
              ),
            ),
    );
  }

  Widget _menu(BuildContext context) {
    final text = context.text;
    final saved = controller.favoritePostIds.contains(_post.id);
    final read = controller.progress.isRead(_post.id);
    PopupMenuItem<VoidCallback> item(
      IconData icon,
      String label,
      VoidCallback action,
    ) => PopupMenuItem(
      value: action,
      child: Row(
        children: [
          Icon(icon, size: 20),
          const SizedBox(width: 12),
          Text(label),
        ],
      ),
    );
    return PopupMenuButton<VoidCallback>(
      tooltip: text.more,
      onSelected: (action) => action(),
      itemBuilder: (_) => [
        item(
          saved ? Icons.bookmark : Icons.bookmark_border,
          saved ? text.removeSaved : text.save,
          () => controller.toggleFavorite(_post),
        ),
        item(
          read ? Icons.remove_done : Icons.done_all,
          read ? text.markUnread : text.markRead,
          () => controller.progress.setRead(_post.id, !read),
        ),
        item(
          Icons.translate,
          _translation != null
              ? text.showOriginal
              : text.translateTo(_otherLanguage),
          _translation != null ? _showOriginal : _translate,
        ),
        item(Icons.ios_share_outlined, text.share, () => sharePost(_post)),
        item(
          Icons.open_in_new,
          text.openSite,
          () => openExternal(
            Uri.parse('${BinaryCoffeeApi.siteUrl}/post/${_post.name}'),
          ),
        ),
      ],
    );
  }

  Widget _content(BuildContext context) {
    final text = context.text;
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!_readingMode && _post.bannerUrl != null)
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: CachedNetworkImage(
              imageUrl: _post.bannerUrl!,
              height: 190,
              width: double.infinity,
              fit: BoxFit.cover,
              errorWidget: (_, _, _) => const FallbackBanner(),
            ),
          ),
        const SizedBox(height: 14),
        Text(
          _post.title,
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        InkWell(
          onTap: () => openAuthor(context, controller, _post.author),
          child: Text(
            '${_post.author.username} · ${_post.readingMinutes} '
            '${text.minRead} · '
            '${DateFormat.yMMMd(text.locale).format(_post.publishedAt)}',
          ),
        ),
        const SizedBox(height: 12),
        _metrics(),
        if (_post.tags.isNotEmpty && !_readingMode) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final tag in _post.tags)
                Chip(
                  label: Text(tag.name),
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
            ],
          ),
        ],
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
                  onChanged: (value) => setState(() => _fontSize = value),
                ),
              ),
            ],
          ),
        ],
        if (_translating) ...[
          const SizedBox(height: 12),
          const LinearProgressIndicator(),
          const SizedBox(height: 6),
          Text(text.translating, style: theme.textTheme.bodySmall),
        ],
        if (_translation != null)
          Row(
            children: [
              const Icon(Icons.translate, size: 16),
              const SizedBox(width: 8),
              Expanded(
                child: Text(text.translated, style: theme.textTheme.bodySmall),
              ),
              TextButton(
                onPressed: _showOriginal,
                child: Text(text.showOriginal),
              ),
            ],
          ),
        const Divider(height: 28),
        _body(context),
        SizedBox(key: _end, height: 1),
        const SizedBox(height: 16),
        ..._next(context),
        ..._related(context),
        const Divider(height: 32),
        ..._comments(context),
      ],
    );
  }

  Widget _metrics() => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final signedIn = controller.session != null;
      final liked = controller.likedPostIds.contains(_post.id);
      final likes = controller.postById(_post.id)?.likes ?? _post.likes;
      return Wrap(
        spacing: 12,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Metric(icon: Icons.visibility_outlined, label: '${_post.views}'),
          InkWell(
            onTap: signedIn
                ? () => guard(context, () => controller.like(_post))
                : null,
            child: Metric(
              icon: liked ? Icons.favorite : Icons.favorite_border,
              label: '$likes',
              faded: !signedIn,
            ),
          ),
          Metric(icon: Icons.chat_bubble_outline, label: '${_post.comments}'),
        ],
      );
    },
  );

  Widget _body(BuildContext context) => SelectionArea(
    onSelectionChanged: (content) => _selection = content?.plainText ?? '',
    contextMenuBuilder: (context, region) =>
        AdaptiveTextSelectionToolbar.buttonItems(
          anchors: region.contextMenuAnchors,
          buttonItems: [
            if (_translation == null)
              ContextMenuButtonItem(
                label: this.context.text.highlight,
                onPressed: () {
                  ContextMenuController.removeAny();
                  unawaited(_highlight());
                },
              ),
            ...region.contextMenuButtonItems,
          ],
        ),
    child: ListenableBuilder(
      listenable: controller.notes,
      builder: (context, _) => ArticleBody(
        markdown: _markdown,
        headingKeys: _headingKeys,
        highlights: _translation != null
            ? const []
            : [
                for (final note in controller.notes.forPost(_post.id))
                  note.quote,
              ],
        tags: [for (final tag in _post.tags) tag.name],
        fontSize: _fontSize,
        lineHeight: _readingMode ? 1.62 : 1.42,
        onLink: _onLink,
      ),
    ),
  );

  List<Widget> _next(BuildContext context) {
    final path = widget.path;
    if (path == null) return const [];
    final posts = path.resolve(controller.archive.byName);
    final index = posts.indexWhere((post) => post.id == _post.id);
    if (index < 0 || index + 1 >= posts.length) return const [];
    final next = posts[index + 1];
    return [
      Card(
        child: ListTile(
          leading: const Icon(Icons.route_outlined),
          title: Text(next.title),
          subtitle: Text(
            '${path.title(context.text.languageCode)} · '
            '${index + 2}/${posts.length}',
          ),
          trailing: const Icon(Icons.arrow_forward_rounded),
          onTap: () {
            controller.progress.setRead(_post.id, true);
            controller.markOpened(next);
            Navigator.of(context).pushReplacement(
              MaterialPageRoute<void>(
                builder: (_) => PostDetailScreen(
                  controller: controller,
                  post: next,
                  path: path,
                ),
              ),
            );
          },
        ),
      ),
    ];
  }

  List<Widget> _related(BuildContext context) {
    final related = controller.archive.relatedTo(_post);
    if (related.isEmpty) return const [];
    return [
      SectionTitle(context.text.related),
      for (final post in related)
        ListTile(
          contentPadding: EdgeInsets.zero,
          dense: true,
          leading: Icon(
            controller.progress.isRead(post.id)
                ? Icons.check_circle
                : Icons.article_outlined,
            color: Theme.of(context).colorScheme.primary,
          ),
          title: Text(post.title),
          subtitle: Text(
            '${post.readingMinutes} min · '
            '${post.tags.take(3).map((tag) => tag.name).join(', ')}',
          ),
          onTap: () => openArticle(context, controller, post),
        ),
    ];
  }

  List<Widget> _comments(BuildContext context) {
    final text = context.text;
    final comments = _post.commentsList;
    return [
      Text(
        text.commentsCount(max(comments.length, _loading ? _post.comments : 0)),
        style: Theme.of(context).textTheme.titleMedium,
      ),
      const SizedBox(height: 8),
      if (comments.isEmpty)
        _loading ? const LinearProgressIndicator() : Text(text.noComments),
      for (final comment in comments)
        CommentTile(
          comment: comment,
          onLink: _onLink,
          onReply: controller.session == null ? null : () => _reply(comment),
        ),
      const SizedBox(height: 12),
      ListenableBuilder(
        listenable: controller,
        builder: (context, _) => controller.session == null
            ? OutlinedButton.icon(
                onPressed: () => signIn(context, controller),
                icon: const Icon(Icons.login_rounded),
                label: Text(text.signInToComment),
              )
            : _commentField(context),
      ),
    ];
  }

  Widget _commentField(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      TextField(
        controller: _commentController,
        focusNode: _commentFocus,
        minLines: 2,
        maxLines: 6,
        decoration: InputDecoration(hintText: context.text.writeComment),
      ),
      const SizedBox(height: 8),
      FilledButton.icon(
        onPressed: _sending ? null : _sendComment,
        icon: const Icon(Icons.send_outlined),
        label: Text(context.text.comment),
      ),
    ],
  );
}

class CommentTile extends StatelessWidget {
  const CommentTile({
    super.key,
    required this.comment,
    required this.onLink,
    this.onReply,
  });

  final Comment comment;
  final ValueChanged<LinkTarget> onLink;
  final VoidCallback? onReply;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = context.text;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          UserAvatar(url: comment.author.avatarUrl, radius: 16),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${comment.author.username} · '
                  '${DateFormat.yMMMd(text.locale).format(comment.createdAt)}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                MarkdownBody(
                  data: comment.body,
                  selectable: true,
                  onTapLink: (_, href, _) {
                    final target = resolveLink(href);
                    if (target != null) onLink(target);
                  },
                ),
                if (onReply != null)
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      padding: EdgeInsets.zero,
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: onReply,
                    icon: const Icon(Icons.reply_rounded, size: 16),
                    label: Text(text.reply),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
