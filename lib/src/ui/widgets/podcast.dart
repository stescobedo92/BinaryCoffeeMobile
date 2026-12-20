import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:intl/intl.dart';
import 'package:just_audio/just_audio.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../api/binary_coffee_api.dart';
import '../../models/podcast_episode.dart';
import '../../state/podcast_controller.dart';
import '../app_text.dart';
import 'player_bar.dart';

class PodcastHeader extends StatelessWidget {
  const PodcastHeader({super.key, required this.onOpenSpotify});

  final VoidCallback onOpenSpotify;

  @override
  Widget build(BuildContext context) {
    final text = context.text;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: Theme.of(context).dividerColor.withValues(alpha: .32),
        ),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: const _PodcastArtwork(
              url: BinaryCoffeeApi.espacioBinarioArtworkUrl,
              size: 58,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  text.espacioBinario,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  text.podcastCopy,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          IconButton.filledTonal(
            tooltip: text.openSpotify,
            onPressed: onOpenSpotify,
            icon: const FaIcon(FontAwesomeIcons.spotify, size: 18),
          ),
        ],
      ),
    );
  }
}

class PodcastEpisodeCard extends StatelessWidget {
  const PodcastEpisodeCard({
    super.key,
    required this.episode,
    required this.onPlay,
    this.resumeAt = Duration.zero,
  });

  final PodcastEpisode episode;
  final VoidCallback onPlay;

  /// Where the listener stopped the last time.
  final Duration resumeAt;

  @override
  Widget build(BuildContext context) {
    final text = context.text;
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _PodcastArtwork(url: episode.imageUrl, size: 58),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    episode.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    [
                      DateFormat.yMMMd(text.locale).format(episode.publishedAt),
                      if (episode.duration != null)
                        formatDuration(episode.duration!),
                      if (resumeAt > Duration.zero)
                        text.resumeAt(formatDuration(resumeAt)),
                    ].join(' · '),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.textTheme.bodySmall?.color?.withValues(
                        alpha: .7,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    episode.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              tooltip: text.play,
              onPressed: onPlay,
              icon: const Icon(Icons.play_arrow_rounded),
            ),
          ],
        ),
      ),
    );
  }
}

class PodcastPlayerBanner extends StatelessWidget {
  const PodcastPlayerBanner({
    super.key,
    required this.episode,
    required this.podcast,
    required this.onPlayPause,
  });

  final PodcastEpisode episode;
  final PodcastController podcast;
  final VoidCallback onPlayPause;

  @override
  Widget build(BuildContext context) {
    final text = context.text;
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.primary.withValues(alpha: .12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: theme.colorScheme.primary.withValues(alpha: .32),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _PodcastArtwork(url: episode.imageUrl, size: 78),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      text.nowPlaying,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: theme.colorScheme.primary,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      episode.title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      DateFormat.yMMMd(text.locale).format(episode.publishedAt),
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _PodcastProgress(player: podcast.player),
          _controls(context),
          const SizedBox(height: 8),
          Text(
            _podcastMainDescription(episode.description),
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          const _PodcastSocialLinks(),
        ],
      ),
    );
  }

  Widget _controls(BuildContext context) {
    final text = context.text;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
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
        const SizedBox(width: 8),
        IconButton.filled(
          tooltip: podcast.playing ? text.pause : text.play,
          onPressed: podcast.preparing ? null : onPlayPause,
          icon: podcast.preparing
              ? const SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Icon(podcast.playing ? Icons.pause : Icons.play_arrow_rounded),
        ),
        const SizedBox(width: 8),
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
  }
}

class _PodcastSocialLinks extends StatelessWidget {
  const _PodcastSocialLinks();

