import 'package:markdown/markdown.dart' as md;

/// Where a link inside an article leads to.
sealed class LinkTarget {
  const LinkTarget();
}

/// Another Binary Coffee article, opened inside the app.
class ArticleLink extends LinkTarget {
  const ArticleLink(this.name);
  final String name;

  @override
  bool operator ==(Object other) => other is ArticleLink && other.name == name;
  @override
  int get hashCode => name.hashCode;
  @override
  String toString() => 'ArticleLink($name)';
}

class ExternalLink extends LinkTarget {
  const ExternalLink(this.uri);
  final Uri uri;

  @override
  bool operator ==(Object other) => other is ExternalLink && other.uri == uri;
  @override
  int get hashCode => uri.hashCode;
  @override
  String toString() => 'ExternalLink($uri)';
}

/// A heading of the same article.
class SectionLink extends LinkTarget {
  const SectionLink(this.slug);
  final String slug;

  @override
  bool operator ==(Object other) => other is SectionLink && other.slug == slug;
  @override
  int get hashCode => slug.hashCode;
  @override
  String toString() => 'SectionLink($slug)';
}

final _siteHost = RegExp(r'^(www\.)?binary-?coffee\.dev$');
final _bareDomain = RegExp(r'^[\w-]+(\.[\w-]+)+([/?#:].*)?$');

LinkTarget? resolveLink(String? href) {
  final value = href?.trim() ?? '';
  if (value.isEmpty) return null;
  if (value.startsWith('#')) {
    try {
      return SectionLink(Uri.decodeComponent(value.substring(1)));
    } on ArgumentError {
      return SectionLink(value.substring(1));
    }
  }
  // Some articles link to "example.com" without a scheme.
  final uri = Uri.tryParse(
    _bareDomain.hasMatch(value) ? 'https://$value' : value,
  );
  if (uri == null) return null;
  final onSite = uri.host.isEmpty
      ? uri.scheme.isEmpty && value.startsWith('/')
      : _siteHost.hasMatch(uri.host);
  final segments = uri.pathSegments;
  if (onSite && segments.length >= 2 && segments.first == 'post') {
    return ArticleLink(segments[1]);
  }
  if (uri.host.isEmpty && onSite) {
    return ExternalLink(Uri.parse('https://binarycoffee.dev').resolveUri(uri));
  }
  return const {'http', 'https', 'mailto'}.contains(uri.scheme)
      ? ExternalLink(uri)
      : null;
}

final _fence = RegExp(r'^\s*(`{3,}|~{3,})');
final _iframe = RegExp(
  r'<iframe[^>]*\ssrc="([^"]+)"[^>]*>(\s*</iframe>)?',
  caseSensitive: false,
);

/// Markdown has no iframes: turns the embedded players into links.
String prepareMarkdown(String body) {
  final source = body.replaceAll('\r\n', '\n');
  if (!source.contains('<iframe')) return source;
  return _mapText(source, (text) {
    return text.replaceAllMapped(_iframe, (match) {
      final uri = Uri.tryParse(match[1]!);
      if (uri == null) return '';
      final youtube = uri.host.contains('youtube');
      final target = youtube
          ? 'https://www.youtube.com/watch?v=${uri.pathSegments.last}'
          : uri.replace(path: uri.path.replaceFirst('/embed/', '/')).toString();
      final label = youtube
          ? 'Video en YouTube'
          : uri.host.contains('anchor')
          ? 'Episodio de Espacio Binario'
          : uri.host;
      return '\n\n▶ [$label]($target)\n\n';
    });
  });
}

/// Applies [change] to everything that is not a fenced code block.
String _mapText(String source, String Function(String text) change) {
  final result = <String>[];
  final text = <String>[];
  void flush() {
    if (text.isEmpty) return;
    result.add(change(text.join('\n')));
    text.clear();
  }

  String? open;
  for (final line in source.split('\n')) {
    final marker = _fence.firstMatch(line)?[1];
    if (open == null && marker != null) {
      flush();
      open = marker;
      result.add(line);
    } else if (open != null) {
      result.add(line);
      if (marker != null && marker.startsWith(open)) open = null;
    } else {
      text.add(line);
    }
  }
  flush();
  return result.join('\n');
}

