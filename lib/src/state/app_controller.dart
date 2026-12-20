import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../api/binary_coffee_api.dart';
import '../models/podcast_episode.dart';
import '../models/post.dart';
import '../models/user_session.dart';
import '../services/daily_widget.dart';
import '../services/reminders.dart';
import '../services/speech_engine.dart';
import '../services/translator.dart';
import '../ui/app_text.dart';
import 'archive.dart';
import 'conversations.dart';
import 'daily_article.dart';
import 'drafts.dart';
import 'login_answer.dart';
import 'notes.dart';
import 'podcast_controller.dart';
import 'reading_paths.dart';
import 'reading_progress.dart';
import 'session_store.dart';
import 'speech.dart';

class AppController extends ChangeNotifier {
  AppController({
    BinaryCoffeeApi? api,
    SessionStore? store,
    ArchiveStorage? archiveStorage,
  }) : api = api ?? BinaryCoffeeApi(),
       store = store ?? SessionStore() {
    archive = ArticleArchive(api: this.api, storage: archiveStorage)
      ..addListener(notifyListeners);
    conversations = Conversations(api: this.api)..addListener(notifyListeners);
    drafts = DraftsController(api: this.api);
    // Only one voice at a time.
    speech.onStart = podcast.pause;
    podcast.onStart = speech.pause;
  }

  final BinaryCoffeeApi api;
  final SessionStore store;
  late final ArticleArchive archive;
  late final Conversations conversations;
  late final DraftsController drafts;
  final ReadingProgress progress = ReadingProgress();
  final NotesController notes = NotesController();
  final PodcastController podcast = PodcastController();
  final ArticleSpeech speech = ArticleSpeech(engine: createSpeechEngine());
  final ArticleTranslator translator = ArticleTranslator();
  final ReminderService _reminders = ReminderService();
  final _random = Random();

  List<ReadingPath> paths = const [];

  /// Names of articles to open, from notifications. Kept until the UI is
  /// ready to show them.
  final StreamController<String> openRequests = StreamController();

  final int pageSize = 10;
  final List<Post> posts = [];
  final List<Tag> tags = [];
  final List<Post> topViewedPosts = [];
  final List<Post> topCommentedPosts = [];
  final List<Post> topLikedPosts = [];
  final List<PodcastEpisode> podcastEpisodes = [];
  final List<Post> cachedPosts = [];
  final List<String> recentSearches = [];
  final List<String> readHistoryPostIds = [];
  final Set<String> favoritePostIds = {};
  final Set<String> likedPostIds = {};
  UserSession? session;
  bool initialized = false;
  bool loading = false;
  bool loadingMore = false;
  bool loadingPodcasts = false;
  bool hasMore = true;
  bool darkMode = true;

  /// Hour of the daily reminder, or null when it is off.
  int? reminderHour;
  String languageCode = 'en';
  String search = '';
  String selectedTag = '';
  final Set<String> selectedTags = {};
  String? authorId;
  String? authorName;
  String? error;
  String? podcastError;
  String? newPostName;

  /// Why each article of the current search matches.
  final Map<String, String> snippets = {};

  /// The feed comes from the copy on the device.
  bool offline = false;
  int _feedRequest = 0;

  bool get _unfiltered =>
      search.trim().isEmpty &&
      selectedTag.isEmpty &&
      selectedTags.isEmpty &&
      authorId == null;

