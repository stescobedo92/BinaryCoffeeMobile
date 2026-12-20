import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

/// Signs in with the browser of the system, for desktops without WebView.
///
/// Follows RFC 8252: the browser gives the token to a server that only listens
/// on this computer, only while signing in, and on an address nobody can guess.
/// Returns null when it is cancelled or takes longer than [timeout].
Future<String?> loginWithBrowser({
  required Future<bool> Function(String callback) open,
  required String message,
  Duration timeout = const Duration(minutes: 5),
}) async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  final random = Random.secure();
  final secret = [
    for (var i = 0; i < 16; i++)
      random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ].join();
  final token = Completer<String?>();

  server.listen((request) async {
    final response = request.response;
    final received = request.uri.queryParameters['token'];
    final valid =
        request.method == 'GET' &&
        request.uri.path == '/$secret' &&
        received != null &&
        received.isNotEmpty;
    response
      ..statusCode = valid ? HttpStatus.ok : HttpStatus.notFound
      ..headers.contentType = ContentType.html
      ..headers.set('Cache-Control', 'no-store')
      ..headers.set('Referrer-Policy', 'no-referrer');
    if (valid) response.write(_page(message));
    await response.close();
    if (valid && !token.isCompleted) token.complete(received);
  });

  final timer = Timer(timeout, () {
    if (!token.isCompleted) token.complete(null);
  });
  try {
    final opened = await open('http://127.0.0.1:${server.port}/$secret');
    return opened ? await token.future : null;
  } finally {
    timer.cancel();
    await server.close();
  }
}

/// Also takes the token out of the address bar and of the history.
String _page(String message) =>
    '''
<!doctype html><html><head><meta charset="utf-8"><title>Binary Coffee</title>
<style>body{background:#111b21;color:#e6f2ec;font:18px monospace;display:grid;
place-items:center;height:100vh;margin:0}b{color:#42d99a}</style></head>
<body><p><b>Binary Coffee</b><br><br>${const HtmlEscape().convert(message)}</p>
<script>history.replaceState(null, '', '/')</script></body></html>''';
