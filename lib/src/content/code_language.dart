import 'package:re_highlight/languages/bash.dart';
import 'package:re_highlight/languages/cpp.dart';
import 'package:re_highlight/languages/csharp.dart';
import 'package:re_highlight/languages/css.dart';
import 'package:re_highlight/languages/dart.dart';
import 'package:re_highlight/languages/dockerfile.dart';
import 'package:re_highlight/languages/graphql.dart';
import 'package:re_highlight/languages/ini.dart';
import 'package:re_highlight/languages/java.dart';
import 'package:re_highlight/languages/javascript.dart';
import 'package:re_highlight/languages/json.dart';
import 'package:re_highlight/languages/kotlin.dart';
import 'package:re_highlight/languages/nginx.dart';
import 'package:re_highlight/languages/php.dart';
import 'package:re_highlight/languages/python.dart';
import 'package:re_highlight/languages/rust.dart';
import 'package:re_highlight/languages/sql.dart';
import 'package:re_highlight/languages/typescript.dart';
import 'package:re_highlight/languages/xml.dart';
import 'package:re_highlight/languages/yaml.dart';
import 'package:re_highlight/re_highlight.dart';

/// Grammars for the languages the blog writes about.
final Highlight codeHighlight = Highlight()
  ..registerLanguages({
    'javascript': langJavascript,
    'typescript': langTypescript,
    'python': langPython,
    'bash': langBash,
    'java': langJava,
    'csharp': langCsharp,
    'cpp': langCpp,
    'php': langPhp,
    'rust': langRust,
    'sql': langSql,
    'xml': langXml,
    'css': langCss,
    'json': langJson,
    'yaml': langYaml,
    'dockerfile': langDockerfile,
    'nginx': langNginx,
    'ini': langIni,
    'kotlin': langKotlin,
    'graphql': langGraphql,
    'dart': langDart,
  });

const _aliases = {
  'c#': 'csharp',
  'c++': 'cpp',
  'c': 'cpp',
  'html': 'xml',
  'shell': 'bash',
  'console': 'bash',
  'docker': 'dockerfile',
  'yml': 'yaml',
  'js': 'javascript',
  'jsx': 'javascript',
  'ts': 'typescript',
  'tsx': 'typescript',
  'toml': 'ini',
};

/// Shapes that leave no doubt, checked in this order.
final _signatures = <(String, RegExp)>[
  (
    'dockerfile',
    RegExp(
      r'^FROM \S+[\s\S]*^(RUN|COPY|CMD|WORKDIR|ADD|ENTRYPOINT|EXPOSE|ENV) ',
      multiLine: true,
    ),
  ),
  (
    'bash',
    RegExp(
      r'^(\s*(#(?!!|include|define)[^\n]*)?\n)*\s*'
      r'(\$ \S|#!/bin/|\./\S|if \[|for \w+ in [^\n]*; *do|export [A-Z_]+=|'
      r'(sudo|apt|apt-get|npm|npx|yarn|git|docker|docker-compose|cd|ls|mkdir|'
      r'curl|wget|pip|pip3|python3? (-m|\S+\.py)|ng|nx|chmod|chown|echo|cat|'
      r'source|systemctl|snap|cargo|rustup|heroku|dotnet|ssh|ssh-keygen|scp|'
      r'nano|vim|rm|cp|mv|touch|gh|brew|dnf|tar|ffmpeg|virtualenv|wg|node|'
      r'wg-quick|mongodump|mongorestore|youtube-dl) \S)',
    ),
  ),
  (
    'sql',
    RegExp(
      r'^\s*(--[^\n]*\n\s*)*(SELECT|INSERT INTO|UPDATE|DELETE FROM|CREATE|'
      r'ALTER|DROP|GRANT)\s[\s\S]*(FROM|VALUES|SET|TABLE|INDEX|VIEW|DATABASE|'
      r'TRIGGER|PROCEDURE|FUNCTION|USER|ON)\b',
      caseSensitive: false,
    ),
  ),
  (
    'nginx',
    RegExp(
      r'^\s*(server|upstream|http|location [^\n{]*)\s*\{[\s\S]*'
      r'(listen|proxy_pass|server_name|root|return)\s',
      multiLine: true,
    ),
  ),
  (
    'css',
    RegExp(r'^\s*(/\*[\s\S]*?\*/\s*)?[.#@:\w][^\n{};=()]*\{\s*[\w-]+:[^;{}]+;'),
  ),
  ('cpp', RegExp(r'^\s*#(include|define)\b|\bstd::', multiLine: true)),
  ('ini', RegExp(r'^\s*\[[\w .:-]+\]\s*\n\s*[\w.-]+\s*=')),
];

/// What the code of an article is about, from its tags.
const _web = ['typescript', 'javascript', 'json', 'xml'];
const _byTag = <String, List<String>>{
  'javascript': _web,
  'typescript': _web,
  'nodejs': _web,
  'expressjs': _web,
  'angular': _web,
  'angularjs': _web,
  'react': _web,
  'vue': _web,
  'jest': _web,
  'web': _web,
  'css': _web,
  'chrome': _web,
  'firefox': _web,
  'python': ['python'],
  'django': ['python', 'xml'],
  'graphene': ['python', 'json'],
  'graphql': ['graphql', 'json'],
  'tensorflow': ['python'],
  'c#': ['csharp', 'xml', 'json'],
  'NET': ['csharp', 'xml', 'json'],
  'blazor': ['csharp', 'xml'],
  'java': ['java'],
  'kotlin': ['kotlin'],
  'rust': ['rust', 'ini', 'json'],
  'c++': ['cpp'],
  'arduino': ['cpp'],
  'electronic': ['cpp'],
  'icpc': ['cpp', 'python'],
  'php': ['php'],
  'wordpress': ['php'],
  'docker': ['yaml'],
  'github': ['yaml'],
  'gitlab': ['yaml'],
  'sql': ['sql'],
  'jwt': ['json', 'javascript'],
};
const _common = ['javascript', 'python', 'cpp', 'json', 'yaml', 'xml'];

/// Below this score the guess is a coincidence, not a language.
const _minRelevance = 3;
const _sample = 1500;

/// Language of a code block, or null when it looks like plain output.
///
/// Nearly every block of the blog comes without its language and the
/// automatic detection alone confuses similar ones, so the [tags] of the
/// article narrow the candidates.
String? detectLanguage(
  String code, {
  String? declared,
  Iterable<String> tags = const [],
}) {
  final name = declared?.trim().toLowerCase() ?? '';
  if (name.isNotEmpty) {
    final language = _aliases[name] ?? name;
    return codeHighlight.getLanguage(language) == null ? null : language;
  }
  for (final (language, shape) in _signatures) {
    if (shape.hasMatch(code)) return language;
  }
  final candidates = {for (final tag in tags) ...?_byTag[tag]};
  final sample = code.length > _sample ? code.substring(0, _sample) : code;
  final guess = codeHighlight.highlightAuto(
    sample,
    (candidates.isEmpty ? _common : candidates).toList(),
  );
  return guess.relevance >= _minRelevance ? guess.language : null;
}
