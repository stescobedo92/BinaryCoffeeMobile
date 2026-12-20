import 'package:binary_coffee_mobile/src/state/reading_progress.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('remembers where the reader stopped', () async {
    final progress = ReadingProgress();
    progress.update('1', .4);
    await progress.flush();

    final restarted = ReadingProgress();
    await restarted.load();

    expect(restarted.of('1'), .4);
    expect(restarted.isRead('1'), isFalse);
    expect(restarted.inProgress, ['1']);
  });

  test('an article is read near the end and stays read', () async {
    final progress = ReadingProgress();
    progress.update('1', .97);
    progress.update('1', .1);

    expect(progress.isRead('1'), isTrue);
    expect(progress.inProgress, isEmpty);
  });

  test('only opening an article does not start it', () {
    final progress = ReadingProgress()..update('1', .01);
    expect(progress.inProgress, isEmpty);
  });

  test('the last article read goes first', () {
    var now = DateTime(2026);
    final progress = ReadingProgress(clock: () => now);
    progress.update('1', .5);
    now = now.add(const Duration(minutes: 1));
    progress.update('2', .5);
    expect(progress.inProgress, ['2', '1']);
  });

  test('can be marked as read and unread by hand', () {
    final progress = ReadingProgress();
    progress.setRead('1', true);
    expect(progress.isRead('1'), isTrue);
    progress.setRead('1', false);
    expect(progress.isRead('1'), isFalse);
    expect(progress.of('1'), 0);
  });
}
