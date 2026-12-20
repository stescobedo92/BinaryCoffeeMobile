import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:url_launcher/url_launcher.dart';

import '../../api/binary_coffee_api.dart';
import '../../content/article_markdown.dart';
import 'code_block.dart';

/// Renders the Markdown of an article. Expects the output of
/// [prepareMarkdown].
class ArticleBody extends StatelessWidget {
  const ArticleBody({
    super.key,
    required this.markdown,
    required this.onLink,
    this.headingKeys = const [],
    this.highlights = const [],
    this.tags = const [],
    this.fontSize = 15,
    this.lineHeight = 1.42,
  });

  final String markdown;
  final ValueChanged<LinkTarget> onLink;

  /// One key for each heading of [outlineOf], to scroll to it.
  final List<GlobalKey> headingKeys;

  /// Passages the reader marked.
  final List<String> highlights;
  final List<String> tags;
  final double fontSize;
  final double lineHeight;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // The package parses again only when the text or the style change, always
    // with the builders of that build: the heading counter starts from zero.
    final headings = _HeadingBuilder(headingKeys);
    return MarkdownBody(
      key: ValueKey(Object.hashAll(highlights)),
      data: markdown,
      onTapLink: (_, href, _) {
        final target = resolveLink(href);
        if (target != null) onLink(target);
      },
      inlineSyntaxes: [
        for (final quote in highlights)
          if (quote.trim().isNotEmpty) _MarkSyntax(quote),
      ],
      builders: {
        'pre': _CodeBuilder(tags: tags, fontSize: fontSize - 2),
        'mark': _MarkBuilder(theme.colorScheme.primary.withValues(alpha: .28)),
        for (var level = 1; level <= 6; level++) 'h$level': headings,
      },
      imageBuilder: (uri, _, alt) => _ArticleImage(uri: uri, alt: alt),
      styleSheet: MarkdownStyleSheet.fromTheme(theme).copyWith(
        p: theme.textTheme.bodyLarge?.copyWith(
          fontSize: fontSize,
          height: lineHeight,
        ),
        listBullet: theme.textTheme.bodyLarge?.copyWith(fontSize: fontSize),
        a: TextStyle(
          color: theme.colorScheme.primary,
          decoration: TextDecoration.underline,
          decorationColor: theme.colorScheme.primary.withValues(alpha: .5),
        ),
        code: TextStyle(
          fontFamily: 'FiraCode',
          fontSize: fontSize - 1.5,
          backgroundColor: theme.colorScheme.surfaceContainerHighest,
        ),
        codeblockDecoration: const BoxDecoration(),
        blockquoteDecoration: BoxDecoration(
          color: theme.colorScheme.primary.withValues(alpha: .08),
          borderRadius: BorderRadius.circular(4),
          border: Border(
            left: BorderSide(color: theme.colorScheme.primary, width: 3),
          ),
        ),
        blockSpacing: 12,
      ),
    );
  }
}

class _CodeBuilder extends MarkdownElementBuilder {
  _CodeBuilder({required this.tags, required this.fontSize});
  final List<String> tags;
  final double fontSize;

  @override
  bool isBlockElement() => true;

  @override
  Widget visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) {
    final code = element.children?.whereType<md.Element>().firstOrNull;
    return CodeBlock(
      code: element.textContent.trimRight(),
      declaredLanguage: code?.attributes['class']?.replaceFirst(
        'language-',
        '',
      ),
      tags: tags,
      fontSize: fontSize,
    );
  }
}

class _HeadingBuilder extends MarkdownElementBuilder {
  _HeadingBuilder(this.keys);
  final List<GlobalKey> keys;
  int _next = 0;

  @override
  bool isBlockElement() => true;

  @override
  Widget visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) {
    final index = _next++;
    return Padding(
      key: index < keys.length ? keys[index] : null,
      padding: const EdgeInsets.only(top: 10),
      child: Text.rich(
        TextSpan(text: element.textContent),
        style: preferredStyle?.copyWith(fontWeight: FontWeight.w700),
      ),
    );
  }
}

/// Recognises a marked passage inside a paragraph.
class _MarkSyntax extends md.InlineSyntax {
  _MarkSyntax(String quote)
    : super(RegExp.escape(quote.trim()).replaceAll(RegExp(r'\s+'), r'\s+'));

  @override
  bool onMatch(md.InlineParser parser, Match match) {
    parser.addNode(md.Element.text('mark', match[0]!));
    return true;
  }
}

class _MarkBuilder extends MarkdownElementBuilder {
  _MarkBuilder(this.color);
  final Color color;

  @override
  Widget visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) => Text.rich(
    TextSpan(
      text: element.textContent,
      style: (parentStyle ?? const TextStyle()).copyWith(
        backgroundColor: color,
      ),
    ),
  );
}

class _ArticleImage extends StatelessWidget {
  const _ArticleImage({required this.uri, this.alt});
  final Uri uri;
  final String? alt;

  @override
  Widget build(BuildContext context) {
    final url = uri.hasScheme
        ? uri
        : Uri.parse(BinaryCoffeeApi.apiUrl).resolveUri(uri);
    // The text comes from other people: only addresses of the web.
    if (!url.isScheme('https') && !url.isScheme('http')) {
      return _missing(context, null);
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: kIsWeb
          // Most sites do not let other pages read their images, but the
          // browser can still show them.
          ? Image.network(
              '$url',
              webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
              errorBuilder: (_, _, _) => _missing(context, url),
            )
          : CachedNetworkImage(
              imageUrl: '$url',
              placeholder: (_, _) => const SizedBox(
                height: 120,
                child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
              ),
              errorWidget: (_, _, _) => _missing(context, url),
            ),
    );
  }

  /// What is left of an image that cannot be shown. [url] is null when it is
  /// not safe to open it either.
  Widget _missing(BuildContext context, Uri? url) {
    final description = alt?.trim() ?? '';
    final name = url?.pathSegments.lastOrNull ?? url?.host ?? '';
    return InkWell(
      onTap: url == null
          ? null
          : () => launchUrl(url, mode: LaunchMode.externalApplication),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.image_not_supported_outlined, size: 18),
            const SizedBox(width: 8),
            Flexible(child: Text(description.isEmpty ? name : description)),
          ],
        ),
      ),
    );
  }
}