  Future<void> init() async {
    darkMode = await store.loadDarkMode();
    reminderHour = await store.loadReminderHour();
    languageCode = await store.loadLanguageCode();
    favoritePostIds
      ..clear()
      ..addAll(await store.loadFavoritePostIds());
    likedPostIds
      ..clear()
      ..addAll(await store.loadLikedPostIds());
    readHistoryPostIds
      ..clear()
      ..addAll(await store.loadReadHistoryPostIds());
    recentSearches
      ..clear()
      ..addAll(await store.loadRecentSearches());
    cachedPosts
      ..clear()
      ..addAll(await store.loadCachedPosts());
    await Future.wait([
      progress.load(),
      archive.load(),
      notes.load(),
      drafts.load(),
      conversations.load(),
      podcast.positions.load(),
      loadReadingPaths().then((loaded) => paths = loaded),
    ]);
    initialized = true;
    notifyListeners();
    unawaited(_startReminders());
    unawaited(_restoreSession());
    await Future.wait([loadTags(), refresh(), loadHighlights()]);
    if (!offline) {
      await archive.syncIfNeeded(latestPostId: posts.firstOrNull?.id);
      await refreshConversations();
    }
    await _updateDailyPicks();
  }

  /// The keyring of the system may ask the user to unlock it: reading does
  /// not have to wait for that.
  Future<void> _restoreSession() async {
    final stored = await store.load();
    if (stored == null || session != null) return;
    session = stored;
    notifyListeners();
    await syncLikes();
    await refreshConversations();
  }

  Future<void> loadPodcasts() async {
    if (podcastEpisodes.isNotEmpty || loadingPodcasts) return;
    loadingPodcasts = true;
    podcastError = null;
    notifyListeners();
    try {
      podcastEpisodes
        ..clear()
        ..addAll(await api.getEspacioBinarioEpisodes());
    } catch (e) {
      podcastError = e.toString();
    } finally {
      loadingPodcasts = false;
      notifyListeners();
    }
  }

  Future<void> refreshPodcasts() async {
    podcastEpisodes.clear();
    await loadPodcasts();
  }

  Future<void> loadTags() async {
    try {
      tags
        ..clear()
        ..addAll(await api.getTags());
      notifyListeners();
    } catch (_) {
      final names = {
        for (final post in archive.posts)
          for (final tag in post.tags) tag.name: tag,
      };
      if (tags.isEmpty) tags.addAll(names.values);
      notifyListeners();
    }
  }

  Future<void> refresh() async {
    posts.clear();
    snippets.clear();
    hasMore = true;
    error = null;
    await _load(start: 0);
    // A filtered feed does not start with the latest article.
    if (_unfiltered) await _detectNewPost();
  }

  Future<void> loadHighlights() async {
    try {
      final results = await Future.wait([
        api.getTopPosts(metric: 'views'),
        api.getTopPosts(metric: 'comments'),
        api.getTopPosts(metric: 'likes'),
      ]);
      topViewedPosts
        ..clear()
        ..addAll(results[0]);
      topCommentedPosts
        ..clear()
        ..addAll(results[1]);
      topLikedPosts
        ..clear()
        ..addAll(results[2]);
    } catch (_) {
      _fillFromArchive(topViewedPosts, (post) => post.views);
      _fillFromArchive(topCommentedPosts, (post) => post.comments);
      _fillFromArchive(topLikedPosts, (post) => post.likes);
    }
    notifyListeners();
  }

  void _fillFromArchive(List<Post> rail, int Function(Post) metric) {
    if (rail.isNotEmpty) return;
    final ranked = [...archive.posts]
      ..sort((a, b) => metric(b).compareTo(metric(a)));
    rail.addAll(ranked.take(6));
  }

  Set<String> get _tagFilter => {
    ...selectedTags,
    if (selectedTag.isNotEmpty) selectedTag,
  };

  Future<void> loadMore() async {
    if (!hasMore || loading || loadingMore) return;
    await _load(start: posts.length, more: true);
  }

  Future<void> _load({required int start, bool more = false}) async {
    final request = ++_feedRequest;
    if (search.trim().isNotEmpty && archive.isNotEmpty) {
      _showSearchResults();
      return;
    }
    loading = !more;
    loadingMore = more;
    notifyListeners();
    try {
      final next = await api.getPosts(
        limit: pageSize,
        start: start,
        search: search,
        tag: selectedTag,
        tags: selectedTags.toList(),
        authorId: authorId ?? '',
      );
      if (request != _feedRequest) return;
      posts.addAll(next);
      hasMore = next.length >= pageSize;
      error = null;
      offline = false;
    } catch (e) {
      if (request == _feedRequest && !_showArchive(start)) {
        error = e.toString();
      }
    } finally {
      if (request == _feedRequest) {
        loading = false;
        loadingMore = false;
        notifyListeners();
      }
    }
  }

