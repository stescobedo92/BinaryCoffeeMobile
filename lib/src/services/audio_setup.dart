import 'package:flutter/foundation.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:just_audio_media_kit/just_audio_media_kit.dart';

/// Prepares the audio of each platform. Must run before creating a player.
Future<void> setUpAudio() async {
  if (kIsWeb) return;
  switch (defaultTargetPlatform) {
    case TargetPlatform.windows || TargetPlatform.linux:
      // just_audio has no backend of its own for these systems.
      JustAudioMediaKit.title = 'Binary Coffee';
      JustAudioMediaKit.ensureInitialized();
    case TargetPlatform.android || TargetPlatform.iOS || TargetPlatform.macOS:
      await JustAudioBackground.init(
        androidNotificationChannelId: 'dev.binarycoffee.podcast',
        androidNotificationChannelName: 'Podcast',
        androidNotificationIcon: 'drawable/ic_stat_coffee',
        androidNotificationOngoing: true,
        fastForwardInterval: const Duration(seconds: 30),
        rewindInterval: const Duration(seconds: 15),
      );
    case TargetPlatform.fuchsia:
      break;
  }
}
