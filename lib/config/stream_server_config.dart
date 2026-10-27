import 'package:flutter/foundation.dart';

/// Base URL for the Flask app (ytmusic search, playlists, stream proxy).
class StreamServerConfig {
  static const _flaskPort = 5000;

  /// On web, uses the page origin when the app and API are served together.
  /// During `flutter run -d chrome`, the dev server uses a random port while
  /// Flask usually listens on [_flaskPort] — we detect that case automatically.
  /// Override anytime with
  /// `--dart-define=STREAM_SERVER=http://host:port`.
  static String get baseUrl {
    if (kIsWeb) {
      const fromEnv = String.fromEnvironment('STREAM_SERVER');
      if (fromEnv.isNotEmpty) {
        return fromEnv.replaceAll(RegExp(r'/+$'), '');
      }
      final page = Uri.base;
      if (_webDevApiBase(page) case final api?) {
        return api;
      }
      return page.origin;
    }
    return 'https://wealthy-reliably-hare.ngrok-free.app';
  }

  /// Flask on the same host at port 5000 when the UI is a local dev server.
  static String? _webDevApiBase(Uri page) {
    if (page.port == _flaskPort) return null;

    final host = page.host.toLowerCase();
    final localHost =
        host == 'localhost' || host == '127.0.0.1' || host.endsWith('.local');
    final lanIp = RegExp(r'^\d{1,3}(\.\d{1,3}){3}$').hasMatch(host);

    if (!localHost && !lanIp) return null;

    return '${page.scheme}://${page.host}:$_flaskPort';
  }
}