  void _showSearchResults() {
    final hits = archive.search(search, tags: _tagFilter, authorId: authorId);
    posts
      ..clear()
      ..addAll([for (final hit in hits) hit.post]);
    snippets
      ..clear()
      ..addAll({
        for (final hit in hits)
          if (hit.snippet.isNotEmpty) hit.post.id: hit.snippet,
      });
    hasMore = false;
    loading = false;
    loadingMore = false;
    error = null;
    notifyListeners();
  }

  /// Without connection the feed goes on with the copy on the device.
  bool _showArchive(int start) {
    if (archive.isEmpty) return false;
    final page = archive
        .filter(tags: _tagFilter, authorId: authorId)
        .skip(start)
        .take(pageSize)
        .toList();
    posts.addAll(page);
    hasMore = page.length >= pageSize;
    error = null;
    offline = true;
    return true;
  }

  Future<void> setSearch(String value) async {
    search = value;
    if (value.trim().isNotEmpty) {
      recentSearches
        ..clear()
        ..addAll(await store.addRecentSearch(value.trim()));
    }
    await refresh();
  }

  void toggleTag(String tag) {
    selectedTag = selectedTag == tag ? '' : tag;
    selectedTags
      ..clear()
      ..addAll(selectedTag.isEmpty ? const [] : [selectedTag]);
    authorId = null;
    authorName = null;
    refresh();
  }

  void toggleAdvancedTag(String tag) {
    selectedTag = '';
    if (selectedTags.contains(tag)) {
      selectedTags.remove(tag);
    } else {
      selectedTags.add(tag);
    }
    authorId = null;
    authorName = null;
    refresh();
  }

  void clearTags() {
    selectedTag = '';
    selectedTags.clear();
    refresh();
  }

  void filterByAuthor(Author author) {
    authorId = author.id;
    authorName = author.username;
    search = '';
    selectedTag = '';
    selectedTags.clear();
    refresh();
  }

  void clearAuthorFilter() {
    authorId = null;
    authorName = null;
    refresh();
  }

  Future<void> setDarkMode(bool value) async {
    darkMode = value;
    notifyListeners();
    await store.saveDarkMode(value);
  }

  Future<void> _startReminders() async {
    try {
      await _reminders.start(openRequests.add);
    } catch (error) {
      debugPrint('Reminders are not available: $error');
    }
  }

  /// Returns false when the system does not allow notifications.
  Future<bool> setReminderHour(int? hour) async {
    if (hour != null && !await _reminders.requestPermission()) return false;
    reminderHour = hour;
    notifyListeners();
    await store.saveReminderHour(hour);
    await _updateDailyPicks();
    return true;
  }

  /// Prepares the next reminders and the home screen widget.
  Future<void> _updateDailyPicks() async {
    final text = AppText(languageCode);
    final hour = reminderHour;
    final now = DateTime.now();
    try {
      if (hour == null) {
        await _reminders.cancel();
      } else {
        await _reminders.schedule(
          dailyPlan(
            archive.posts,
            from: now,
            hour: hour,
            days: ReminderService.days,
          ),
          title: text.articleOfTheDay,
          channel: text.dailyReminder,
        );
      }
      if (archive.isNotEmpty) {
        await DailyWidget.update(
          dailyPlan(
            archive.posts,
            from: DateTime(now.year, now.month, now.day - 1, 1),
            hour: 0,
            days: DailyWidget.days,
          ),
          label: text.articleOfTheDay,
        );
      }
    } catch (error) {
      debugPrint('Could not prepare the daily articles: $error');
    }
  }

