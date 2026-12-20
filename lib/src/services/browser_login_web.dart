/// On the web the page itself is redirected, see `signIn`.
Future<String?> loginWithBrowser({
  required Future<bool> Function(String callback) open,
  required String message,
  Duration timeout = const Duration(minutes: 5),
}) async => null;
