import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api/binary_coffee_api.dart';
import '../models/podcast_episode.dart';
import '../models/post.dart';
import '../state/app_controller.dart';
import 'app_text.dart';
import 'article_screen.dart';
import 'author_screen.dart';
import 'draft_sheet.dart';
import 'profile_sheet.dart';
import 'widgets/common.dart';
import 'widgets/feed.dart';
import 'widgets/podcast.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _scrollController = ScrollController();
  final _searchController = TextEditingController();
  final _podcastPlayer = AudioPlayer();
  StreamSubscription<Uri>? _linkSubscription;
  Timer? _debounce;
  PodcastEpisode? _currentEpisode;
  bool _podcastPreparing = false;
  int _tabIndex = 0;

  AppController get controller => widget.controller;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(() {
      if (_scrollController.position.pixels >
          _scrollController.position.maxScrollExtent - 320) {
        controller.loadMore();
      }
    });
    _listenForAuthLinks();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _linkSubscription?.cancel();
    _podcastPlayer.dispose();
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = context.text;
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final width = MediaQuery.sizeOf(context).width;
        final wide = width >= 840;
        return Scaffold(
          appBar: AppBar(
            titleSpacing: 8,
            title: Row(
              children: [
                Image.asset(
                  'assets/images/title_icon.png',
                  height: 22,
                  width: 22,
                  fit: BoxFit.contain,
                ),
                const SizedBox(width: 7),
                Text(
                  'Binary Coffee',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.primary,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            actions: [
              IconButton(
                tooltip: controller.darkMode ? text.lightMode : text.darkMode,
                onPressed: () => controller.setDarkMode(!controller.darkMode),
                icon: Icon(
                  controller.darkMode
                      ? Icons.light_mode_outlined
                      : Icons.dark_mode_outlined,
                ),
              ),
              IconButton(
                tooltip: text.language,
                onPressed: () => controller.setLanguageCode(
                  controller.languageCode == 'en' ? 'es' : 'en',
                ),
                icon: Text(
                  controller.languageCode.toUpperCase(),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              IconButton(
                tooltip: text.profile,
                onPressed: () => _openProfile(context),
                icon: controller.session?.avatarUrl == null
                    ? const Icon(Icons.person_outline)
                    : CircleAvatar(
                        radius: 13,
                        backgroundImage: NetworkImage(
                          controller.session!.avatarUrl!,
                        ),
                      ),
              ),
            ],
          ),
          body: RefreshIndicator(
            onRefresh: controller.refresh,
            child: CustomScrollView(
              controller: _scrollController,
              slivers: [
                if (_tabIndex == 0) ..._homeSlivers(context, wide),
                if (_tabIndex == 1)
                  _savedSliver(
                    context,
                    title: text.saved,
                    posts: controller.favoritePosts,
                    empty: text.savedEmpty,
                  ),
                if (_tabIndex == 2)
                  _savedSliver(
                    context,
                    title: text.history,
                    posts: controller.readHistoryPosts,
                    empty: text.historyEmpty,
                  ),
                if (_tabIndex == 3)
                  _savedSliver(
                    context,
                    title: text.offline,
                    posts: controller.cachedPosts,
                    empty: text.offlineEmpty,
                  ),
                if (_tabIndex == 4) _podcastSliver(context),
              ],
            ),
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _tabIndex,
            onDestinationSelected: _selectTab,
            destinations: [
              NavigationDestination(
                icon: const Icon(Icons.dynamic_feed_outlined),
                selectedIcon: const Icon(Icons.dynamic_feed),
                label: text.home,
              ),
              NavigationDestination(
                icon: const Icon(Icons.bookmark_border),
                selectedIcon: const Icon(Icons.bookmark),
                label: text.saved,
              ),
              NavigationDestination(
                icon: const Icon(Icons.history_outlined),
                selectedIcon: const Icon(Icons.history),
                label: text.history,
              ),
              NavigationDestination(
                icon: const Icon(Icons.offline_pin_outlined),
                selectedIcon: const Icon(Icons.offline_pin),
                label: text.offline,
              ),
              NavigationDestination(
                icon: const Icon(Icons.podcasts_outlined),
                selectedIcon: const Icon(Icons.podcasts),
                label: text.podcasts,
              ),
            ],
          ),
          floatingActionButton: controller.session == null
              ? null
              : FloatingActionButton.extended(
                  onPressed: () => _openDraft(context),
                  icon: const Icon(Icons.edit_note_outlined),
                  label: Text(text.draft),
                ),
        );
      },
    );
  }

  List<Widget> _homeSlivers(BuildContext context, bool wide) => [
    SliverToBoxAdapter(
      child: FeedHeader(
        controller: controller,
        searchController: _searchController,
        onSearch: _onSearchChanged,
        onFilters: () => _openFilters(context),
      ),
    ),
    if (controller.newPostName != null)
      SliverToBoxAdapter(
        child: Constrained(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
            child: FilledButton.tonalIcon(
              onPressed: controller.refresh,
              icon: const Icon(Icons.fiber_new_outlined),
              label: Text(context.text.newArticles),
            ),
          ),
        ),
      ),
    if (controller.authorName != null)
      SliverToBoxAdapter(
        child: Constrained(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
            child: MaterialBanner(
              content: Text(context.text.authorPosts(controller.authorName!)),
              leading: const Icon(Icons.person_search_outlined),
              actions: [
                TextButton(
                  onPressed: controller.clearAuthorFilter,
                  child: Text(context.text.clear),
                ),
              ],
            ),
          ),
        ),
      ),
    if (controller.search.isEmpty &&
        controller.selectedTags.isEmpty &&
        controller.authorName == null)
      SliverToBoxAdapter(
        child: Constrained(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
            child: Column(
              children: [
                HighlightRail(
                  title: context.text.mostViewed,
                  posts: controller.topViewedPosts,
                  onOpen: (post) => _openPost(context, post),
                ),
                HighlightRail(
                  title: context.text.mostCommented,
                  posts: controller.topCommentedPosts,
                  onOpen: (post) => _openPost(context, post),
                ),
                HighlightRail(
                  title: context.text.mostLiked,
                  posts: controller.topLikedPosts,
                  onOpen: (post) => _openPost(context, post),
                ),
              ],
            ),
          ),
        ),
      ),
    if (controller.loading && controller.posts.isEmpty)
      const SliverFillRemaining(
        child: Center(child: CircularProgressIndicator()),
      ),
    if (controller.error != null && controller.posts.isEmpty)
      SliverFillRemaining(
        child: ErrorState(
          message: controller.error!,
          onRetry: controller.refresh,
        ),
      ),
    if (!controller.loading || controller.posts.isNotEmpty)
      SliverPadding(
        padding: EdgeInsets.fromLTRB(wide ? 24 : 12, 12, wide ? 24 : 12, 12),
        sliver: SliverList.builder(
          itemCount: controller.posts.length + 1,
          itemBuilder: (context, index) {
            if (index == controller.posts.length) {
              return LoadMore(controller: controller);
            }
            final post = controller.posts[index];
            return Constrained(
              child: PostCard(
                post: post,
                index: index + 1,
                signedIn: controller.session != null,
                favorite: controller.favoritePostIds.contains(post.id),
                liked: controller.likedPostIds.contains(post.id),
                onAuthor: (author) => _openAuthor(context, author),
                onLike: () => _guarded(context, () => controller.like(post)),
                onFavorite: () => controller.toggleFavorite(post),
                onShare: () => _share(post),
                onOpen: () => _openPost(context, post),
              ),
            );
          },
        ),
      ),
  ];

  void _selectTab(int value) {
    setState(() => _tabIndex = value);
    if (value == 4) unawaited(controller.loadPodcasts());
  }

  Widget _podcastSliver(BuildContext context) {
    final text = context.text;
    if (!controller.loadingPodcasts &&
        controller.podcastEpisodes.isEmpty &&
        controller.podcastError == null) {
      unawaited(controller.loadPodcasts());
    }
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(12, 16, 12, 88),
      sliver: SliverList(
        delegate: SliverChildListDelegate([
          Constrained(
            child: PodcastHeader(
              onOpenSpotify: () => launchUrl(
                Uri.parse(BinaryCoffeeApi.espacioBinarioSpotifyUrl),
                mode: LaunchMode.externalApplication,
              ),
            ),
          ),
          if (_currentEpisode != null)
            Constrained(
              child: Padding(
                padding: const EdgeInsets.only(top: 10),
                child: PodcastPlayerBanner(
                  episode: _currentEpisode!,
                  player: _podcastPlayer,
                  preparing: _podcastPreparing,
                  onBack: _closePodcastPlayer,
                  onPlayPause: () => _playPauseEpisode(_currentEpisode!),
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
            for (final episode in controller.podcastEpisodes.where(
              (episode) => episode.id != _currentEpisode?.id,
            ))
              Constrained(
                child: PodcastEpisodeCard(
                  episode: episode,
                  selected: false,
                  preparing: false,
                  player: _podcastPlayer,
                  onPlayPause: () => _playPauseEpisode(episode),
                ),
              ),
        ]),
      ),
    );
  }

  Widget _savedSliver(
    BuildContext context, {
    required String title,
    required List<Post> posts,
    required String empty,
  }) {
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(12, 16, 12, 88),
      sliver: posts.isEmpty
          ? SliverFillRemaining(
              hasScrollBody: false,
              child: EmptyLibrary(title: title, message: empty),
            )
          : SliverList.builder(
              itemCount: posts.length + 1,
              itemBuilder: (context, index) {
                if (index == 0) {
                  return Constrained(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Text(
                        title,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  );
                }
                final post = posts[index - 1];
                return Constrained(
                  child: PostCard(
                    post: post,
                    index: index,
                    signedIn: controller.session != null,
                    favorite: controller.favoritePostIds.contains(post.id),
                    liked: controller.likedPostIds.contains(post.id),
                    onAuthor: (author) => _openAuthor(context, author),
                    onLike: () =>
                        _guarded(context, () => controller.like(post)),
                    onFavorite: () => controller.toggleFavorite(post),
                    onShare: () => _share(post),
                    onOpen: () => _openPost(context, post),
                  ),
                );
              },
            ),
    );
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(
      const Duration(milliseconds: 420),
      () => controller.setSearch(value),
    );
  }

  void _listenForAuthLinks() {
    final appLinks = AppLinks();
    appLinks.getInitialLink().then(_handleAuthLink);
    _linkSubscription = appLinks.uriLinkStream.listen(_handleAuthLink);
  }

  Future<void> _handleAuthLink(Uri? uri) async {
    if (uri == null) return;
    final handled = await controller.handleAuthRedirect(uri);
    if (handled && mounted) {
      Navigator.of(context).maybePop();
      showSnack(context, context.text.githubSignedIn);
      return;
    }
    final name = _postNameFromUri(uri);
    if (name == null || !mounted) return;
    try {
      final post = await controller.api.getPostByName(name);
      if (post != null && mounted) _openPost(context, post);
    } catch (_) {}
  }

  String? _postNameFromUri(Uri uri) {
    if (uri.scheme == 'binarycoffee' && uri.host == 'post') {
      return uri.pathSegments.isEmpty ? null : uri.pathSegments.first;
    }
    if (uri.host == 'binarycoffee.dev' &&
        uri.pathSegments.length >= 2 &&
        uri.pathSegments.first == 'post') {
      return uri.pathSegments[1];
    }
    return null;
  }

  Future<void> _guarded(
    BuildContext context,
    Future<void> Function() action,
  ) async {
    if (controller.session == null) {
      _openProfile(context);
      return;
    }
    try {
      await action();
    } catch (e) {
      if (context.mounted) showSnack(context, e.toString());
    }
  }

  void _openProfile(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => ProfileSheet(controller: controller),
    );
  }

  void _openFilters(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => FilterSheet(controller: controller),
    );
  }

  void _openDraft(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => DraftSheet(controller: controller),
    );
  }

  void _openPost(BuildContext context, Post post) {
    controller.markOpened(post);
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PostDetailScreen(controller: controller, post: post),
      ),
    );
  }

  void _openAuthor(BuildContext context, Author author) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            AuthorDetailScreen(controller: controller, author: author),
      ),
    );
  }

  Future<void> _share(Post post) async {
    await SharePlus.instance.share(
      ShareParams(
        text: '${post.title}\n${BinaryCoffeeApi.siteUrl}/post/${post.name}',
      ),
    );
  }

  Future<void> _playPauseEpisode(PodcastEpisode episode) async {
    if (_podcastPreparing) return;
    final sameEpisode = _currentEpisode?.id == episode.id;
    if (sameEpisode && _podcastPlayer.playing) {
      await _podcastPlayer.pause();
      if (mounted) setState(() {});
      return;
    }
    try {
      setState(() {
        _currentEpisode = episode;
        _podcastPreparing = !sameEpisode;
      });
      if (!sameEpisode) {
        await _podcastPlayer.setUrl(episode.audioUrl);
      }
      if (mounted) {
        setState(() => _podcastPreparing = false);
      }
      unawaited(_podcastPlayer.play());
    } catch (e) {
      if (mounted) showSnack(context, e.toString());
    } finally {
      if (mounted && _podcastPreparing) {
        setState(() => _podcastPreparing = false);
      }
    }
  }

  Future<void> _closePodcastPlayer() async {
    await _podcastPlayer.stop();
    if (mounted) {
      setState(() {
        _currentEpisode = null;
        _podcastPreparing = false;
      });
    }
  }
}