  Post? get todaysArticle => articleOfTheDay(archive.posts, DateTime.now());

  List<Post> get weekAnniversaries =>
      anniversaries(archive.posts, DateTime.now());

  /// An article the user has not read, while there are any.
  Post? randomArticle() {
    final unread = [
      for (final post in archive.posts)
        if (!progress.isRead(post.id)) post,
    ];
    final options = unread.isEmpty ? archive.posts : unread;
    return options.isEmpty ? null : options[_random.nextInt(options.length)];
  }

  Future<void> setLanguageCode(String value) async {
    languageCode = value == 'es' ? 'es' : 'en';
    notifyListeners();
    await store.saveLanguageCode(languageCode);
    await _updateDailyPicks();
  }

  static const _loginTimeout = Duration(minutes: 10);

  /// Starts to sign in. Returns the address that must receive the token; only
  /// that one is accepted, once and for a while.
  Future<String> beginLogin() async {
    final random = Random.secure();
    final request = [
      for (var i = 0; i < 16; i++)
        random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ].join();
    await store.saveLoginRequest(request, DateTime.now());
    return LoginAnswer.callback(request, page: kIsWeb ? Uri.base : null);
  }

  Future<void> loginWithJwt(String jwt) async {
    session = await api.getMe(jwt);
    notifyListeners();
    await store.save(session!);
    await syncLikes();
  }

  /// Brings the likes given from the website or another device.
  Future<void> syncLikes() async {
    final user = session;
    if (user == null) return;
    try {
      final ids = await _authorized(
        () => api.getLikedPostIds(user.id, user.jwt),
      );
      likedPostIds
        ..clear()
        ..addAll(ids);
      await store.saveLikedPostIds(likedPostIds);
      notifyListeners();
    } catch (error) {
      debugPrint('Could not sync likes: $error');
    }
  }

