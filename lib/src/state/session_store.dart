import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/post.dart';
import '../models/user_session.dart';

class SessionStore {
  SessionStore({FlutterSecureStorage? secureStorage})
    : _secure =
          secureStorage ??
          const FlutterSecureStorage(
            // The data protection keychain needs a signed app with a
            // provisioning profile; the login keychain works in every build.
            mOptions: MacOsOptions(usesDataProtectionKeychain: false),
          );

  final FlutterSecureStorage _secure;

  static const _keys = [
    'id',
    'username',
    'email',
    'avatarUrl',
    'confirmed',
    'blocked',
    'roleName',
  ];
  static const _jwtKey = 'session.jwt';
  static const _favoritePostIdsKey = 'blog.favoritePostIds';
  static const _readHistoryPostIdsKey = 'blog.readHistoryPostIds';
  static const _recentSearchesKey = 'blog.recentSearches';
  static const _cachedPostIdsKey = 'blog.cachedPostIds';
  static const _likedPostIdsKey = 'blog.likedPostIds';
  static const _lastSeenLatestPostNameKey = 'blog.lastSeenLatestPostName';
  static const _maxRecentSearches = 8;
  static const _maxCachedPosts = 40;

  Future<UserSession?> load() async {
    final prefs = await SharedPreferences.getInstance();
    final jwt = await _loadJwt(prefs);
    final username = prefs.getString('session.username');
    if (jwt == null || username == null) return null;
    return UserSession.fromPrefs({
      for (final key in _keys)
        if (prefs.getString('session.$key') != null)
          key: prefs.getString('session.$key')!,
      'jwt': jwt,
    });
  }

