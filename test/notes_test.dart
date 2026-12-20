import 'package:binary_coffee_mobile/src/models/post.dart';
import 'package:binary_coffee_mobile/src/state/notes.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_backend.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  final docker = Post.fromJson(
    postJson(1, title: 'Docker', name: 'dockerabcde'),
  );
  final git = Post.fromJson(postJson(2, title: 'Git', name: 'gitabcde'));

  test('a highlight and its note survive a restart', () async {
    final notes = NotesController();
    final note = await notes.add(docker, quote: 'una imagen');
    await notes.setComment(note.id, 'repasar');

    final restarted = NotesController();
    await restarted.load();

    final saved = restarted.forPost('1').single;
    expect((saved.quote, saved.comment), ('una imagen', 'repasar'));
  });

  test('the same passage is kept once', () async {
    final notes = NotesController();
    await notes.add(docker, quote: 'una imagen');
    await notes.add(docker, quote: ' una imagen ');
    expect(notes.all, hasLength(1));
  });

  test('can be removed', () async {
    final notes = NotesController();
    final note = await notes.add(docker, quote: 'una imagen');
    await notes.remove(note.id);
    expect(notes.all, isEmpty);
  });

  test('are exported to Markdown grouped by article', () async {
    final notes = NotesController();
    await notes.add(docker, quote: 'primera\nsegunda');
    await notes.add(git, quote: 'git rebase');
    final last = await notes.add(docker, quote: 'capas');
    await notes.setComment(last.id, 'ojo con esto');

    expect(
      notes.toMarkdown(title: 'Mis notas'),
      '# Mis notas\n\n'
      '## [Docker](https://binarycoffee.dev/post/dockerabcde)\n\n'
      '> primera\n> segunda\n\n'
      '> capas\n\nojo con esto\n\n'
      '## [Git](https://binarycoffee.dev/post/gitabcde)\n\n'
      '> git rebase\n',
    );
  });
}
