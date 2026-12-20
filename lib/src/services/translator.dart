import 'package:flutter/foundation.dart';
import 'package:google_mlkit_translation/google_mlkit_translation.dart';

import '../api/binary_coffee_api.dart';
import '../content/article_markdown.dart';

/// Translates articles on the device. Nothing is sent to a server; the first
/// time Android and iOS download the model of the language (about 30 MB).
class ArticleTranslator {
  final Map<(String, String), String> _done = {};

  static bool get onDevice =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  Future<String> translate(
    String markdown, {
    required String from,
    required String to,
  }) async {
    final key = (to, markdown);
    final done = _done[key];
    if (done != null) return done;
    final translator = OnDeviceTranslator(
      sourceLanguage: _language(from),
      targetLanguage: _language(to),
    );
    try {
      return _done[key] = await translateMarkdown(
        markdown,
        translator.translateText,
      );
    } finally {
      await translator.close();
    }
  }

  TranslateLanguage _language(String code) =>
      code == 'en' ? TranslateLanguage.english : TranslateLanguage.spanish;

  /// Where ML Kit does not exist the browser translates the public page.
  static Uri webPage(String postName, {required String to}) => Uri.https(
    'translate.google.com',
    '/translate',
    {'sl': 'auto', 'tl': to, 'u': '${BinaryCoffeeApi.siteUrl}/post/$postName'},
  );
}