  Future<void> save(UserSession session) async {
    final prefs = await SharedPreferences.getInstance();
    await _saveJwt(session.jwt);
    for (final entry in session.toPrefs().entries) {
      if (entry.key == 'jwt') continue;
      await prefs.setString('session.${entry.key}', entry.value);
    }
  }

  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    for (final key in _keys) {
      await prefs.remove('session.$key');
    }
    await prefs.remove(_jwtKey);
    try {
      await _secure.delete(key: _jwtKey);
    } catch (error) {
      debugPrint('Could not delete the session token: $error');
    }
  }

  /// Versions up to 1.0.0 kept the token in plain preferences: move it.
  Future<String?> _loadJwt(SharedPreferences prefs) async {
    final legacy = prefs.getString(_jwtKey);
    if (legacy != null) {
      await _saveJwt(legacy);
      await prefs.remove(_jwtKey);
      return legacy;
    }
    try {
      return await _secure.read(key: _jwtKey);
    } catch (error) {
      debugPrint('Could not read the session token: $error');
      return null;
    }
  }

  /// Without a system keyring (some Linux desktops) the session only lasts
  /// until the app closes: the token is never written in the clear.
  Future<void> _saveJwt(String jwt) async {
    try {
      await _secure.write(key: _jwtKey, value: jwt);
    } catch (error) {
      debugPrint('Could not store the session token: $error');
    }
  }

  Future<bool> loadDarkMode() async =>
      (await SharedPreferences.getInstance()).getBool('darkMode') ?? true;

  Future<void> saveDarkMode(bool value) async =>
      (await SharedPreferences.getInstance()).setBool('darkMode', value);

  /// Hour of the daily reminder, or null when it is off.
  Future<int?> loadReminderHour() async =>
      (await SharedPreferences.getInstance()).getInt('reminderHour');

  Future<void> saveReminderHour(int? hour) async {
    final prefs = await SharedPreferences.getInstance();
    hour == null
        ? await prefs.remove('reminderHour')
        : await prefs.setInt('reminderHour', hour);
  }

  /// Request to sign in that waits for its answer. It is stored because
  /// signing in may leave the app, or reload the page on the web.
  Future<void> saveLoginRequest(String? request, DateTime at) async {
    final prefs = await SharedPreferences.getInstance();
    if (request == null) {
      await prefs.remove('loginRequest');
      await prefs.remove('loginRequestedAt');
      return;
    }
    await prefs.setString('loginRequest', request);
    await prefs.setInt('loginRequestedAt', at.millisecondsSinceEpoch);
  }

  Future<(String, DateTime)?> loadLoginRequest() async {
    final prefs = await SharedPreferences.getInstance();
    final request = prefs.getString('loginRequest');
    final at = prefs.getInt('loginRequestedAt');
    if (request == null || at == null) return null;
    return (request, DateTime.fromMillisecondsSinceEpoch(at));
  }

  Future<String> loadLanguageCode() async =>
      (await SharedPreferences.getInstance()).getString('languageCode') ?? 'en';

  Future<void> saveLanguageCode(String value) async =>
      (await SharedPreferences.getInstance()).setString(
        'languageCode',
        value == 'es' ? 'es' : 'en',
      );

  Future<Set<String>> loadFavoritePostIds() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList(_favoritePostIdsKey)?.toSet() ?? <String>{};
  }

  Future<void> saveFavoritePostIds(Set<String> postIds) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_favoritePostIdsKey, _cleanIds(postIds));
  }

  Future<Set<String>> toggleFavoritePostId(String postId) async {
    final postIds = await loadFavoritePostIds();
    if (postIds.contains(postId)) {
      postIds.remove(postId);
    } else if (postId.trim().isNotEmpty) {
      postIds.add(postId.trim());
    }
    await saveFavoritePostIds(postIds);
    return postIds;
  }

  Future<List<String>> loadReadHistoryPostIds() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList(_readHistoryPostIdsKey) ?? const [];
  }

  Future<void> saveReadHistoryPostIds(List<String> postIds) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_readHistoryPostIdsKey, _cleanIds(postIds));
  }

  Future<List<String>> markPostRead(String postId) async {
    final history = await loadReadHistoryPostIds();
    final updated = _moveToFront(history, postId);
    await saveReadHistoryPostIds(updated);
    return updated;
  }

  Future<List<String>> loadRecentSearches() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList(_recentSearchesKey) ?? const [];
  }

  Future<void> saveRecentSearches(List<String> searches) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      _recentSearchesKey,
      _cleanStrings(searches).take(_maxRecentSearches).toList(),
    );
  }

  Future<List<String>> addRecentSearch(String search) async {
    final searches = await loadRecentSearches();
    final updated = _moveToFront(
      searches,
      search,
      caseInsensitive: true,
    ).take(_maxRecentSearches).toList();
    await saveRecentSearches(updated);
    return updated;
  }

  Future<List<Post>> loadCachedPosts() async {
    final prefs = await SharedPreferences.getInstance();
    final postIds = prefs.getStringList(_cachedPostIdsKey) ?? const [];
    final posts = <Post>[];

    for (final postId in postIds) {
      final raw = prefs.getString(_cachedPostKey(postId));
      final post = _decodePost(raw);
      if (post == null) continue;
      posts.add(post);
      // Versions up to 1.0.0 also stored the email of the author.
      if (raw!.contains('"email":')) {
        await prefs.setString(
          _cachedPostKey(postId),
          jsonEncode(post.toJson()),
        );
      }
    }

    return posts;
  }

  Future<Post?> loadCachedPost(String postId) async {
    final prefs = await SharedPreferences.getInstance();
    return _decodePost(prefs.getString(_cachedPostKey(postId)));
  }

  Future<void> cacheOpenedPost(Post post) async {
    final prefs = await SharedPreferences.getInstance();
    final postIds = prefs.getStringList(_cachedPostIdsKey) ?? const [];
    await prefs.setString(_cachedPostKey(post.id), jsonEncode(post.toJson()));
    final favorites =
        prefs.getStringList(_favoritePostIdsKey)?.toSet() ?? const <String>{};
    final kept = <String>[];
    var recent = 0;
    for (final id in _moveToFront(postIds, post.id)) {
      // Saved articles stay on the device until the user removes them.
      if (favorites.contains(id) || recent++ < _maxCachedPosts) {
        kept.add(id);
      } else {
        await prefs.remove(_cachedPostKey(id));
      }
    }
    await prefs.setStringList(_cachedPostIdsKey, kept);
  }

  Future<void> removeCachedPost(String postId) async {
    final prefs = await SharedPreferences.getInstance();
    final postIds = prefs.getStringList(_cachedPostIdsKey) ?? const [];
    await prefs.remove(_cachedPostKey(postId));
    await prefs.setStringList(
      _cachedPostIdsKey,
      postIds.where((id) => id != postId).toList(),
    );
  }

  Future<void> clearCachedPosts() async {
    final prefs = await SharedPreferences.getInstance();
    final postIds = prefs.getStringList(_cachedPostIdsKey) ?? const [];
    for (final postId in postIds) {
      await prefs.remove(_cachedPostKey(postId));
    }
    await prefs.remove(_cachedPostIdsKey);
  }

  Future<Set<String>> loadLikedPostIds() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList(_likedPostIdsKey)?.toSet() ?? <String>{};
  }

  Future<void> saveLikedPostIds(Set<String> postIds) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_likedPostIdsKey, _cleanIds(postIds));
  }

  Future<Set<String>> toggleLikedPostId(String postId) async {
    final postIds = await loadLikedPostIds();
    if (postIds.contains(postId)) {
      postIds.remove(postId);
    } else if (postId.trim().isNotEmpty) {
      postIds.add(postId.trim());
    }
    await saveLikedPostIds(postIds);
    return postIds;
  }

  Future<String?> loadLastSeenLatestPostName() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_lastSeenLatestPostNameKey);
  }

  Future<void> saveLastSeenLatestPostName(String? postName) async {
    final prefs = await SharedPreferences.getInstance();
    final value = postName?.trim();
    if (value == null || value.isEmpty) {
      await prefs.remove(_lastSeenLatestPostNameKey);
      return;
    }
    await prefs.setString(_lastSeenLatestPostNameKey, value);
  }
}

String _cachedPostKey(String postId) => 'blog.cachedPost.$postId';

List<String> _cleanIds(Iterable<String> values) => _cleanStrings(values);

List<String> _cleanStrings(Iterable<String> values) {
  final seen = <String>{};
  final clean = <String>[];

  for (final value in values) {
    final trimmed = value.trim();
    if (trimmed.isEmpty || seen.contains(trimmed)) continue;
    seen.add(trimmed);
    clean.add(trimmed);
  }

  return clean;
}

List<String> _moveToFront(
  Iterable<String> values,
  String value, {
  bool caseInsensitive = false,
}) {
  final trimmed = value.trim();
  if (trimmed.isEmpty) return _cleanStrings(values);
  final normalized = caseInsensitive ? trimmed.toLowerCase() : trimmed;
  return [
    trimmed,
    ...values.where((item) {
      final compare = caseInsensitive ? item.trim().toLowerCase() : item.trim();
      return compare.isNotEmpty && compare != normalized;
    }),
  ];
}

Post? _decodePost(String? value) {
  if (value == null || value.isEmpty) return null;
  try {
    final json = jsonDecode(value);
    if (json is! Map<String, dynamic>) return null;
    return Post.fromJson(json);
  } catch (_) {
    return null;
  }
}
