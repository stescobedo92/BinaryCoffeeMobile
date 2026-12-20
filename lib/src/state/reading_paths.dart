import 'dart:convert';

import 'package:flutter/services.dart';

import '../models/post.dart';

/// Articles of the blog chosen and sorted to learn a subject.
class ReadingPath {
  const ReadingPath({
    required this.id,
    required this.icon,
    required this.articles,
    required this.titles,
    required this.descriptions,
  });

  factory ReadingPath.fromJson(Map<String, dynamic> json) => ReadingPath(
    id: json['id'] as String,
    icon: json['icon'] as String,
    articles: (json['articles'] as List<dynamic>).cast<String>(),
    titles: (json['title'] as Map<String, dynamic>).cast<String, String>(),
    descriptions: (json['description'] as Map<String, dynamic>)
        .cast<String, String>(),
  );

  final String id;
  final String icon;

  /// Names (slugs) of the articles, in reading order.
  final List<String> articles;
  final Map<String, String> titles;
  final Map<String, String> descriptions;

  String title(String language) => titles[language] ?? titles['en']!;
  String description(String language) =>
      descriptions[language] ?? descriptions['en']!;

  /// Articles that are still in the blog.
  List<Post> resolve(Post? Function(String name) find) => [
    for (final name in articles) ?find(name),
  ];
}

List<ReadingPath> parseReadingPaths(String source) => [
  for (final item in jsonDecode(source) as List<dynamic>)
    ReadingPath.fromJson(item as Map<String, dynamic>),
];

Future<List<ReadingPath>> loadReadingPaths() async => parseReadingPaths(
  await rootBundle.loadString('assets/data/reading_paths.json'),
);