class Heading {
  const Heading({required this.level, required this.title});
  final int level;
  final String title;

  /// Same rule GitHub uses for the anchors of a document.
  String get slug => title
      .toLowerCase()
      .replaceAll(RegExp(r'[^\p{L}\p{N}\s-]', unicode: true), '')
      .trim()
      .replaceAll(RegExp(r'\s+'), '-');
}

List<md.Node> _parse(String markdown) => md.Document(
  extensionSet: md.ExtensionSet.gitHubFlavored,
  encodeHtml: false,
).parseLines(markdown.split('\n'));

/// Headings in the order the article shows them.
List<Heading> outlineOf(String markdown) {
  final headings = <Heading>[];
  void visit(md.Node node) {
    if (node is! md.Element) return;
    final level = RegExp(r'^h([1-6])$').firstMatch(node.tag)?[1];
    if (level != null) {
      headings.add(
        Heading(level: int.parse(level), title: node.textContent.trim()),
      );
      return;
    }
    node.children?.forEach(visit);
  }

  _parse(markdown).forEach(visit);
  return headings;
}

const _blockTags = {
  'p', 'h1', 'h2', 'h3', 'h4', 'h5', 'h6', 'li', 'blockquote', 'td', 'th', //
  'pre',
};

/// Text of each paragraph, title or list item, without Markdown marks.
List<String> _textBlocks(String markdown, {required bool code}) {
  final blocks = <String>[];
  var buffer = StringBuffer();
  void flush() {
    final text = buffer.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
    if (text.isNotEmpty) blocks.add(text);
    buffer = StringBuffer();
  }

  void visit(md.Node node) {
    if (node is md.Text) {
      buffer.write(node.text);
    } else if (node is md.Element) {
      if (node.tag == 'pre' && !code) return;
      final block = _blockTags.contains(node.tag);
      if (block) flush();
      if (node.tag == 'br') buffer.write(' ');
      node.children?.forEach(visit);
      if (block) flush();
    }
  }

  for (final node in _parse(markdown)) {
    visit(node);
  }
  flush();
  return blocks;
}

String plainText(String markdown) =>
    _textBlocks(prepareMarkdown(markdown), code: true).join(' ');

const _maxSpeechChunk = 400;

/// Sentences to read aloud. Code is skipped: listened to, it is only noise.
List<String> speechChunks(String markdown) => [
  for (final block in _textBlocks(prepareMarkdown(markdown), code: false))
    for (final sentence in block.split(RegExp(r'(?<=[.!?…])\s+')))
      ..._splitLong(sentence.trim()),
];

Iterable<String> _splitLong(String sentence) sync* {
  var rest = sentence;
  while (rest.length > _maxSpeechChunk) {
    var cut = rest.lastIndexOf(' ', _maxSpeechChunk);
    if (cut <= 0) cut = _maxSpeechChunk;
    yield rest.substring(0, cut).trim();
    rest = rest.substring(cut).trim();
  }
  if (rest.isNotEmpty) yield rest;
}

final _linePrefix = RegExp(r'^(\s*(?:(?:#{1,6}|[-*+]|\d+[.)]|>)\s+)*)(.*)$');

/// Inline pieces that must reach the reader untouched. The first group are
/// whole elements; the rest open or close a passage that is translated.
final _protected = RegExp(
  r'(`+[^`]+`+|!\[[^\]]*\]\([^)]*\)|<[^>]+>|https?://[^\s)]+)|'
  r'\]\([^)]*\)|\[|\*\*|~~|(?<!\w)[*_]+(?=\S)|(?<=\S)[*_]+(?!\w)|[|*_~]+',
);
final _word = RegExp(r'\p{L}', unicode: true);

