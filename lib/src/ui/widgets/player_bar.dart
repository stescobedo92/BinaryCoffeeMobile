import 'package:flutter/material.dart';

import '../../state/app_controller.dart';
import '../../state/podcast_controller.dart';
import '../../state/speech.dart';
import '../app_text.dart';
import 'common.dart';
import 'podcast.dart';

/// What is being heard, reachable from every screen.
class PlayerBar extends StatelessWidget {
  const PlayerBar({
    super.key,
    required this.controller,
    this.onOpenPodcast,
    this.atBottom = true,
  });

  final AppController controller;
  final VoidCallback? onOpenPodcast;

  /// Nothing goes below it, so it keeps clear of the system gestures.
  final bool atBottom;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([controller.speech, controller.podcast]),
    builder: (context, _) {
      final reading = controller.speech.post != null;
      final episode = controller.podcast.current != null;
      if (!reading && !episode) return const SizedBox.shrink();
      return Material(
        color: Theme.of(context).colorScheme.surfaceContainerHigh,
        child: SafeArea(
          top: false,
          bottom: atBottom,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (reading) _SpeechBar(controller: controller),
              if (episode)
                _PodcastBar(podcast: controller.podcast, onOpen: onOpenPodcast),
            ],
          ),
        ),
      );
    },
  );
}

class _Bar extends StatelessWidget {
  const _Bar({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.actions,
    this.progress,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final List<Widget> actions;
  final double? progress;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surfaceContainerHigh,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          LinearProgressIndicator(value: progress ?? 0, minHeight: 2),
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: onTap,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
                    child: Row(
                      children: [
                        Icon(icon, size: 20, color: theme.colorScheme.primary),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                subtitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              ...actions,
            ],
          ),
        ],
      ),
    );
  }
}

/// Button that shows the current speed and lets the user change it.
class SpeedButton extends StatelessWidget {
  const SpeedButton({
    super.key,
    required this.speed,
    required this.options,
    required this.onChanged,
  });

  final double speed;
  final List<double> options;
  final ValueChanged<double> onChanged;

  static String label(double value) =>
      '${value.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '')}x';

  @override
  Widget build(BuildContext context) => PopupMenuButton<double>(
    tooltip: context.text.speed,
    initialValue: speed,
    onSelected: onChanged,
    itemBuilder: (_) => [
      for (final option in options)
        PopupMenuItem(value: option, child: Text(label(option))),
    ],
    child: Padding(
      padding: const EdgeInsets.all(8),
      child: Text(
        label(speed),
        style: Theme.of(
          context,
        ).textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w800),
      ),
    ),
  );
}

class _SpeechBar extends StatelessWidget {
  const _SpeechBar({required this.controller});
  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final speech = controller.speech;
    final text = context.text;
    return _Bar(
      icon: Icons.record_voice_over_outlined,
      title: speech.post!.title,
      subtitle: speech.error ?? text.listen,
      progress: speech.progress,
      actions: [
        SpeedButton(
          speed: speech.speed,
          options: ArticleSpeech.speeds,
          onChanged: speech.setSpeed,
        ),
        IconButton(
          tooltip: text.previousSentence,
          onPressed: () => speech.skip(-1),
          icon: const Icon(Icons.skip_previous_rounded),
        ),
        IconButton(
          tooltip: speech.playing ? text.pause : text.play,
          onPressed: speech.playing ? speech.pause : speech.resume,
          icon: Icon(
            speech.playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
          ),
        ),
        IconButton(
          tooltip: text.nextSentence,
          onPressed: () => speech.skip(1),
          icon: const Icon(Icons.skip_next_rounded),
        ),
        IconButton(
          tooltip: text.stop,
          onPressed: speech.stop,
          icon: const Icon(Icons.close_rounded),
        ),
      ],
    );
  }
}

class _PodcastBar extends StatelessWidget {
  const _PodcastBar({required this.podcast, this.onOpen});
  final PodcastController podcast;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final text = context.text;
    final episode = podcast.current!;
    return StreamBuilder<Duration>(
      stream: podcast.player.positionStream,
      builder: (context, snapshot) {
        final position = snapshot.data ?? Duration.zero;
        final total = podcast.player.duration ?? episode.duration;
        return _Bar(
          icon: Icons.podcasts,
          title: episode.title,
          subtitle: [
            formatDuration(position),
            if (total != null) formatDuration(total),
          ].join(' / '),
          progress: total == null || total == Duration.zero
              ? 0
              : (position.inMilliseconds / total.inMilliseconds).clamp(0, 1),
          onTap: onOpen,
          actions: [
            SpeedButton(
              speed: podcast.speed,
              options: PodcastController.speeds,
              onChanged: podcast.setSpeed,
            ),
            IconButton(
              tooltip: text.rewind15,
              onPressed: () => podcast.seekBy(PodcastController.back),
              icon: const Icon(Icons.fast_rewind_rounded),
            ),
            IconButton(
              tooltip: podcast.playing ? text.pause : text.play,
              onPressed: podcast.preparing
                  ? null
                  : () => guard(context, () => podcast.toggle(episode)),
              icon: podcast.preparing
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Icon(
                      podcast.playing
                          ? Icons.pause_rounded
                          : Icons.play_arrow_rounded,
                    ),
            ),
            IconButton(
              tooltip: text.forward30,
              onPressed: () => podcast.seekBy(PodcastController.forward),
              icon: const Icon(Icons.fast_forward_rounded),
            ),
            IconButton(
              tooltip: text.close,
              onPressed: podcast.close,
              icon: const Icon(Icons.close_rounded),
            ),
          ],
        );
      },
    );
  }
}
