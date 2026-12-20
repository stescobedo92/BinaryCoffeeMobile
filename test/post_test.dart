import 'package:binary_coffee_mobile/src/models/post.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_backend.dart';

void main() {
  test('reading time comes in seconds and is shown in minutes', () {
    Post withSeconds(int seconds) =>
        Post.fromJson(postJson(1, readingTime: seconds));

    expect(withSeconds(312).readingMinutes, 5);
    expect(withSeconds(28).readingMinutes, 1);
    expect(withSeconds(0).readingMinutes, 1);
  });

  test('an article kept on the device does not store the author email', () {
    final stored = Post.fromJson(postJson(1, username: 'ana')).toJson();

    expect(stored.toString(), contains('ana'));
    expect(stored.toString(), isNot(contains('ana@example.com')));
  });
}
