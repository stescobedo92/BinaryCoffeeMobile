import 'dart:async';

import 'package:flutter/material.dart';

import '../api/binary_coffee_api.dart';
import '../models/podcast_episode.dart';
import '../state/app_controller.dart';
import 'app_text.dart';
import 'navigation.dart';
import 'widgets/common.dart';
import 'widgets/podcast.dart';

class PodcastTab extends StatelessWidget {
  const PodcastTab({super.key, required this.controller});
  final AppController controller;

  @override
  Widget build(BuildContext context) {
    Future<void> toggle(PodcastEpisode episode) =>
        guard(context, () => controller.podcast.toggle(episode));
    return ListenableBuilder(
      listenable: controller.podcast,
      builder: (context, _) {
        final text = context.text;
        final podcast = controller.podcast;
        final current = podcast.current;
        return SliverPadding(
          padding: const EdgeInsets.fromLTRB(12, 16, 12, 32),
          sliver: SliverList.list(
            children: [
              Constrained(
                child: PodcastHeader(
                  onOpenSpotify: () => openExternal(
                    Uri.parse(BinaryCoffeeApi.espacioBinarioSpotifyUrl),
                  ),
                ),
              ),
              if (current != null)
                Constrained(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: PodcastPlayerBanner(
                      episode: current,
                      podcast: podcast,
                      onPlayPause: () => toggle(current),
                    ),
                  ),
                ),
              const SizedBox(height: 10),
              if (controller.loadingPodcasts)
                const Padding(
                  padding: EdgeInsets.only(top: 80),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (controller.podcastError != null)
                Constrained(
                  child: ErrorState(
                    message: controller.podcastError!,
                    onRetry: controller.refreshPodcasts,
                  ),
                )
              else if (controller.podcastEpisodes.isEmpty)
                EmptyLibrary(title: text.podcasts, message: text.podcastEmpty)
              else
                for (final episode in controller.podcastEpisodes)
                  if (episode.id != current?.id)
                    Constrained(
                      child: PodcastEpisodeCard(
                        episode: episode,
                        resumeAt: podcast.positions.of(episode.id),
                        onPlay: () => toggle(episode),
                      ),
                    ),
            ],
          ),
        );
      },
    );
  }
}
