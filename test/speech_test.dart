import 'dart:async';

import 'package:binary_coffee_mobile/src/models/post.dart';
import 'package:binary_coffee_mobile/src/state/speech.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_backend.dart';

/// Speaks one chunk each time the test says it finished.
class ManualEngine implements SpeechEngine {
  final spoken = <String>[];
  final languages = <String>{};
  Completer<void>? _current;

  @override
  Future<bool> get available async => true;

  @override
  Future<void> speak(
    String text, {
    required String language,
    required double speed,
  }) {
    spoken.add(text);
    languages.add(language);
    return (_current = Completer<void>()).future;
  }

  Future<void> finishChunk() async {
    _current!.complete();
    await pumpEventQueue();
  }

  @override
  Future<void> stop() async {
    if (_current?.isCompleted == false) _current!.complete();
  }
}

void main() {
  late ManualEngine engine;
  late ArticleSpeech speech;
  final post = Post.fromJson(
    postJson(1, title: 'Hola', body: 'Esto es uno. Esto es dos. Esto es tres.'),
  );

  setUp(() {
    engine = ManualEngine();
    speech = ArticleSpeech(engine: engine);
  });

  test('reads the title and then every sentence', () async {
    await speech.play(post);
    await pumpEventQueue();
    expect(speech.playing, isTrue);
    for (var i = 0; i < 4; i++) {
      await engine.finishChunk();
    }

    expect(engine.spoken, [
      'Hola',
      'Esto es uno.',
      'Esto es dos.',
      'Esto es tres.',
    ]);
    expect(engine.languages, {'es'});
    expect(speech.playing, isFalse);
    expect(speech.post, isNull);
  });

  test('pausing and resuming repeats the interrupted sentence', () async {
    await speech.play(post);
    await pumpEventQueue();
    await engine.finishChunk();
    await speech.pause();
    await pumpEventQueue();
    expect(engine.spoken, hasLength(2));

    await speech.resume();
    await pumpEventQueue();
    expect(engine.spoken.last, 'Esto es uno.');
    expect(speech.progress, .25);
  });

  test('can skip sentences in both directions', () async {
    await speech.play(post);
    await pumpEventQueue();
    await speech.skip(2);
    await pumpEventQueue();
    expect(engine.spoken.last, 'Esto es dos.');
    await speech.skip(-1);
    await pumpEventQueue();
    expect(engine.spoken.last, 'Esto es uno.');
    await speech.skip(-9);
    await pumpEventQueue();
    expect(engine.spoken.last, 'Hola');
  });

  test('another article replaces the current one', () async {
    await speech.play(post);
    await pumpEventQueue();
    await speech.play(Post.fromJson(postJson(2, title: 'Otro', body: 'Fin.')));
    await pumpEventQueue();
    await engine.finishChunk();
    await engine.finishChunk();
    expect(engine.spoken, ['Hola', 'Otro', 'Fin.']);
  });

  test('a voice that fails stops the reading and tells why', () async {
    speech = ArticleSpeech(engine: BrokenEngine());
    await speech.play(post);
    await pumpEventQueue();
    expect(speech.playing, isFalse);
    expect(speech.error, contains('sin voz'));
  });
}

class BrokenEngine extends ManualEngine {
  @override
  Future<void> speak(
    String text, {
    required String language,
    required double speed,
  }) async => throw Exception('sin voz');
}
