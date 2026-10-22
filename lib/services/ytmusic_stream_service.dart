import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';

import '../config/stream_server_config.dart';
import '../models/yt_stream_track.dart';

class YtmusicStreamService {
  final AudioPlayer _player = AudioPlayer();

  Stream<Duration> get positionStream => _player.positionStream;
  Stream<Duration?> get durationStream => _player.durationStream;
  Stream<PlayerState> get playerStateStream => _player.playerStateStream;

  Duration get currentPosition => _player.position;
  Duration? get totalDuration => _player.duration;
  bool get isPlaying => _player.playing;

  Future<List<YtStreamTrack>> search(String query, {int limit = 20}) async {
    final q = query.trim();
    if (q.isEmpty) return [];

    final uri = Uri.parse('${StreamServerConfig.baseUrl}/ytmusic/search').replace(
      queryParameters: {'q': q, 'limit': limit.toString()},
    );

    http.Response response;
    try {
      response = await http.get(uri).timeout(const Duration(seconds: 30));
    } on SocketException {
      throw Exception(
        'Cannot reach server at ${StreamServerConfig.baseUrl}. '
        'Is the Flask app running on the same network?',
      );
    }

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

  Future<void> playTrack(YtStreamTrack track) async {
    await _player.setUrl(track.playUrl);
    await _player.play();
  }

  Future<void> pause() => _player.pause();
  Future<void> resume() => _player.play();
  Future<void> stop() => _player.stop();
  Future<void> seek(Duration position) => _player.seek(position);

  Future<void> setVolume(double volume) =>
      _player.setVolume(volume.clamp(0.0, 1.0));

  void dispose() {
    _player.dispose();
  }
}
