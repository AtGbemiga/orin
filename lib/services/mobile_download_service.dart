import 'dart:convert';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';

import '../config/stream_server_config.dart';
import '../models/yt_stream_track.dart';

class MobileDownloadService {
  final Dio _dio = Dio();

  /// Returns the directory where MP3s will be saved.
  Future<Directory> _getLocalDir() async {
    // For Android, external storage is better so users can find the files.
    if (Platform.isAndroid) {
      final status = await Permission.storage.request();
      if (status.isGranted) {
        final dir = Directory('/storage/emulated/0/Download/Orin');
        if (!await dir.exists()) await dir.create(recursive: true);
        return dir;
      }
    }
    // Fallback to app documents directory
    final dir = await getApplicationDocumentsDirectory();
    final orinDir = Directory('${dir.path}/Orin');
    if (!await orinDir.exists()) await orinDir.create(recursive: true);
    return orinDir;
  }

  /// Reads the local directory and returns a list of [YtStreamTrack]s
  /// built from the downloaded files.
  Future<List<YtStreamTrack>> getLocalDownloads() async {
    final dir = await _getLocalDir();
    final List<FileSystemEntity> files = dir.listSync();
    final List<YtStreamTrack> tracks = [];

    for (final file in files) {
      if (file is File && file.path.endsWith('.mp3')) {
        // We will also save a .json sidecar with metadata when downloading
        final metaFile = File(file.path.replaceAll('.mp3', '.json'));
        if (await metaFile.exists()) {
          final metaString = await metaFile.readAsString();
          final meta = jsonDecode(metaString) as Map<String, dynamic>;
          tracks.add(YtStreamTrack.fromJson(meta));
        } else {
          // Fallback if no metadata exists
          tracks.add(YtStreamTrack(
            videoId: 'local_${file.path.hashCode}',
            title: file.path.split('/').last.replaceAll('.mp3', ''),
            artist: 'Unknown Artist',
          ));
        }
      }
    }

    // Sort by newest first
    tracks.sort((a, b) => b.videoId.compareTo(a.videoId));
    return tracks;
  }

  /// Compares SeaweedFS/Flask downloads with local files and downloads missing ones.
  /// Returns a record indicating how many were downloaded and if there were any new ones.
  Future<({int newSongs, bool hadNew})> syncDownloadsFromSeaweed() async {
    final dir = await _getLocalDir();

    // 1. Fetch the list from SeaweedFS (via Flask API)
    final uri = Uri.parse('${StreamServerConfig.baseUrl}/ytmusic/downloads');
    final resp = await http.get(uri);
    if (resp.statusCode != 200) throw Exception('Failed to fetch library');

    final body = jsonDecode(resp.body);
    if (body['ok'] != true) throw Exception(body['message']);

    final List<dynamic> remoteTracks = body['results'] ?? [];
    int newSongsCount = 0;

    // 2. Iterate and download missing files
    for (final remote in remoteTracks) {
      final videoId = remote['videoId'] as String;
      final title = remote['title'] as String? ?? 'Unknown';
      final url = remote['url'] as String; // The Flask proxy URL

      final safeTitle = title.replaceAll(RegExp(r'[^\w\s]+'), '');
      final fileName = '$safeTitle [$videoId].mp3';
      final filePath = '${dir.path}/$fileName';

      final localFile = File(filePath);

      // If we don't have this file, download it!
      if (!await localFile.exists()) {
        try {
          await _dio.download(url, filePath);

          // Save metadata sidecar for local UI
          final metaFile = File('${dir.path}/$safeTitle [$videoId].json');
          await metaFile.writeAsString(jsonEncode({
            'videoId': videoId,
            'title': title,
            'artist': remote['artist'] ?? '',
            'duration': remote['duration'],
            'thumbnail': remote['thumbnail'],
            // For local playback, we override playUrl to point to the local file
            'playUrl': filePath,
          }));

          newSongsCount++;
        } catch (e) {
          // Ignore individual download failures and continue
        }
      }
    }

    return (newSongs: newSongsCount, hadNew: newSongsCount > 0);
  }
}
