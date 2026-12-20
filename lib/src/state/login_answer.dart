/// Answer of the website to a request to sign in.
///
/// Each request has a random name that travels in the address of the answer.
/// A link prepared by somebody else does not know it, so it cannot sign the
/// user into an account that is not theirs.
class LoginAnswer {
  const LoginAnswer({required this.request, required this.token});

  final String request;
  final String token;

  /// Address that receives the answer to [request]: a link of the app, or
  /// [page] on the web. There it goes after the `#`, which browsers do not
  /// send to any server.
  static String callback(String request, {Uri? page}) => page == null
      ? 'binarycoffee://auth/$request'
      : '${page.origin}${page.path}#/login/$request';

  /// Returns null when [uri] is not an answer.
  static LoginAnswer? parse(Uri uri, {Uri? page}) {
    final Uri answer;
    if (uri.scheme == 'binarycoffee' && uri.host == 'auth') {
      answer = uri;
    } else if (page != null &&
        uri.hasAuthority &&
        uri.origin == page.origin &&
        uri.fragment.startsWith('/login/')) {
      answer = Uri.parse(uri.fragment);
    } else {
      return null;
    }
    final token = answer.queryParameters['token'] ?? '';
    final request = answer.pathSegments.lastOrNull ?? '';
    if (token.isEmpty || request.isEmpty) return null;
    return LoginAnswer(request: request, token: token);
  }
}
