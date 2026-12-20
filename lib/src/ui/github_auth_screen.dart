import 'dart:async';

import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

import '../state/app_controller.dart';
import 'app_text.dart';
import 'widgets/common.dart';

class GitHubAuthScreen extends StatefulWidget {
  const GitHubAuthScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<GitHubAuthScreen> createState() => _GitHubAuthScreenState();
}

class _GitHubAuthScreenState extends State<GitHubAuthScreen> {
  late final WebViewController _webViewController;
  late final WebViewWidget _webView;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _webViewController = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (_) => setState(() => _loading = true),
          onPageFinished: (_) => setState(() => _loading = false),
          onNavigationRequest: (request) {
            final uri = Uri.parse(request.url);
            if (uri.scheme == 'binarycoffee' && uri.host == 'auth') {
              _finish(uri);
              return NavigationDecision.prevent;
            }
            return NavigationDecision.navigate;
          },
        ),
      );
    _webView = _buildWebView();
    unawaited(_open());
  }

  Future<void> _open() async {
    final callback = await widget.controller.beginLogin();
    if (!mounted) return;
    await _webViewController.loadRequest(
      widget.controller.api.githubAuthorizeUri(callback: callback),
    );
  }

  WebViewWidget _buildWebView() {
    if (WebViewPlatform.instance is! AndroidWebViewPlatform) {
      return WebViewWidget(controller: _webViewController);
    }
    // The text fields of the page need hybrid composition on Android.
    return WebViewWidget.fromPlatformCreationParams(
      params:
          AndroidWebViewWidgetCreationParams.fromPlatformWebViewWidgetCreationParams(
            PlatformWebViewWidgetCreationParams(
              controller: _webViewController.platform,
            ),
            displayWithHybridComposition: true,
          ),
    );
  }

  Future<void> _finish(Uri uri) async {
    try {
      final handled = await widget.controller.handleAuthRedirect(uri);
      if (!mounted) return;
      if (handled) {
        Navigator.of(context).pop();
        Navigator.of(context).maybePop();
        showSnack(context, context.text.githubSignedIn);
      }
    } catch (e) {
      if (mounted) showSnack(context, e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('GitHub'),
        leading: IconButton(
          tooltip: context.text.close,
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.close),
        ),
      ),
      body: Stack(
        children: [_webView, if (_loading) const LinearProgressIndicator()],
      ),
    );
  }
}
