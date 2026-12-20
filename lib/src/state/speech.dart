import 'dart:async';

import 'package:flutter/foundation.dart';

import '../content/article_markdown.dart';
import '../models/post.dart';

/// The voice of the operating system.
abstract interface class SpeechEngine {
  Future<bool> get available;

  /// Completes when the text was read or [stop] was called.
  /// [speed] is 1 for the normal pace.
  Future<void> speak(
    String text, {
    required String language,
    required double speed,
  });
  Future<void> stop();
}

/// Reads an article aloud, one sentence at a time. That makes pausing,
/// skipping and changing the speed work the same with every system voice.
class ArticleSpeech extends ChangeNotifier {
  ArticleSpeech({required this.engine});

  static const speeds = [.75, 1.0, 1.25, 1.5, 2.0];

  final SpeechEngine engine;

  /// Called before starting, to silence other sounds of the app.
  VoidCallback? onStart;

  Post? post;
  String? error;
  bool playing = false;
  double speed = 1;
  String _language = 'es';
  List<String> _chunks = const [];
  int _index = 0;

  /// Changes whenever the current reading loop has to end.
  int _session = 0;

  double get progress => _chunks.isEmpty ? 0 : _index / _chunks.length;

  Future<void> play(Post next, {String? body}) async {
    final text = body ?? next.body;
    post = next;
    _language = guessLanguage(text);
    _chunks = [next.title, ...speechChunks(text)];
    _index = 0;
    await _restart();
  }

  Future<void> resume() async {
    if (post != null && !playing) await _restart();
  }

  Future<void> pause() async {
    _session++;
    playing = false;
    notifyListeners();
    await engine.stop();
  }

  Future<void> skip(int sentences) async {
    if (post == null) return;
    _index = (_index + sentences).clamp(0, _chunks.length - 1);
    if (playing) {
      await _restart();
    } else {
      notifyListeners();
    }
  }

  Future<void> setSpeed(double value) async {
    speed = value;
    if (playing) {
      await _restart();
    } else {
      notifyListeners();
    }
  }

  Future<void> stop() async {
    _session++;
    playing = false;
    post = null;
    _chunks = const [];
    _index = 0;
    notifyListeners();
    await engine.stop();
  }

  /// Starts reading from the current sentence, without waiting for the end.
  Future<void> _restart() async {
    final session = ++_session;
    onStart?.call();
    playing = true;
    error = null;
    notifyListeners();
    await engine.stop();
    if (session == _session) unawaited(_read(session));
  }

  Future<void> _read(int session) async {
    while (session == _session && _index < _chunks.length) {
      try {
        await engine.speak(_chunks[_index], language: _language, speed: speed);
      } catch (e) {
        if (session != _session) return;
        error = e.toString();
        await pause();
        return;
      }
      if (session != _session) return;
      _index++;
      notifyListeners();
    }
    if (session == _session) await stop();
  }
}