  static const _telegramUrl = 'https://t.me/binarycoffeedev';
  static const _twitterUrl = 'https://twitter.com/espac10binar10';
  static const _websiteUrl = BinaryCoffeeApi.siteUrl;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _PodcastSocialButton(
          tooltip: 'Telegram',
          onPressed: () => launchUrl(
            Uri.parse(_telegramUrl),
            mode: LaunchMode.externalApplication,
          ),
          icon: const FaIcon(FontAwesomeIcons.telegram, size: 18),
        ),
        const SizedBox(width: 8),
        _PodcastSocialButton(
          tooltip: 'Twitter',
          onPressed: () => launchUrl(
            Uri.parse(_twitterUrl),
            mode: LaunchMode.externalApplication,
          ),
          icon: const FaIcon(FontAwesomeIcons.twitter, size: 18),
        ),
        const SizedBox(width: 8),
        _PodcastSocialButton(
          tooltip: BinaryCoffeeApi.siteUrl,
          onPressed: () => launchUrl(
            Uri.parse(_websiteUrl),
            mode: LaunchMode.externalApplication,
          ),
          icon: const Icon(Icons.public_rounded, size: 18),
        ),
      ],
    );
  }
}

class _PodcastSocialButton extends StatelessWidget {
  const _PodcastSocialButton({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
  });

  final String tooltip;
  final Widget icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton.filledTonal(
      tooltip: tooltip,
      iconSize: 18,
      style: IconButton.styleFrom(
        fixedSize: const Size.square(36),
        minimumSize: const Size.square(36),
        maximumSize: const Size.square(36),
        padding: EdgeInsets.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        visualDensity: VisualDensity.compact,
      ),
      onPressed: onPressed,
      icon: icon,
    );
  }
}

class _PodcastProgress extends StatelessWidget {
  const _PodcastProgress({required this.player});

  final AudioPlayer player;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Duration>(
      stream: player.positionStream,
      builder: (context, positionSnapshot) {
        final position = positionSnapshot.data ?? Duration.zero;
        return StreamBuilder<Duration?>(
          stream: player.durationStream,
          builder: (context, durationSnapshot) {
            final duration = durationSnapshot.data ?? player.duration;
            final max = duration?.inMilliseconds.toDouble() ?? 1;
            final value = position.inMilliseconds.clamp(0, max.toInt());
            return Column(
              children: [
                Slider(
                  value: value.toDouble(),
                  max: max <= 0 ? 1 : max,
                  onChanged: duration == null
                      ? null
                      : (next) =>
                            player.seek(Duration(milliseconds: next.round())),
                ),
                Row(
                  children: [
                    Text(formatDuration(position)),
                    const Spacer(),
                    Text(duration == null ? '--:--' : formatDuration(duration)),
                  ],
                ),
              ],
            );
          },
        );
      },
    );
  }
}

class _PodcastArtwork extends StatelessWidget {
  const _PodcastArtwork({required this.url, required this.size});

  final String? url;
  final double size;

  @override
  Widget build(BuildContext context) {
    final imageUrl = url;
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: imageUrl == null || imageUrl.isEmpty
          ? Image.asset(
              'assets/images/app_icon.png',
              height: size,
              width: size,
              fit: BoxFit.cover,
            )
          : CachedNetworkImage(
              imageUrl: imageUrl,
              height: size,
              width: size,
              fit: BoxFit.cover,
              placeholder: (_, _) => Container(
                height: size,
                width: size,
                color: Theme.of(context).colorScheme.primaryContainer,
              ),
              errorWidget: (_, _, _) => Image.asset(
                'assets/images/app_icon.png',
                height: size,
                width: size,
                fit: BoxFit.cover,
              ),
            ),
    );
  }
}

String formatDuration(Duration duration) {
  final hours = duration.inHours;
  final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
  final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
  if (hours > 0) return '$hours:$minutes:$seconds';
  return '${duration.inMinutes}:$seconds';
}

String _podcastMainDescription(String value) {
  final markerIndex = value.toLowerCase().indexOf('nuestras plataformas:');
  if (markerIndex < 0) return value;
  return value.substring(0, markerIndex).trim();
}
