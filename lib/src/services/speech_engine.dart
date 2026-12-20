import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

import '../state/speech.dart';
import 'linux_speech.dart';

SpeechEngine createSpeechEngine() =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.linux
    ? createLinuxSpeech()
    : _SystemSpeech();

class _SystemSpeech implements SpeechEngine {
  FlutterTts? _tts;

  Future<FlutterTts> _engine() async {
    final existing = _tts;
    if (existing != null) return existing;
    final tts = _tts = FlutterTts();
    await tts.awaitSpeakCompletion(true);
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
      await tts.setSharedInstance(true);
      // Goes on with the screen locked and with the silent switch on.
      await tts.setIosAudioCategory(IosTextToSpeechAudioCategory.playback, []);
    }
    return tts;
  }

  @override
  Future<bool> get available async => true;

  @override
  Future<void> speak(
    String text, {
    required String language,
    required double speed,
  }) async {
    final tts = await _engine();
    await tts.setLanguage(language == 'en' ? 'en-US' : 'es-ES');
    await tts.setSpeechRate(_rate(speed));
    await tts.speak(text);
  }

  /// Every system has its own scale: the normal pace is 1 in the browser and
  /// 0.5 elsewhere, where Apple voices also speed up much sooner.
  double _rate(double speed) {
    if (kIsWeb) return speed;
    final apple =
        defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.macOS;
    return apple ? .5 + (speed - 1) * .16 : .5 * speed;
  }

  @override
  Future<void> stop() async => _tts?.stop();
}
