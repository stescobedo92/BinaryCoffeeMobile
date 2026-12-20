import 'dart:io';

import '../state/speech.dart';

SpeechEngine createLinuxSpeech() => SpeechDispatcher();

/// Linux desktops read aloud with speech-dispatcher, through `spd-say`.
class SpeechDispatcher implements SpeechEngine {
  SpeechDispatcher({this.command = 'spd-say', this.extraArguments = const []});

  final String command;
  final List<String> extraArguments;
  Process? _process;

  @override
  Future<bool> get available async {
    try {
      return (await Process.run(command, ['--version'])).exitCode == 0;
    } on ProcessException {
      return false;
    }
  }

  @override
  Future<void> speak(
    String text, {
    required String language,
    required double speed,
  }) async {
    final process = _process = await Process.start(command, [
      ...extraArguments,
      '--wait',
      '--language',
      language,
      '--rate',
      // From -100 to 100, 0 is the normal pace.
      '${((speed - 1) * 60).round().clamp(-100, 100)}',
      '--',
      text,
    ]);
    await Future.wait([
      process.stdout.drain<void>(),
      process.stderr.drain<void>(),
    ]);
    await process.exitCode;
  }

  @override
  Future<void> stop() async {
    final process = _process;
    if (process == null) return;
    _process = null;
    process.kill();
    await Process.run(command, ['--cancel']);
  }
}
