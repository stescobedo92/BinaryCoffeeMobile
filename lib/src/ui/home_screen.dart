import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../content/article_markdown.dart';
import '../state/app_controller.dart';
import 'app_text.dart';
import 'draft_editor_screen.dart';
import 'explore_tab.dart';
import 'library_tab.dart';
import 'navigation.dart';
import 'podcast_tab.dart';
import 'profile_sheet.dart';
import 'widgets/common.dart';
import 'widgets/feed.dart';
import 'widgets/player_bar.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

enum _Tab { home, explore, library, podcasts }

class _HomeScreenState extends State<HomeScreen> {
  final _scrollController = ScrollController();
  final _searchController = TextEditingController();
  StreamSubscription<Uri>? _linkSubscription;
  StreamSubscription<String>? _openSubscription;
  Timer? _debounce;
  _Tab _tab = _Tab.home;

  AppController get controller => widget.controller;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(() {
      if (_tab == _Tab.home &&
          _scrollController.position.pixels >
              _scrollController.position.maxScrollExtent - 320) {
        controller.loadMore();
      }
    });
    // The stream also delivers the link that started the app.
    _linkSubscription = AppLinks().uriLinkStream.listen(
      _handleLink,
      onError: (Object error) => debugPrint('Ignoring link: $error'),
    );
    _openSubscription = controller.openRequests.stream.listen((name) {
      if (mounted) unawaited(openArticleByName(context, controller, name));
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _linkSubscription?.cancel();
    _openSubscription?.cancel();
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([controller, controller.progress]),
    builder: (context, _) => Scaffold(
      appBar: _appBar(context),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: CustomScrollView(
          key: ValueKey(_tab),
          controller: _scrollController,
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: switch (_tab) {
            _Tab.home => _homeSlivers(context),
            _Tab.explore => [ExploreTab(controller: controller)],
            _Tab.library => [LibraryTab(controller: controller)],
            _Tab.podcasts => [PodcastTab(controller: controller)],
          },
        ),
      ),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          PlayerBar(
            controller: controller,
            atBottom: false,
            onOpenPodcast: () => _select(_Tab.podcasts),
          ),
          _navigationBar(context),
        ],
      ),
      floatingActionButton: controller.session == null || _tab != _Tab.home
          ? null
          : FloatingActionButton.extended(
              onPressed: () => openDraftEditor(
                context,
                controller,
                controller.drafts.create(),
              ),
              icon: const Icon(Icons.edit_note_outlined),
              label: Text(context.text.draft),
            ),
    ),
  );

  Widget _navigationBar(BuildContext context) {
    final text = context.text;
    final unseen = controller.conversations.unseen.length;
    return NavigationBar(
      selectedIndex: _tab.index,
      onDestinationSelected: (index) => _select(_Tab.values[index]),
      destinations: [
        NavigationDestination(
          icon: const Icon(Icons.dynamic_feed_outlined),
          selectedIcon: const Icon(Icons.dynamic_feed),
          label: text.home,
        ),
        NavigationDestination(
          icon: Badge(
            isLabelVisible: unseen > 0,
            label: Text('$unseen'),
            child: const Icon(Icons.explore_outlined),
          ),
          selectedIcon: const Icon(Icons.explore),
          label: text.explore,
        ),
        NavigationDestination(
          icon: const Icon(Icons.bookmarks_outlined),
          selectedIcon: const Icon(Icons.bookmarks),
          label: text.library,
        ),
        NavigationDestination(
          icon: const Icon(Icons.podcasts_outlined),
          selectedIcon: const Icon(Icons.podcasts),
          label: text.podcasts,
        ),
      ],
    );
  }

  AppBar _appBar(BuildContext context) {
    final text = context.text;
    return AppBar(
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
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
          ),
        ),
        IconButton(
          tooltip: text.profile,
          onPressed: () => openProfile(context, controller),
          icon: controller.session == null
              ? const Icon(Icons.person_outline)
              : UserAvatar(url: controller.session!.avatarUrl, radius: 13),
        ),
      ],
    );
  }

  List<Widget> _homeSlivers(BuildContext context) {
    final text = context.text;
    final searching = controller.search.trim().isNotEmpty;
    final filtered =
        searching ||
        controller.selectedTag.isNotEmpty ||
        controller.selectedTags.isNotEmpty ||
        controller.authorName != null;
    final wide = MediaQuery.sizeOf(context).width >= 840;
    Widget notice(Widget child) => SliverToBoxAdapter(
      child: Constrained(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
          child: child,
        ),
      ),
    );
    return [
      SliverToBoxAdapter(
        child: FeedHeader(
          controller: controller,
          searchController: _searchController,
          onSearch: _onSearchChanged,
          onFilters: () => _openFilters(context),
        ),
      ),
      if (controller.offline)
        notice(
          Row(
            children: [
              const Icon(Icons.cloud_off_outlined, size: 18),
              const SizedBox(width: 8),
              Expanded(child: Text(text.showingOffline)),
              TextButton(
                onPressed: controller.refresh,
                child: Text(text.retry),
              ),
            ],
          ),
        ),
      if (controller.newPostName != null)
        notice(
          FilledButton.tonalIcon(
            onPressed: controller.refresh,
            icon: const Icon(Icons.fiber_new_outlined),
            label: Text(text.newArticles),
          ),
        ),
      if (controller.authorName != null)
        notice(
          MaterialBanner(
            content: Text(text.authorPosts(controller.authorName!)),
            leading: const Icon(Icons.person_search_outlined),
            actions: [
              TextButton(
                onPressed: controller.clearAuthorFilter,
                child: Text(text.clear),
              ),
            ],
          ),
        ),
      if (!filtered) SliverToBoxAdapter(child: _rails(context)),
      if (controller.loading && controller.posts.isEmpty)
        const SliverFillRemaining(
          hasScrollBody: false,
          child: Center(child: CircularProgressIndicator()),
        )
      else if (controller.error != null && controller.posts.isEmpty)
        SliverFillRemaining(
          hasScrollBody: false,
          child: ErrorState(
            message: controller.error!,
            onRetry: controller.refresh,
          ),
        )
      else if (searching && controller.posts.isEmpty)
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(child: Text(text.noResults(controller.search.trim()))),
        )
      else
        SliverPadding(
          padding: EdgeInsets.fromLTRB(wide ? 24 : 12, 12, wide ? 24 : 12, 12),
          sliver: SliverList.builder(
            itemCount: controller.posts.length + 1,
            itemBuilder: (context, index) => index == controller.posts.length
                ? LoadMore(controller: controller)
                : Constrained(
                    child: PostCard(
                      controller: controller,
                      post: controller.posts[index],
                      index: index + 1,
                    ),
                  ),
          ),
        ),
    ];
  }

  Widget _rails(BuildContext context) {
    final text = context.text;
    final progress = controller.progress;
    return Constrained(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
        child: Column(
          children: [
            HighlightRail(
              title: text.continueReading,
              posts: controller.continueReading,
              caption: (post) => '${(progress.of(post.id) * 100).round()}%',
              progress: (post) => progress.of(post.id),
              onOpen: (post) => openArticle(context, controller, post),
            ),
            for (final (title, posts) in [
              (text.mostViewed, controller.topViewedPosts),
              (text.mostCommented, controller.topCommentedPosts),
              (text.mostLiked, controller.topLikedPosts),
            ])
              HighlightRail(
                title: title,
                posts: posts,
                onOpen: (post) => openArticle(context, controller, post),
              ),
          ],
        ),
      ),
    );
  }

  void _select(_Tab tab) {
    if (tab == _tab) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          0,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
      return;
    }
    setState(() => _tab = tab);
    if (tab == _Tab.podcasts) unawaited(controller.loadPodcasts());
  }

  Future<void> _refresh() => switch (_tab) {
    _Tab.home => controller.refresh(),
    _Tab.explore => Future.wait([
      controller.archive.sync(),
      controller.refreshConversations(),
    ]),
    _Tab.library => controller.archive.sync(),
    _Tab.podcasts => controller.refreshPodcasts(),
  };

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(
      const Duration(milliseconds: 420),
      () => controller.setSearch(value),
    );
  }

  Future<void> _handleLink(Uri uri) async {
    if (await _finishLogin(uri) || !mounted) return;
    final segments = uri.pathSegments;
    final target = uri.scheme == 'binarycoffee'
        ? uri.host == 'post' && segments.isNotEmpty
              ? ArticleLink(segments.first)
              : null
        : resolveLink(uri.toString());
    if (target is ArticleLink) {
      await openArticleByName(context, controller, target.name);
    }
  }

  Future<bool> _finishLogin(Uri uri) async {
    try {
      if (!await controller.handleAuthRedirect(uri)) return false;
    } catch (error) {
      if (mounted) showSnack(context, error.toString());
      return true;
    } finally {
      if (kIsWeb && uri.fragment.contains('token=')) {
        // The token must not stay in the address nor in the history.
        await SystemNavigator.routeInformationUpdated(
          uri: Uri(path: Uri.base.path),
          replace: true,
        );
      }
    }
    if (mounted) showSnack(context, context.text.githubSignedIn);
    return true;
  }

  void _openFilters(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => FilterSheet(controller: controller),
    );
  }
}
