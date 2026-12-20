import 'package:flutter/foundation.dart';

/// An article being written. It lives on the device and, once uploaded, also
/// in the blog as a disabled article.
class Draft {
  const Draft({
    required this.localId,
    required this.updatedAt,
    this.remoteId,
    this.title = '',
    this.body = '',
    this.tagIds = const [],
    this.bannerId,
    this.bannerUrl,
    this.synced = false,
  });

  factory Draft.fromJson(Map<String, dynamic> json) => Draft(
    localId: json['localId'] as String,
    remoteId: json['remoteId'] as String?,
    title: json['title'] as String? ?? '',
    body: json['body'] as String? ?? '',
    tagIds: (json['tagIds'] as List<dynamic>? ?? const []).cast<String>(),
    bannerId: json['bannerId'] as String?,
    bannerUrl: json['bannerUrl'] as String?,
    synced: json['synced'] as bool? ?? false,
    updatedAt: DateTime.parse(json['updatedAt'] as String),
  );

  final String localId;
  final String? remoteId;
  final String title;
  final String body;
  final List<String> tagIds;
  final String? bannerId;
  final String? bannerUrl;

  /// The blog has exactly this content.
  final bool synced;
  final DateTime updatedAt;

  bool get isEmpty =>
      title.trim().isEmpty && body.trim().isEmpty && bannerId == null;

  bool sameContent(Draft other) =>
      title == other.title &&
      body == other.body &&
      bannerId == other.bannerId &&
      listEquals(tagIds, other.tagIds);

  Draft copyWith({
    String? remoteId,
    String? title,
    String? body,
    List<String>? tagIds,
    (String id, String url)? banner,
    bool removeBanner = false,
    bool? synced,
    DateTime? updatedAt,
  }) => Draft(
    localId: localId,
    remoteId: remoteId ?? this.remoteId,
    title: title ?? this.title,
    body: body ?? this.body,
    tagIds: tagIds ?? this.tagIds,
    bannerId: removeBanner ? null : banner?.$1 ?? bannerId,
    bannerUrl: removeBanner ? null : banner?.$2 ?? bannerUrl,
    synced: synced ?? this.synced,
    updatedAt: updatedAt ?? this.updatedAt,
  );

  Map<String, dynamic> toJson() => {
    'localId': localId,
    'remoteId': remoteId,
    'title': title,
    'body': body,
    'tagIds': tagIds,
    'bannerId': bannerId,
    'bannerUrl': bannerUrl,
    'synced': synced,
    'updatedAt': updatedAt.toIso8601String(),
  };
}
