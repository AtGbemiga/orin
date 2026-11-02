// lib/services/yt_service.dart
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';

import '../models/music_model.dart';

class YoutubeService {
  static const String _serverBase =
      'https://penny-needs-seems-piece.trycloudflare.com';

  final AudioPlayer _player = AudioPlayer();
  final YoutubeExplode _yt = YoutubeExplode();

  Duration _position = Duration.zero;
  Duration? _duration;
  double _volume = 1.0;

  Duration get currentPosition => _position;
  Duration? get totalDuration => _duration;
  double get volume => _volume;

  Stream<Duration> get positionStream => _player.positionStream;
  Stream<Duration?> get durationStream => _player.durationStream;
  Stream<PlayerState> get playerStateStream => _player.playerStateStream;
  Stream<ProcessingState> get processingStateStream =>
      _player.processingStateStream;

  YoutubeService() {
    _player.positionStream.listen((pos) => _position = pos);
    _player.durationStream.listen((d) => _duration = d);
  }

  // ──────────────────────────────────────────────────────────────────
  // FILENAME — one place, used by both download and load
  // ──────────────────────────────────────────────────────────────────
  //
  // The filename is derived ONLY from title + artist. It does not
  // depend on yt-dlp's returned title, so it stays stable across
  // downloads, re-launches, and re-downloads.

  static String fileNameFor(Music music) {
    final raw = '${music.title}__${music.artist}';
    final cleaned =
        raw.replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1f]'), '_').trim();
    final base = cleaned.isEmpty
        ? 'audio_${DateTime.now().millisecondsSinceEpoch}'
        : cleaned;
    return '$base.mp3';
  }

  // ──────────────────────────────────────────────────────────────────
  // URL RESOLUTION
  // ──────────────────────────────────────────────────────────────────

  Future<String> _resolveYoutubeUrl(Music music) async {
    if (music.youtubeUrl.isNotEmpty) {
      print('Using provided URL: ${music.youtubeUrl}');
      return music.youtubeUrl;
    }

    final query = music.getEffectiveSearchQuery();
    print('Searching YouTube for: $query');

    try {
      final results = await _yt.search.search(query);
      if (results.isEmpty) {
        throw Exception('No YouTube results for "$query"');
      }
      final first = results.first;
      final url = 'https://www.youtube.com/watch?v=${first.id.value}';
      print('Found video: ${first.title} (${first.id.value})');
      return url;
    } catch (e) {
      print('YouTube search failed for "$query": $e');
      rethrow;
    }
  }

  // ──────────────────────────────────────────────────────────────────
  // DOWNLOAD
  // ──────────────────────────────────────────────────────────────────

  Future<Music> downloadMusic(
    Music music, {
    void Function(String status)? onStatus,
    void Function(double progress)? onProgress,
  }) async {
    onStatus?.call('Ipinnu yt URL…');
    onProgress?.call(0.02);

    final source = await _resolveYoutubeUrl(music);

    onStatus?.call('Fifiranṣẹ si olupin…');
    onProgress?.call(0.05);

    http.Response convertResp;
    try {
      convertResp = await http
          .post(
            Uri.parse('$_serverBase/convert'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'url': source}),
          )
          .timeout(const Duration(minutes: 10));
    } on TimeoutException {
      throw Exception(
        'Server took too long. Is yt-dlp still running on the Linux box?',
      );
    } on SocketException {
      throw Exception(
        'Cannot reach server at $_serverBase. Is the Flask app running '
        'and is this device on the same Wi-Fi?',
      );
    }

    if (convertResp.statusCode != 200) {
      print('Server error body: ${convertResp.body}');
      throw Exception(
        'Server error ${convertResp.statusCode}: ${convertResp.body}',
      );
    }

    final convertJson = jsonDecode(convertResp.body) as Map<String, dynamic>;
    if (convertJson['ok'] != true) {
      throw Exception(convertJson['message'] ?? 'Conversion failed');
    }

    final jobId = convertJson['job_id'] as String;

    onStatus?.call('Gbigba lati ayelujara si ẹrọ…');
    onProgress?.call(0.40);

    final bytes = await _downloadBytes(
      Uri.parse('$_serverBase/download/$jobId'),
      onProgress: (frac) => onProgress?.call(0.40 + frac * 0.55),
    );

    // Write using OUR deterministic filename, not the server's.
    final file = await _writeLocalFile(fileNameFor(music), bytes);

    onStatus?.call('Done: ${p.basename(file.path)}');
    onProgress?.call(1.0);

    return music.copyWith(
      isDownloaded: true,
      filePath: file.path,
      youtubeUrl: source,
    );
  }

  // ──────────────────────────────────────────────────────────────────
  // PLAYBACK
  // ──────────────────────────────────────────────────────────────────

  Future<void> playMusic(Music music) async {
    if (music.filePath.isEmpty) {
      throw Exception('No local file for ${music.title}');
    }
    final f = File(music.filePath);
    if (!await f.exists()) {
      throw Exception('File missing on device: ${music.filePath}');
    }
    await _player.setFilePath(music.filePath);
    await _player.play();
  }

  Future<void> pauseMusic() => _player.pause();
  Future<void> resume() => _player.play();
  Future<void> stopMusic() => _player.stop();
  Future<void> seekMusic(Duration position) => _player.seek(position);

  Future<void> setVolume(double v) async {
    _volume = v;
    await _player.setVolume(v);
  }

  Future<void> clearDownloads() async {
    await _player.stop();
    final dir = await getApplicationDocumentsDirectory();
    final musicDir = Directory(p.join(dir.path, 'music'));
    if (await musicDir.exists()) {
      await musicDir.delete(recursive: true);
    }
  }

  void dispose() {
    _player.dispose();
    _yt.close();
  }

  // ──────────────────────────────────────────────────────────────────
  // INTERNALS
  // ──────────────────────────────────────────────────────────────────

  Future<List<int>> _downloadBytes(
    Uri uri, {
    void Function(double fraction)? onProgress,
  }) async {
    final request = http.Request('GET', uri);
    final streamed = await request.send();
    if (streamed.statusCode != 200) {
      throw Exception('Gbigbasilẹ kuna: HTTP ${streamed.statusCode}');
    }

    final total = streamed.contentLength ?? 0;
    final builder = BytesBuilder(copy: false);
    int received = 0;

    await for (final chunk in streamed.stream) {
      builder.add(chunk);
      received += chunk.length;
      if (total > 0) onProgress?.call(received / total);
    }

    return builder.takeBytes();
  }

  Future<File> _writeLocalFile(String name, List<int> bytes) async {
    final docs = await getApplicationDocumentsDirectory();
    final musicDir = Directory(p.join(docs.path, 'music'));
    if (!await musicDir.exists()) {
      await musicDir.create(recursive: true);
    }
    final file = File(p.join(musicDir.path, name));
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }
}
