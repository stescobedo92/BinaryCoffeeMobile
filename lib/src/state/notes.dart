import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api/binary_coffee_api.dart';
import '../models/post.dart';

/// A passage the reader marked, with an optional comment.
class Note {
  const Note({
    required this.id,
    required this.postId,
    required this.postName,
    required this.postTitle,
    required this.quote,
    required this.createdAt,
    this.comment = '',
  });

  factory Note.fromJson(Map<String, dynamic> json) => Note(
    id: json['id'] as String,
    postId: json['postId'] as String,
    postName: json['postName'] as String,
    postTitle: json['postTitle'] as String,
    quote: json['quote'] as String,
    comment: json['comment'] as String? ?? '',
    createdAt: DateTime.parse(json['createdAt'] as String),
  );

  final String id;
  final String postId;
  final String postName;
  final String postTitle;
  final String quote;
  final String comment;
  final DateTime createdAt;

  Note withComment(String value) => Note(
    id: id,
    postId: postId,
    postName: postName,
    postTitle: postTitle,
    quote: quote,
    comment: value,
    createdAt: createdAt,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'postId': postId,
    'postName': postName,
    'postTitle': postTitle,
    'quote': quote,
    'comment': comment,
    'createdAt': createdAt.toIso8601String(),
  };
}

class NotesController extends ChangeNotifier {
  static const _key = 'blog.notes';

  final List<Note> _notes = [];

  List<Note> get all => List.unmodifiable(_notes);
  List<Note> forPost(String postId) => [
    for (final note in _notes)
      if (note.postId == postId) note,
  ];

  Future<void> load() async {
    final raw = (await SharedPreferences.getInstance()).getString(_key);
    if (raw == null) return;
    try {
      final notes = [
        for (final item in jsonDecode(raw) as List<dynamic>)
          Note.fromJson(item as Map<String, dynamic>),
      ];
      _notes
        ..clear()
        ..addAll(notes);
      notifyListeners();
    } catch (error) {
      debugPrint('Ignoring damaged notes: $error');
    }
  }

  Future<Note> add(Post post, {required String quote}) async {
    final text = quote.trim();
    for (final note in _notes) {
      if (note.postId == post.id && note.quote == text) return note;
    }
    final now = DateTime.now();
    final note = Note(
      id: '${post.id}-${now.microsecondsSinceEpoch}-${_notes.length}',
      postId: post.id,
      postName: post.name,
      postTitle: post.title,
      quote: text,
      createdAt: now,
    );
    _notes.add(note);
    await _save();
    return note;
  }

  Future<void> setComment(String id, String comment) async {
    final index = _notes.indexWhere((note) => note.id == id);
    if (index < 0) return;
    _notes[index] = _notes[index].withComment(comment.trim());
    await _save();
  }

  Future<void> remove(String id) async {
    _notes.removeWhere((note) => note.id == id);
    await _save();
  }

  Future<void> _save() async {
    notifyListeners();
    await (await SharedPreferences.getInstance()).setString(
      _key,
      jsonEncode([for (final note in _notes) note.toJson()]),
    );
  }

  /// Ready for Obsidian, Notion or any other Markdown tool.
  String toMarkdown({required String title}) {
    final byPost = <String, List<Note>>{};
    for (final note in _notes) {
      (byPost[note.postId] ??= []).add(note);
    }
    final blocks = ['# $title'];
    for (final notes in byPost.values) {
      final first = notes.first;
      blocks.add(
        '## [${first.postTitle}](${BinaryCoffeeApi.siteUrl}/post/${first.postName})',
      );
      for (final note in notes) {
        blocks.add('> ${note.quote.replaceAll('\n', '\n> ')}');
        if (note.comment.isNotEmpty) blocks.add(note.comment);
      }
    }
    return '${blocks.join('\n\n')}\n';
  }
}
