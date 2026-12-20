import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../state/daily_article.dart';

/// Android home screen widget with the article of the day. It receives several
/// weeks at once, so it changes every day without opening the app.
class DailyWidget {
  static const _channel = MethodChannel('binarycoffee/daily_widget');
  static const days = 60;

  static Future<void> update(
    List<DailyPick> plan, {
    required String label,
  }) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _channel.invokeMethod<void>('update', {
        'label': label,
        'picks': jsonEncode([
          for (final pick in plan)
            {
              'day': _day(pick.when),
              'title': pick.post.title,
              'author': pick.post.author.username,
              'name': pick.post.name,
            },
        ]),
      });
    } on MissingPluginException {
      debugPrint('This build has no home screen widget');
    }
  }

  static String _day(DateTime date) =>
      '${date.year}-${'${date.month}'.padLeft(2, '0')}-'
      '${'${date.day}'.padLeft(2, '0')}';
}
