import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// How far the user got in every article, kept on the device.
class ReadingProgress extends ChangeNotifier {
  ReadingProgress({DateTime Function()? clock}) : _now = clock ?? DateTime.now;

  static const _key = 'blog.readingProgress';

  /// Less than this is only a look at the article.
  static const started = .03;

  /// The last lines are usually a farewell: this counts as read.
  static const finished = .95;

  final DateTime Function() _now;
  final Map<String, ({double value, int at})> _entries = {};
  Timer? _pendingSave;

  Future<void> load() async {
    final raw = (await SharedPreferences.getInstance()).getString(_key);
    if (raw == null) return;
    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      _entries
        ..clear()
        ..addAll({
          for (final MapEntry(:key, :value) in json.entries)
            key: (
              value: (value['p'] as num).toDouble(),
              at: (value['t'] as num).toInt(),
            ),
        });
      notifyListeners();
    } catch (error) {
      debugPrint('Ignoring damaged reading progress: $error');
    }
  }

  /// From 0 (not started) to 1 (read).
  double of(String postId) => _entries[postId]?.value ?? 0;

  bool isRead(String postId) => of(postId) >= finished;

  /// Started and not finished, last one first.
  List<String> get inProgress {
    final ids = [
      for (final MapEntry(:key, :value) in _entries.entries)
        if (value.value >= started && value.value < finished) key,
    ];
    return ids..sort((a, b) => _entries[b]!.at.compareTo(_entries[a]!.at));
  }

  /// Saves the position while reading; a read article stays read.
  void update(String postId, double value) {
    if (isRead(postId)) return;
    final next = value >= finished ? 1.0 : value.clamp(0.0, 1.0);
    if ((next - of(postId)).abs() < .001) return;
    _set(postId, next);
  }

  void setRead(String postId, bool read) {
    if (read) {
      _set(postId, 1);
    } else {
      _entries.remove(postId);
      _changed();
    }
  }

  void _set(String postId, double value) {
    _entries[postId] = (value: value, at: _now().millisecondsSinceEpoch);
    _changed();
  }

  void _changed() {
    notifyListeners();
    _pendingSave?.cancel();
    _pendingSave = Timer(const Duration(milliseconds: 600), flush);
  }

  Future<void> flush() async {
    _pendingSave?.cancel();
    _pendingSave = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _key,
      jsonEncode({
        for (final MapEntry(:key, :value) in _entries.entries)
          key: {'p': value.value, 't': value.at},
      }),
    );
  }

  @override
  void dispose() {
    if (_pendingSave != null) unawaited(flush());
    super.dispose();
  }
}
