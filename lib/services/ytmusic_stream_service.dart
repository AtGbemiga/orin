import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';

import '../config/stream_server_config.dart';
import '../models/yt_stream_track.dart';
import 'audio_blob_url.dart'
    if (dart.library.html) 'audio_blob_url_web.dart';
import 'ytm_auth_storage.dart';
import 'ytm_http_client.dart'
    if (dart.library.html) 'ytm_http_client_web.dart';

class YtmusicStreamService {
  final AudioPlayer _player = AudioPlayer();
  String? _activeBlobUrl;

  Stream<Duration> get positionStream => _player.positionStream;
  Stream<Duration?> get durationStream => _player.durationStream;
  Stream<PlayerState> get playerStateStream => _player.playerStateStream;

  Duration get currentPosition => _player.position;
  Duration? get totalDuration => _player.duration;
  bool get isPlaying => _player.playing;

  Future<Map<String, String>> _authHeaders() =>
      YtmAuthStorage.requestAuthHeaders();

  Map<String, String> _mergeHeaders(Map<String, String> auth) {
    return {...StreamServerConfig.extraRequestHeaders, ...auth};
  }

  void _revokeBlobUrl() {
    final url = _activeBlobUrl;
    if (url == null) return;
    _activeBlobUrl = null;
    revokeAudioBlobUrl(url);
  }

  Future<http.Response> _get(
    Uri uri, {
    Duration timeout = const Duration(seconds: 60),
  }) async {
    final headers = _mergeHeaders(await _authHeaders());
    if (kIsWeb) {
      final client = createYtmHttpClient();
      try {
        return await client.get(uri, headers: headers).timeout(timeout);
      } on TimeoutException {
        throw Exception(
          'Cannot reach server at ${StreamServerConfig.baseUrl}. '
          'Is the Flask app running?',
        );
      } catch (e) {
        if (e is Exception && e.toString().contains('Cannot reach server')) {
          rethrow;
        }
        throw Exception(
          'Cannot reach server at ${StreamServerConfig.baseUrl}. '
          'Is the Flask app running?',
        );
      } finally {
        client.close();
      }
    }

    try {
      return await http.get(uri, headers: headers).timeout(timeout);
    } on TimeoutException {
      throw Exception(
        'Cannot reach server at ${StreamServerConfig.baseUrl}. '
        'Is the Flask app running?',
      );
    } catch (e) {
      throw Exception(
        'Cannot reach server at ${StreamServerConfig.baseUrl}. '
        'Is the Flask app running?',
      );
    }
  }

  Future<List<YtStreamTrack>> search(String query, {int limit = 20}) async {
    final q = query.trim();
    if (q.isEmpty) return [];

    final uri = Uri.parse('${StreamServerConfig.baseUrl}/ytmusic/search').replace(
      queryParameters: {'q': q, 'limit': limit.toString()},
    );

    final response = await _get(uri);

    if (response.statusCode != 200) {
      throw Exception('Search failed: HTTP ${response.statusCode}');
    }

    final body = jsonDecode(response.body) as Map<String, dynamic>;
    if (body['ok'] != true) {
      throw Exception(body['message'] ?? 'Search failed');
    }

    final list = body['results'] as List<dynamic>? ?? [];
    return list
        .whereType<Map<String, dynamic>>()
        .map(YtStreamTrack.fromJson)
        .toList();
  }

  Future<({String title, List<YtStreamTrack> tracks})> loadPlaylist(
    String playlistIdOrUrl, {
    int limit = 200,
  }) async {
    final id = playlistIdOrUrl.trim();
    if (id.isEmpty) {
      throw Exception('Playlist id or URL is required');
    }

    final uri =
        Uri.parse('${StreamServerConfig.baseUrl}/ytmusic/playlist').replace(
      queryParameters: {'id': id, 'limit': limit.toString()},
    );

    final response = await _get(uri);

    if (response.statusCode != 200) {
      throw Exception('Playlist failed: HTTP ${response.statusCode}');
    }

    final body = jsonDecode(response.body) as Map<String, dynamic>;
    if (body['ok'] != true) {
      throw Exception(body['message'] ?? 'Playlist failed');
    }

    final title = body['title'] as String? ?? 'Playlist';
    final list = body['results'] as List<dynamic>? ?? [];
    final tracks = list
        .whereType<Map<String, dynamic>>()
        .map(YtStreamTrack.fromJson)
        .toList();
    return (title: title, tracks: tracks);
  }

  Future<void> playTrack(YtStreamTrack track) async {
    final url = track.playUrl;
    final authHeaders = await _authHeaders();
    final headers = _mergeHeaders(authHeaders);
    final needsCustomHeaders = authHeaders.isNotEmpty ||
        StreamServerConfig.extraRequestHeaders.isNotEmpty;

    _revokeBlobUrl();

    // just_audio on web cannot send request headers (HTML <audio>). Without
    // ngrok-skip-browser-warning, ngrok returns HTML and Chrome ORB blocks it
    // (net::ERR_BLOCKED_BY_ORB). Fetch with headers, then play a blob URL.
    if (kIsWeb) {
      final response = await _get(
        Uri.parse(url),
        timeout: const Duration(minutes: 3),
      );
      if (response.statusCode != 200) {
        String detail = 'HTTP ${response.statusCode}';
        try {
          final body = jsonDecode(response.body) as Map<String, dynamic>;
          final message = body['message']?.toString();
          if (message != null && message.isNotEmpty) detail = message;
        } catch (_) {}
        throw Exception('Playback failed: $detail');
      }
      if (response.bodyBytes.isEmpty) {
        throw Exception('Empty audio stream');
      }
      final rawType = response.headers['content-type']?.split(';').first.trim();
      final mime = (rawType != null && rawType.startsWith('audio/'))
          ? rawType
          : 'audio/mp4';
      _activeBlobUrl = createAudioBlobUrl(response.bodyBytes, mime);
      await _player.setUrl(_activeBlobUrl!);
      await _player.play();
      return;
    }

    if (!needsCustomHeaders) {
      await _player.setUrl(url);
    } else {
      await _player.setAudioSource(
        AudioSource.uri(Uri.parse(url), headers: headers),
      );
    }
    await _player.play();
  }

  Future<void> pause() => _player.pause();
  Future<void> resume() => _player.play();

  Future<void> stop() async {
    await _player.stop();
    _revokeBlobUrl();
  }

  Future<void> seek(Duration position) => _player.seek(position);

  Future<void> setVolume(double volume) =>
      _player.setVolume(volume.clamp(0.0, 1.0));

  void dispose() {
    _revokeBlobUrl();
    _player.dispose();
  }
}
