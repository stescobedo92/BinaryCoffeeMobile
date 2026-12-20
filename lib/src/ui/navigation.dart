import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api/binary_coffee_api.dart';
import '../content/article_markdown.dart';
import '../models/post.dart';
import '../services/browser_login.dart';
import '../state/app_controller.dart';
import '../state/reading_paths.dart';
import 'app_text.dart';
import 'article_screen.dart';
import 'author_screen.dart';
import 'github_auth_screen.dart';
import 'widgets/common.dart';

Future<void> openArticle(
  BuildContext context,
  AppController controller,
  Post post, {
  ReadingPath? path,
}) {
  controller.markOpened(post);
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) =>
          PostDetailScreen(controller: controller, post: post, path: path),
    ),
  );
}

/// Opens an article known only by its name, or its page when it is not found.
Future<void> openArticleByName(
  BuildContext context,
  AppController controller,
  String name,
) async {
  final post =
      controller.archive.byName(name) ?? await controller.findPostByName(name);
  if (!context.mounted) return;
  if (post != null) {
    await openArticle(context, controller, post);
  } else {
    await openExternal(Uri.parse('${BinaryCoffeeApi.siteUrl}/post/$name'));
  }
}

Future<void> openAuthor(
  BuildContext context,
  AppController controller,
  Author author,
) => Navigator.of(context).push(
  MaterialPageRoute<void>(
    builder: (_) => AuthorDetailScreen(controller: controller, author: author),
  ),
);

Future<void> openExternal(Uri uri) =>
    launchUrl(uri, mode: LaunchMode.externalApplication);

/// Follows a link found in a text. Sections are handled by the article.
Future<void> followLink(
  BuildContext context,
  AppController controller,
  LinkTarget target,
) async {
  switch (target) {
    case ArticleLink(:final name):
      await openArticleByName(context, controller, name);
    case ExternalLink(:final uri):
      await openExternal(uri);
    case SectionLink():
      break;
  }
}

Future<void> sharePost(Post post) async {
  await SharePlus.instance.share(
    ShareParams(
      text: '${post.title}\n${BinaryCoffeeApi.siteUrl}/post/${post.name}',
    ),
  );
}

/// Signs in with GitHub in the way each platform allows.
Future<void> signIn(BuildContext context, AppController controller) async {
  final text = context.text;
  await controller.beginLogin();
  if (kIsWeb) {
    // Comes back to this same page with the token.
    final here = Uri.base.replace(queryParameters: {}, fragment: '');
    await launchUrl(
      controller.api.githubAuthorizeUri(
        callback: here.toString().replaceAll(RegExp(r'[?#]+$'), ''),
      ),
      webOnlyWindowName: '_self',
    );
    return;
  }
  if (defaultTargetPlatform == TargetPlatform.windows ||
      defaultTargetPlatform == TargetPlatform.linux) {
    if (context.mounted) showSnack(context, text.finishInBrowser);
    final token = await loginWithBrowser(
      open: (callback) => launchUrl(
        controller.api.githubAuthorizeUri(callback: callback),
        mode: LaunchMode.externalApplication,
      ),
      message: text.backToApp,
    );
    if (token != null) await controller.loginWithJwt(token);
    if (!context.mounted) return;
    showSnack(context, token == null ? text.signInFailed : text.githubSignedIn);
    return;
  }
  if (!context.mounted) return;
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => GitHubAuthScreen(controller: controller),
    ),
  );
}
