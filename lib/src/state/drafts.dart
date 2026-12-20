import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api/binary_coffee_api.dart';
import '../models/draft.dart';

export '../models/draft.dart';

class DraftsController extends ChangeNotifier {
  DraftsController({required this.api});

  static const _key = 'blog.drafts';

  final BinaryCoffeeApi api;
  final Map<String, Draft> _drafts = {};
  Timer? _pendingSave;
  bool refreshing = false;
  String? error;

  /// Last edited first.
  List<Draft> get all =>
      _drafts.values.toList()
        ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));

  Draft? byLocalId(String id) => _drafts[id];

  Future<void> load() async {
    final raw = (await SharedPreferences.getInstance()).getString(_key);
    if (raw == null) return;
    try {
      for (final item in jsonDecode(raw) as List<dynamic>) {
        final draft = Draft.fromJson(item as Map<String, dynamic>);
        _drafts[draft.localId] = draft;
      }
      notifyListeners();
    } catch (error) {
      debugPrint('Ignoring damaged drafts: $error');
    }
  }

  /// A new draft; it is only kept once something is written.
  Draft create() {
    final now = DateTime.now();
    return Draft(localId: 'l${now.microsecondsSinceEpoch}', updatedAt: now);
  }

  void edit(Draft draft) {
    final current = _drafts[draft.localId];
    if (current == null && draft.isEmpty) return;
    if (current != null && current.sameContent(draft)) return;
    _drafts[draft.localId] = draft.copyWith(
      // An upload may have finished after the editor took its copy.
      remoteId: current?.remoteId,
      synced: false,
      updatedAt: DateTime.now(),
    );
    _changed();
  }

  /// Removes it from the device only: the blog keeps its own copy.
  void discard(String localId) {
    _drafts.remove(localId);
    _changed();
  }

  /// Creates or updates the disabled article in the blog.
  Future<Draft> upload(Draft draft, String jwt) async {
    final remoteId = await api.saveDraft(
      jwt,
      id: draft.remoteId ?? _drafts[draft.localId]?.remoteId,
      title: draft.title.trim(),
      body: draft.body,
      tagIds: draft.tagIds,
      bannerId: draft.bannerId,
    );
    final current = _drafts[draft.localId] ?? draft;
    final saved = current.copyWith(
      remoteId: remoteId,
      synced: current.sameContent(draft),
    );
    _drafts[draft.localId] = saved;
    _changed();
    return saved;
  }

  /// Brings the drafts of the blog. Local changes not uploaded yet win.
  Future<void> refresh(String userId, String jwt) async {
    refreshing = true;
    error = null;
    notifyListeners();
    try {
      final remote = await api.getDrafts(userId, jwt);
      final byRemoteId = {
        for (final draft in _drafts.values)
          if (draft.remoteId != null) draft.remoteId!: draft,
      };
      for (final draft in remote) {
        final local = byRemoteId.remove(draft.remoteId);
        if (local != null && !local.synced) continue;
        if (local != null) _drafts.remove(local.localId);
        _drafts[draft.localId] = draft;
      }
      // Published or deleted from the website meanwhile.
      for (final gone in byRemoteId.values) {
        if (gone.synced) _drafts.remove(gone.localId);
      }
      _changed();
    } on BinaryCoffeeApiException catch (e) {
      error = e.toString();
      rethrow;
    } catch (e) {
      error = e.toString();
    } finally {
      refreshing = false;
      notifyListeners();
    }
  }

  void _changed() {
    notifyListeners();
    _pendingSave?.cancel();
    _pendingSave = Timer(const Duration(milliseconds: 500), flush);
  }

  Future<void> flush() async {
    _pendingSave?.cancel();
    _pendingSave = null;
    await (await SharedPreferences.getInstance()).setString(
      _key,
      jsonEncode([for (final draft in _drafts.values) draft.toJson()]),
    );
  }

  @override
  void dispose() {
    if (_pendingSave != null) unawaited(flush());
    super.dispose();
  }
}
