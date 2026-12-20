import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api/binary_coffee_api.dart';
import '../models/recent_comment.dart';

/// Latest comments of the blog, and which ones answer the user: the server
/// has no notifications, so the app compares with what was already seen.
class Conversations extends ChangeNotifier {
  Conversations({required this.api});

  static const _followedKey = 'blog.followedPosts';
  static const _seenKey = 'blog.commentsSeenAt';

  final BinaryCoffeeApi api;
  List<RecentComment> recent = const [];
  final Set<String> _followed = {};
  DateTime? _seenAt;
  String? _userId;
  String? error;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    _followed.addAll(prefs.getStringList(_followedKey) ?? const []);
    _seenAt = DateTime.tryParse(prefs.getString(_seenKey) ?? '');
  }

  bool isFollowed(String postId) => _followed.contains(postId);

  /// Articles the user commented are followed automatically.
  Future<void> follow(String postId) async {
    if (!_followed.add(postId)) return;
    notifyListeners();
    await (await SharedPreferences.getInstance()).setStringList(
      _followedKey,
      _followed.toList(),
    );
  }

  /// Comments by other people, in followed articles, not seen yet.
  List<RecentComment> get unseen {
    final seen = _seenAt;
    return [
      for (final item in recent)
        if (_followed.contains(item.postId) &&
            item.author.id != _userId &&
            (seen == null || item.comment.createdAt.isAfter(seen)))
          item,
    ];
  }

  Future<void> refresh({
    String? userId,
    Iterable<String> ownPostIds = const [],
  }) async {
    _userId = userId;
    _followed.addAll(ownPostIds);
    try {
      recent = await api.getRecentComments();
      error = null;
    } catch (e) {
      error = e.toString();
    }
    notifyListeners();
  }

  Future<void> markSeen() async {
    if (recent.isEmpty) return;
    _seenAt = recent
        .map((item) => item.comment.createdAt)
        .reduce((a, b) => a.isAfter(b) ? a : b);
    notifyListeners();
    await (await SharedPreferences.getInstance()).setString(
      _seenKey,
      _seenAt!.toIso8601String(),
    );
  }
}
