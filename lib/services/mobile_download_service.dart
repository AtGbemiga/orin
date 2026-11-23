import 'dart:convert';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../config/stream_server_config.dart';
import '../models/yt_stream_track.dart';

class MobileDownloadService {
  final Dio _dio = Dio();

  /// Returns the directory where MP3s and JPGs will be saved.
  /// Uses scoped storage (Android/data/...) so no storage permissions are needed.
  Future<Directory> _getLocalDir() async {
    Directory baseDir;
    if (Platform.isAndroid) {
      baseDir = (await getExternalStorageDirectory())!;
    } else {
      baseDir = await getApplicationDocumentsDirectory();
    }

    final orinDir = Directory('${baseDir.path}/Orin');
    if (!await orinDir.exists()) {
      await orinDir.create(recursive: true);
    }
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
        // We also saved a .json sidecar with metadata when downloading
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
          // 1. Download Audio
          await _dio.download(url, filePath);

          // 2. Download Thumbnail
          String? localThumbPath;
          final remoteThumb = remote['thumbnail'] as String?;
          if (remoteThumb != null && remoteThumb.isNotEmpty) {
            localThumbPath = '${dir.path}/$safeTitle [$videoId].jpg';
            try {
              await _dio.download(remoteThumb, localThumbPath);
            } catch (_) {
              localThumbPath = null; // Ignore thumb download failure
            }
          }

          // 3. Save metadata sidecar for local UI
          final metaFile = File('${dir.path}/$safeTitle [$videoId].json');
          await metaFile.writeAsString(jsonEncode({
            'videoId': videoId,
            'title': title,
            'artist': remote['artist'] ?? '',
            'duration': remote['duration'],
            'thumbnail': localThumbPath, // Save LOCAL path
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

  /// Deletes all locally downloaded files and metadata.
  Future<void> clearAllDownloads() async {
    final dir = await _getLocalDir();
    if (await dir.exists()) {
      await dir.delete(recursive: true);
    }
  }

  /// Deletes a single song (audio, thumbnail, and metadata) by videoId.
  Future<void> deleteSingleDownload(String videoId) async {
    final dir = await _getLocalDir();
    final files = dir.listSync();

    for (final file in files) {
      if (file is File && file.path.contains('[$videoId]')) {
        try {
          await file.delete();
        } catch (_) {
          // Ignore if file is locked or already deleted
        }
      }
    }
  }
}