  /// Runs an action that needs the session and signs out when it expired.
  Future<T> _authorized<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on BinaryCoffeeApiException catch (error) {
      if (error.unauthorized) await logout();
      rethrow;
    }
  }

  /// Returns false when [uri] does not answer the pending request.
  Future<bool> handleAuthRedirect(Uri uri) async {
    final answer = LoginAnswer.parse(uri, page: kIsWeb ? Uri.base : null);
    if (answer == null) return false;
    final pending = await store.loadLoginRequest();
    if (pending == null || pending.$1 != answer.request) return false;
    await store.saveLoginRequest(null, DateTime.now());
    if (DateTime.now().difference(pending.$2) > _loginTimeout) return false;
    await loginWithJwt(answer.token);
    return true;
  }

  Future<void> logout() async {
    session = null;
    await store.clear();
    notifyListeners();
  }

  Future<void> like(Post post) async {
    final user = session;
    if (user == null) return;
    final liked = likedPostIds.contains(post.id);
    if (liked) {
      await _authorized(() => api.unlikePost(post.id, user.jwt));
      likedPostIds.remove(post.id);
    } else {
      await _authorized(() => api.likePost(post.id, user.id, user.jwt));
      likedPostIds.add(post.id);
    }
    _updatePost(
      post.id,
      (current) => current.copyWith(likes: current.likes + (liked ? -1 : 1)),
    );
    notifyListeners();
    await store.saveLikedPostIds(likedPostIds);
  }

  void _updatePost(String id, Post Function(Post) update) {
    for (final list in [
      posts,
      cachedPosts,
      topViewedPosts,
      topCommentedPosts,
      topLikedPosts,
    ]) {
      for (var i = 0; i < list.length; i++) {
        if (list[i].id == id) list[i] = update(list[i]);
      }
    }
  }

  Future<void> toggleFavorite(Post post) async {
    await store.cacheOpenedPost(post);
    favoritePostIds
      ..clear()
      ..addAll(await store.toggleFavoritePostId(post.id));
    cachedPosts
      ..clear()
      ..addAll(await store.loadCachedPosts());
    notifyListeners();
  }

  Future<void> markOpened(Post post) async {
    readHistoryPostIds
      ..clear()
      ..addAll(await store.markPostRead(post.id));
    await store.cacheOpenedPost(post);
    cachedPosts
      ..clear()
      ..addAll(await store.loadCachedPosts());
    notifyListeners();
  }

  Future<Post?> getPostDetail(Post post) async {
    final cached = await store.loadCachedPost(post.id);
    try {
      final detail = await api.getPostByName(post.name);
      if (detail != null) {
        await store.cacheOpenedPost(detail);
        cachedPosts
          ..clear()
          ..addAll(await store.loadCachedPosts());
        notifyListeners();
      }
      return detail ?? cached ?? post;
    } catch (_) {
      return cached ?? archive.byId(post.id) ?? post;
    }
  }

  /// The copy on the device comes first: it has the body and the comments.
  Post? postById(String id) =>
      cachedPosts.where((post) => post.id == id).firstOrNull ??
      posts.where((post) => post.id == id).firstOrNull ??
      archive.byId(id);

  /// Every article of an author, also without connection.
  Future<List<Post>> authorPosts(String authorId) async {
    try {
      return await api.getAuthorPosts(authorId);
    } catch (_) {
      final local = archive.filter(authorId: authorId).toList();
      if (local.isEmpty) rethrow;
      return local;
    }
  }

  /// Started and not finished, last one first.
  List<Post> get continueReading => [
    for (final id in progress.inProgress) ?postById(id),
  ];

  /// Article behind a link, also without connection.
  Future<Post?> findPostByName(String name) async {
    try {
      return await api.getPostByName(name) ?? archive.byName(name);
    } catch (_) {
      return archive.byName(name);
    }
  }

  /// Last saved first.
  List<Post> get favoritePosts => [
    for (final id in favoritePostIds.toList().reversed) ?postById(id),
  ];

  List<Post> get readHistoryPosts => [
    for (final id in readHistoryPostIds) ?postById(id),
  ];

  Future<void> _detectNewPost() async {
    if (posts.isEmpty) return;
    final latest = posts.first.name;
    final lastSeen = await store.loadLastSeenLatestPostName();
    if (lastSeen != null && lastSeen != latest) {
      newPostName = latest;
    } else {
      newPostName = null;
    }
    await store.saveLastSeenLatestPostName(latest);
    notifyListeners();
  }

  Future<void> comment(Post post, String body) async {
    final jwt = session?.jwt;
    if (jwt == null) return;
    await _authorized(() => api.createComment(post.id, body, jwt));
    await conversations.follow(post.id);
    _updatePost(
      post.id,
      (current) => current.copyWith(comments: current.comments + 1),
    );
    notifyListeners();
  }

  Future<void> refreshConversations() {
    final userId = session?.id;
    return conversations.refresh(
      userId: userId,
      ownPostIds: [
        if (userId != null)
          for (final post in archive.filter(authorId: userId)) post.id,
      ],
    );
  }

  Future<void> refreshDrafts() async {
    final user = session;
    if (user == null) return;
    await _authorized(() => drafts.refresh(user.id, user.jwt));
  }

  Future<Draft> uploadDraft(Draft draft) =>
      _authorized(() => drafts.upload(draft, session!.jwt));

  Future<({String id, String url})> uploadImage(Uint8List bytes, String name) =>
      _authorized(() => api.uploadImage(bytes, name, session!.jwt));

  Future<void> subscribe() async {
    final user = session;
    if (user?.jwt == null || user?.email == null) return;
    await _authorized(() => api.subscribe(user!.email!, user.jwt));
  }

  @override
  void dispose() {
    unawaited(openRequests.close());
    speech.dispose();
    podcast.dispose();
    notes.dispose();
    drafts.dispose();
    conversations.dispose();
    progress.dispose();
    archive.dispose();
    super.dispose();
  }
}
