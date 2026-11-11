import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';

import '../config/stream_server_config.dart';
import '../models/yt_stream_track.dart';
import 'ytm_auth_storage.dart';
import 'ytm_http_client.dart' if (dart.library.html) 'ytm_http_client_web.dart';

class YtmusicStreamService {
  final AudioPlayer _player = AudioPlayer();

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

  Future<http.Response> _get(Uri uri) async {
    final headers = _mergeHeaders(await _authHeaders());
    if (kIsWeb) {
      final client = createYtmHttpClient();
      try {
        return await client.get(uri, headers: headers).timeout(
              const Duration(seconds: 60),
            );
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
      } finally {
        client.close();
      }
    }

    try {
      return await http.get(uri, headers: headers).timeout(
            const Duration(seconds: 60),
          );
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

    final uri =
        Uri.parse('${StreamServerConfig.baseUrl}/ytmusic/search').replace(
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

  // ---------------------------------------------------------------------------
  // Playback — stream (StreamScreen)
  // ---------------------------------------------------------------------------
  Future<void> playTrack(YtStreamTrack track) async {
    final url = track.playUrl;
    final authHeaders = await _authHeaders();
    final headers = _mergeHeaders(authHeaders);
    final needsCustomHeaders = authHeaders.isNotEmpty ||
        StreamServerConfig.extraRequestHeaders.isNotEmpty;

    if (!needsCustomHeaders && kIsWeb) {
      // Same-origin: session cookie from POST /ytmusic/auth covers private streams.
      await _player.setUrl(url);
    } else if (!needsCustomHeaders) {
      await _player.setUrl(url);
    } else {
      await _player.setAudioSource(
        AudioSource.uri(Uri.parse(url), headers: headers),
      );
    }
    await _player.play();
  }

  /// Play a direct URL (SeaweedFS). Used only by DownloadsScreen.
  /// No auth headers, no proxying — just hand the URL to the player.
  Future<void> playDirectUrl(String url) async {
    await _player.setUrl(url);
    await _player.play();
  }

  Future<void> pause() => _player.pause();
  Future<void> resume() => _player.play();
  Future<void> stop() => _player.stop();
  Future<void> seek(Duration position) => _player.seek(position);

  Future<void> setVolume(double volume) =>
      _player.setVolume(volume.clamp(0.0, 1.0));

  // ---------------------------------------------------------------------------
  // Downloads — single track
  // ---------------------------------------------------------------------------
  Future<Map<String, dynamic>> downloadTrack(YtStreamTrack track) async {
    final uri =
        Uri.parse('${StreamServerConfig.baseUrl}/ytmusic/download/track');
    final headers = _mergeHeaders(await _authHeaders());
    final resp = await http
        .post(
          uri,
          headers: {...headers, 'Content-Type': 'application/json'},
          body: jsonEncode({
            'videoId': track.videoId,
            'title': track.title,
            'artist': track.artist,
            'duration': track.duration,
            'thumbnail': track.thumbnail,
          }),
        )
        .timeout(const Duration(minutes: 10));

    final body = jsonDecode(resp.body) as Map<String, dynamic>;
    if (resp.statusCode != 200 || body['ok'] != true) {
      throw Exception(body['message'] ?? 'Download failed');
    }
    return body;
  }

  Future<String> startPlaylistDownload(List<YtStreamTrack> tracks) async {
    final uri =
        Uri.parse('${StreamServerConfig.baseUrl}/ytmusic/download/playlist');
    final headers = _mergeHeaders(await _authHeaders());
    final resp = await http
        .post(
          uri,
          headers: {...headers, 'Content-Type': 'application/json'},
          body: jsonEncode({
            'tracks': [
              for (final t in tracks)
                {
                  'videoId': t.videoId,
                  'title': t.title,
                  'artist': t.artist,
                  'duration': t.duration,
                  'thumbnail': t.thumbnail,
                },
            ],
          }),
        )
        .timeout(const Duration(seconds: 30));

    final body = jsonDecode(resp.body) as Map<String, dynamic>;
    if (resp.statusCode != 200 || body['ok'] != true) {
      throw Exception(body['message'] ?? 'Playlist download failed');
    }
    return body['jobId'] as String;
  }

  Future<Map<String, dynamic>> playlistDownloadStatus(String jobId) async {
    final uri = Uri.parse(
        '${StreamServerConfig.baseUrl}/ytmusic/download/playlist/$jobId');
    final resp = await http
        .get(uri, headers: _mergeHeaders(await _authHeaders()))
        .timeout(const Duration(seconds: 30));
    final body = jsonDecode(resp.body) as Map<String, dynamic>;
    if (resp.statusCode != 200 || body['ok'] != true) {
      throw Exception(body['message'] ?? 'Status check failed');
    }
    return body;
  }

  /// Current "downloaded" set: videoId -> SeaweedFS URL.
  /// Used by the provider to mark tiles as downloaded after reload.
  Future<List<Map<String, dynamic>>> fetchDownloaded() async {
    final uri = Uri.parse('${StreamServerConfig.baseUrl}/ytmusic/downloaded');
    final resp = await http
        .get(uri, headers: _mergeHeaders(await _authHeaders()))
        .timeout(const Duration(seconds: 30));

    final body = jsonDecode(resp.body) as Map<String, dynamic>;
    if (resp.statusCode != 200 || body['ok'] != true) {
      throw Exception(body['message'] ?? 'Failed to fetch downloads');
    }
    return (body['results'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .toList();
  }

  /// Full downloads library: track metadata + SeaweedFS URL together.
  /// The URL is kept as a sibling of the track, never on the track itself.
  Future<List<({YtStreamTrack track, String url})>> fetchDownloads() async {
    final uri = Uri.parse('${StreamServerConfig.baseUrl}/ytmusic/downloads');
    final resp = await http
        .get(uri, headers: _mergeHeaders(await _authHeaders()))
        .timeout(const Duration(seconds: 60));

    final body = jsonDecode(resp.body) as Map<String, dynamic>;
    if (resp.statusCode != 200 || body['ok'] != true) {
      throw Exception(body['message'] ?? 'Failed to fetch downloads');
    }

    final list = (body['results'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .toList();

    return [
      for (final m in list)
        (
          track: YtStreamTrack.fromJson({
            'videoId': m['videoId'],
            'title': m['title'] ?? 'Unknown',
            'artist': m['artist'] ?? '',
            'duration': m['duration'],
            'thumbnail': m['thumbnail'],
          }),
          url: (m['url'] as String? ?? ''),
        ),
    ];
  }

  void dispose() {
    _player.dispose();
  }
}
