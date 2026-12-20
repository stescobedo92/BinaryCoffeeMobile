import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/podcast_episode.dart';

/// Where the listener stopped in each episode.
class EpisodePositions {
  static const _key = 'podcast.positions';

  /// The farewell does not count: the episode is finished.
  static const _ending = Duration(seconds: 30);

  final Map<String, int> _seconds = {};

  Future<void> load() async {
    final raw = (await SharedPreferences.getInstance()).getString(_key);
    if (raw == null) return;
    try {
      _seconds.addAll((jsonDecode(raw) as Map<String, dynamic>).cast());
    } catch (error) {
      debugPrint('Ignoring damaged podcast positions: $error');
    }
  }

  Duration of(String episodeId) => Duration(seconds: _seconds[episodeId] ?? 0);

  void save(String episodeId, Duration position, {Duration? total}) {
    if (total != null && position >= total - _ending) {
      _seconds.remove(episodeId);
    } else {
      _seconds[episodeId] = position.inSeconds;
    }
  }

  Future<void> flush() async => (await SharedPreferences.getInstance())
      .setString(_key, jsonEncode(_seconds));
}

/// Plays the podcast while the user goes on using the app, or other apps.
class PodcastController extends ChangeNotifier {
  static const speeds = [.75, 1.0, 1.25, 1.5, 2.0];
  static const back = Duration(seconds: -15);
  static const forward = Duration(seconds: 30);

  final EpisodePositions positions = EpisodePositions();

  /// Created with the first episode: the audio backend starts with it.
  AudioPlayer? _player;
  final List<StreamSubscription<Object?>> _subscriptions = [];
  PodcastEpisode? current;
  bool preparing = false;
  double speed = 1;

  /// Called before starting, to silence other sounds of the app.
  VoidCallback? onStart;

  AudioPlayer get player => _player ??= _createPlayer();
  bool get playing => _player?.playing ?? false;

  AudioPlayer _createPlayer() {
    final player = AudioPlayer();
    _subscriptions
      ..add(
        player.playerStateStream.listen((state) {
          if (state.processingState == ProcessingState.completed) {
            unawaited(_finished());
          }
          notifyListeners();
        }, onError: (_) {}),
      )
      ..add(
        player
            .createPositionStream(
              minPeriod: const Duration(seconds: 5),
              maxPeriod: const Duration(seconds: 5),
            )
            .listen((_) => _remember(), onError: (_) {}),
      );
    return player;
  }

  Future<void> toggle(PodcastEpisode episode) async {
    if (preparing) return;
    if (current?.id == episode.id && playing) return pause();
    onStart?.call();
    if (current?.id != episode.id) {
      _remember();
      current = episode;
      preparing = true;
      notifyListeners();
      try {
        await player.setAudioSource(
          AudioSource.uri(
            Uri.parse(episode.audioUrl),
            tag: MediaItem(
              id: episode.id,
              title: episode.title,
              album: 'Espacio Binario',
              duration: episode.duration,
              artUri: Uri.tryParse(episode.imageUrl ?? ''),
            ),
          ),
          initialPosition: positions.of(episode.id),
        );
        await player.setSpeed(speed);
      } catch (_) {
        current = null;
        rethrow;
      } finally {
        preparing = false;
        notifyListeners();
      }
    }
    // Completes when the episode ends or is paused.
    unawaited(player.play());
  }

  Future<void> pause() async {
    _remember();
    await _player?.pause();
    notifyListeners();
  }

  Future<void> seekBy(Duration offset) async {
    final total = player.duration;
    var target = player.position + offset;
    if (target < Duration.zero) target = Duration.zero;
    if (total != null && target > total) target = total;
    await player.seek(target);
  }

  Future<void> setSpeed(double value) async {
    speed = value;
    notifyListeners();
    await _player?.setSpeed(value);
  }

  Future<void> close() async {
    _remember();
    current = null;
    notifyListeners();
    await _player?.stop();
  }

  Future<void> _finished() async {
    _remember();
    await _player?.pause();
    await _player?.seek(Duration.zero);
  }

  void _remember() {
    final episode = current;
    final player = _player;
    if (episode == null || player == null || preparing) return;
    if (player.position == Duration.zero) return;
    positions.save(episode.id, player.position, total: player.duration);
    unawaited(positions.flush());
  }

  @override
  void dispose() {
    _remember();
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    unawaited(_player?.dispose());
    super.dispose();
  }
}
