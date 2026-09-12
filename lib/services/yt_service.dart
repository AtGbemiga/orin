// lib/services/yt_service.dart
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../models/music_model.dart';

class YoutubeService {
  /// ── CONFIG ────────────────────────────────────────────────────────
  /// The LAN address of the Linux box running the Flask server.
  /// Must match what you put in network_security_config.xml.
  static const String _serverBase = 'http://192.168.8.137:5000';
  // ──────────────────────────────────────────────────────────────────

  final AudioPlayer _player = AudioPlayer();

  Duration _position = Duration.zero;
  Duration? _duration;

  Duration get currentPosition => _position;
  Duration? get totalDuration => _duration;
  Stream<Duration> get positionStream => _player.positionStream;
  Stream<Duration?> get durationStream => _player.durationStream;
  Stream<PlayerState> get playerStateStream => _player.playerStateStream;
  Stream<ProcessingState> get processingStateStream =>
      _player.processingStateStream;
  Future<void> resume() => _player.play();
  //

  YoutubeService() {
    _player.positionStream.listen((pos) {
      _position = pos;
    });
    _player.durationStream.listen((d) {
      _duration = d;
    });
  }

  // ──────────────────────────────────────────────────────────────────
  // DOWNLOAD (server-side convert + pull bytes to device)
  // ──────────────────────────────────────────────────────────────────

  Future<Music> downloadMusic(
    Music music, {
    void Function(String status)? onStatus,
    void Function(double progress)? onProgress,
  }) async {
    final source = _buildSourceUrl(music);

    onStatus?.call('Sending to server…');
    onProgress?.call(0.05);

    // 1) Ask the server to convert.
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
      throw Exception(
        'Server error ${convertResp.statusCode}: ${convertResp.body}',
      );
    }

    final convertJson = jsonDecode(convertResp.body) as Map<String, dynamic>;
    if (convertJson['ok'] != true) {
      throw Exception(convertJson['message'] ?? 'Conversion failed');
    }

    final jobId = convertJson['job_id'] as String;
    final serverName = (convertJson['title'] as String?) ?? 'audio.mp3';

    onStatus?.call('Downloading to device…');
    onProgress?.call(0.40);

    // 2) Fetch the MP3 bytes.
    final bytes = await _downloadBytes(
      Uri.parse('$_serverBase/download/$jobId'),
      onProgress: (frac) => onProgress?.call(0.40 + frac * 0.55),
    );

    // 3) Write to the app's private documents dir.
    final file = await _writeLocalFile(serverName, bytes);

    onStatus?.call('Done: ${p.basename(file.path)}');
    onProgress?.call(1.0);

    return music.copyWith(
      isDownloaded: true,
      filePath: file.path,
    );
  }

  Future<List<Music>> batchDownload(
    List<Music> list,
    void Function(int current, int total, String status) onProgress,
  ) async {
    final results = <Music>[];
    for (var i = 0; i < list.length; i++) {
      final m = list[i];
      onProgress(i, list.length, 'Downloading ${m.title}…');
      try {
        final done = await downloadMusic(
          m,
          onStatus: (s) => onProgress(i, list.length, s),
        );
        results.add(done);
      } catch (e) {
        onProgress(i, list.length, 'Failed: ${m.title} — $e');
      }
    }
    onProgress(list.length, list.length, 'Batch complete');
    return results;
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
  Future<void> stopMusic() => _player.stop();
  Future<void> seekMusic(Duration position) => _player.seek(position);
  Future<void> setVolume(double v) => _player.setVolume(v);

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
  }

  // ──────────────────────────────────────────────────────────────────
  // INTERNALS
  // ──────────────────────────────────────────────────────────────────

  /// Prefer the explicit YouTube URL from the CSV. Otherwise build a
  /// YouTube search URL from the smart query on the Music model.
  String _buildSourceUrl(Music music) {
    if (music.youtubeUrl.isNotEmpty) return music.youtubeUrl;
    final q = Uri.encodeComponent(music.getEffectiveSearchQuery());
    return 'https://www.youtube.com/results?search_query=$q';
  }

  Future<List<int>> _downloadBytes(
    Uri uri, {
    void Function(double fraction)? onProgress,
  }) async {
    final request = http.Request('GET', uri);
    final streamed = await request.send();
    if (streamed.statusCode != 200) {
      throw Exception('Download failed: HTTP ${streamed.statusCode}');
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
    final safeName = _sanitize(name);
    final file = File(p.join(musicDir.path, safeName));
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  String _sanitize(String raw) {
    var n = raw.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_').trim();
    if (n.isEmpty) n = 'audio-${DateTime.now().millisecondsSinceEpoch}';
    if (!n.toLowerCase().endsWith('.mp3')) n = '$n.mp3';
    return n;
  }
}
