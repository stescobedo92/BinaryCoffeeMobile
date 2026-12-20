import 'post.dart';

/// A comment together with the article it belongs to.
class RecentComment {
  const RecentComment({
    required this.comment,
    required this.postId,
    required this.postName,
    required this.postTitle,
  });

  final Comment comment;
  final String postId;
  final String postName;
  final String postTitle;

  Author get author => comment.author;
}