/// Translates the prose of an article, keeping code, links and structure.
Future<String> translateMarkdown(
  String markdown,
  Future<String> Function(String text) translate,
) async {
  final source = markdown.replaceAll('\r\n', '\n');
  final result = <String>[];
  String? open;
  for (final line in source.split('\n')) {
    final marker = _fence.firstMatch(line)?[1];
    if (open != null || marker != null) {
      result.add(line);
      if (open == null) {
        open = marker;
      } else if (marker != null && marker.startsWith(open)) {
        open = null;
      }
      continue;
    }
    final parts = _linePrefix.firstMatch(line)!;
    result.add('${parts[1]}${await _translateInline(parts[2]!, translate)}');
  }
  return result.join('\n');
}

/// Translates a line at once: a sentence cut around its code loses its sense.
/// The pieces travel as marks that the translator respects.
Future<String> _translateInline(
  String text,
  Future<String> Function(String text) translate,
) async {
  if (!text.replaceAll(_protected, '').contains(_word)) return text;
  final pieces = <_Piece>[];
  final open = <String>{};
  final marked = text.replaceAllMapped(_protected, (match) {
    final source = match[0]!;
    final _Side side;
    if (match[1] != null) {
      side = _Side.none;
    } else if (source.startsWith(']') || open.remove(source)) {
      side = _Side.close;
    } else {
      side = _Side.open;
      open.add(source);
    }
    final index = pieces.length;
    // Measured with ML Kit: the first form reads as a noun, and the second
    // keeps its place around the words.
    final mark = side == _Side.none ? '__${index}__' : '{$index}';
    pieces.add((mark: mark, source: source, side: side));
    return mark;
  });
  if (pieces.isEmpty) return _translateProse(text, translate);
  return _restore(await _translateProse(marked, translate), pieces) ??
      await _translatePieces(text, translate);
}

enum _Side { none, open, close }

typedef _Piece = ({String mark, String source, _Side side});

/// Puts the pieces back, or returns null when a mark was lost or repeated.
String? _restore(String translated, List<_Piece> pieces) {
  var result = translated;
  for (final (:mark, :source, :side) in pieces) {
    final at = result.indexOf(mark);
    if (at < 0 || result.indexOf(mark, at + 1) >= 0) return null;
    var before = result.substring(0, at);
    var after = result.substring(at + mark.length);
    // "** bold **" is not bold: no spaces next to the words inside.
    if (side == _Side.open) after = after.trimLeft();
    if (side == _Side.close) before = before.trimRight();
    result = '$before$source$after';
  }
  return result;
}

/// Less natural, but it cannot lose anything.
Future<String> _translatePieces(
  String text,
  Future<String> Function(String text) translate,
) async {
  final result = StringBuffer();
  var last = 0;
  for (final match in _protected.allMatches(text)) {
    result
      ..write(
        await _translateProse(text.substring(last, match.start), translate),
      )
      ..write(match[0]);
    last = match.end;
  }
  result.write(await _translateProse(text.substring(last), translate));
  return result.toString();
}

/// Keeps the spaces around the text, which translators drop.
Future<String> _translateProse(
  String text,
  Future<String> Function(String text) translate,
) async {
  final core = text.trim();
  if (!core.contains(_word)) return text;
  final start = text.indexOf(core);
  return '${text.substring(0, start)}${await translate(core)}'
      '${text.substring(start + core.length)}';
}

const _spanishWords = {
  'el', 'la', 'los', 'las', 'de', 'que', 'en', 'un', 'una', 'para', 'con', //
  'es', 'por', 'como', 'se', 'del', 'este', 'esta', 'nuestro', 'más',
};
const _englishWords = {
  'the', 'of', 'and', 'to', 'in', 'is', 'that', 'for', 'with', 'this', 'it', //
  'how', 'are', 'you', 'we', 'on', 'as', 'be', 'your', 'our',
};

/// The API does not tell the language: articles are in Spanish or English.
String guessLanguage(String text) {
  var spanish = 0;
  var english = 0;
  for (final word in text.toLowerCase().split(RegExp(r'[^a-záéíóúñü]+'))) {
    if (_spanishWords.contains(word)) spanish++;
    if (_englishWords.contains(word)) english++;
  }
  return english > spanish ? 'en' : 'es';
}
