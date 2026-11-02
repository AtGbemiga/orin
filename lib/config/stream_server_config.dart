/// Base URL for the Flask app (ytmusic search, playlists, stream proxy).
class StreamServerConfig {
  static const _defaultBaseUrl =
      'https://penny-needs-seems-piece.trycloudflare.com';

  /// Override with `--dart-define=STREAM_SERVER=http://host:port`.
  static String get baseUrl {
    const fromEnv = String.fromEnvironment('STREAM_SERVER');
    if (fromEnv.isNotEmpty) {
      return fromEnv.replaceAll(RegExp(r'/+$'), '');
    }
    return _defaultBaseUrl;
  }

  /// ngrok free tier serves an HTML warning to browser fetches unless this is set.
  static bool get _isNgrokHost {
    final host = Uri.tryParse(baseUrl)?.host.toLowerCase() ?? '';
    return host.endsWith('.ngrok-free.app') || host.endsWith('.ngrok.app');
  }

  /// Merge into every cross-origin API / stream request from web (and ngrok).
  static Map<String, String> get extraRequestHeaders {
    if (!_isNgrokHost) return const {};
    return const {'ngrok-skip-browser-warning': 'true'};
  }
}
